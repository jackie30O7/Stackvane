import SwiftUI

enum Filter: Hashable {
    case all, updates, major, cantUpdate, source(Source)
}

enum SortOrder: String, CaseIterable {
    case updatesFirst, name, source, version, vendor
    var title: String {
        switch self {
        case .updatesFirst: L("Updates first")
        case .name: L("Name")
        case .source: L("Source")
        case .version: L("Version")
        case .vendor: L("Vendor")
        }
    }
}

/// 視窗的畫面狀態。命令列工具附的 Swift 沒有 SwiftUI 的 @State 巨集，所以改用 ObservableObject。
@MainActor
final class ViewState: ObservableObject {
    @Published var filter: Filter = .all { didSet { if filter != oldValue { selected = nil } } }
    @Published var search = "" { didSet { if search != oldValue { selected = nil } } }
    @Published var sort: SortOrder = .updatesFirst { didSet { if sort != oldValue { descending = false } } }
    @Published private(set) var descending = false
    /// 點欄位標題：換成照這一欄排；已經是這一欄時，升冪和降冪互換
    func sortBy(_ s: SortOrder) { if sort == s { descending.toggle() } else { sort = s } }
    @Published var showLog = false
    /// 用上下鍵選到的項目（Item.id）
    @Published var selected: String? { didSet { extra = [] } }
    /// 用 ⌘ 或 ⇧ 點選了好幾個時，全部選到的項目（包含 selected）
    @Published private(set) var extra: Set<String> = []
    var picks: Set<String> { extra.isEmpty ? Set([selected].compactMap { $0 }) : extra }

    /// 點一下選取；⌘ 加選或取消，⇧ 選到這一列為止
    func click(_ id: String, command: Bool = false, shift: Bool = false) {
        if shift, let s = selected {
            let ids = items().map(\.id)
            guard let a = ids.firstIndex(of: s), let b = ids.firstIndex(of: id) else { selected = id; return }
            extra = Set(ids[min(a, b)...max(a, b)])
        } else if command {
            var p = picks
            if p.remove(id) == nil { p.insert(id) }
            selected = p.contains(id) ? id : items().first { p.contains($0.id) }?.id
            if p.count > 1 { extra = p }
        } else {
            selected = id
        }
    }

    /// 選了兩個以上時，其中可以更新、又還沒在排隊的項目；只選一個時是空的
    var pickedUpdates: [Item] {
        guard extra.count > 1 else { return [] }
        return items().filter { extra.contains($0.id) && $0.hasUpdate && ($0.update != nil || $0.source == .macOS)
            && Runner.shared.job(for: $0.id).map { $0.status.finished } ?? true }
    }
    /// 滑鼠目前停在哪一列；按右鍵時把它設為選取
    var hovered: String?

    /// 目前清單（篩選、搜尋、排序後）。主視窗和上下鍵都用這個。
    func items() -> [Item] {
        let store = Store.shared, runner = Runner.shared
        let showDeps = UserDefaults.standard.bool(forKey: "showDependencies")
        var list = store.visibleItems
        switch filter {
        case .all: if !showDeps { list = list.filter { !$0.isDependency || $0.hasUpdate } }
        case .updates: list = list.filter(\.hasUpdate)
        case .major: list = list.filter { $0.hasUpdate && $0.isMajorUpdate }
        case .cantUpdate: list = list.filter { $0.cantUpdateReason != nil }
        case .source(let s):
            list = list.filter { $0.source == s }
            if !showDeps { list = list.filter { !$0.isDependency || $0.hasUpdate } }
        }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter {
                $0.name.localizedCaseInsensitiveContains(q) || $0.vendor.localizedCaseInsensitiveContains(q)
                    || $0.detail.localizedCaseInsensitiveContains(q) || $0.key.localizedCaseInsensitiveContains(q)
            }
        }
        // 先照名稱排好，再照選的欄位排；同一組裡面一律照名稱 A→Z
        func by<K: Comparable>(_ key: (Item) -> K) -> [Item] {
            let keyed: [(k: K, item: Item)] = list.map { (key($0), $0) }
            let ordered = keyed.sorted { a, b in
                if a.k == b.k { return a.item.sortName < b.item.sortName }
                return descending ? a.k > b.k : a.k < b.k
            }
            return ordered.map(\.item)
        }
        switch sort {
        case .updatesFirst:
            // 正在更新／排隊中的項目放最上面，才看得到它的進度條；無法更新的放最後
            return by { i in runner.job(for: i.id).map { $0.status.finished ? 1 : 0 } ?? (i.hasUpdate ? 1 : i.cantUpdateReason != nil ? 3 : 2) }
        case .name: return by(\.sortName)
        case .source: return by { $0.source.title }
        case .vendor: return by { $0.vendor.lowercased() }
        case .version:
            // 讀不到版本的（「—」）不管升冪降冪都放最後
            func known(_ i: Item) -> Bool { i.version.contains(where: \.isNumber) }
            return list.sorted { a, b in
                if known(a) != known(b) { return known(a) }
                let c = a.version.localizedStandardCompare(b.version)
                return c == .orderedSame || !known(a) ? a.sortName < b.sortName : c == (descending ? .orderedDescending : .orderedAscending)
            }
        }
    }

    /// ↑ ↓：移動選取（沒選時 ↓ 選第一個、↑ 選最後一個）
    func move(_ d: Int) {
        let list = items()
        guard !list.isEmpty else { return }
        if let s = selected, let i = list.firstIndex(where: { $0.id == s }) {
            selected = list[min(max(i + d, 0), list.count - 1)].id
        } else {
            selected = (d > 0 ? list.first : list.last)?.id
        }
    }

    /// Return：更新選到的項目。回傳 true 表示有處理
    func activate() -> Bool {
        if extra.count > 1 {
            let ups = pickedUpdates
            if !ups.isEmpty { Actions.confirmAndUpdate(ups) }
            return true
        }
        guard let s = selected, let it = items().first(where: { $0.id == s }) else { return false }
        guard it.hasUpdate else { return true }
        if it.source == .macOS { Updater.openSoftwareUpdate(); return true }
        if it.update == nil, it.feed != nil { Actions.openDownload(it); return true }
        guard it.update != nil, Runner.shared.job(for: it.id).map({ $0.status.finished }) ?? true else { return true }
        Actions.updateFromRow(it)
        return true
    }
}

struct MainView: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var runner = Runner.shared
    @ObservedObject var vs: ViewState
    @AppStorage("showDependencies") private var showDeps = false
    @AppStorage("hiddenSources") private var hiddenRaw = ""   // 讓隱藏來源一改就重畫
    @FocusState private var searchFocused: Bool

    private var base: [Item] { _ = hiddenRaw; return store.visibleItems }

    private var visible: [Item] { _ = (hiddenRaw, showDeps); return vs.items() }

    private var filterTitle: String {
        switch vs.filter {
        case .all: L("All")
        case .updates: L("Updates")
        case .major: L("Major updates")
        case .cantUpdate: L("Can't update")
        case .source(let s): s.title
        }
    }

    var body: some View {
        ZStack {
            TechBackground()
            HStack(spacing: 0) {
                Sidebar(store: store, vs: vs, base: base, showDeps: showDeps)
                    .frame(width: 236)
                Rectangle().fill(Theme.line).frame(width: 1)
                VStack(spacing: 14) {
                    header
                    stats
                    if !runner.jobs.isEmpty { RunnerPanel(runner: runner, vs: vs) }
                    notesBanner
                    list
                }
                .padding(.horizontal, 22)
                .padding(.top, 30)
                .padding(.bottom, 16)
            }
        }
        .foregroundStyle(Theme.text)
        .frame(minWidth: 1000, minHeight: 620)
        .themed()
    }

    // MARK: 標題列

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(filterTitle).font(.system(size: 24, weight: .bold)).lineLimit(1).fixedSize()
                Text(L("Showing %@ · %@ updates", visible.count, store.updateCount))
                    .font(Theme.mono(11)).foregroundStyle(Theme.dim).lineLimit(1).fixedSize()
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.dim)
                TextField(L("Search name, vendor, description"), text: $vs.search)
                    .textFieldStyle(.plain).frame(minWidth: 120, maxWidth: 220)
                    .focused($searchFocused)
                    .accessibilityLabel(L("Search name, vendor, description"))
                // ⌘F：跳到搜尋框
                Button("") { searchFocused = true }
                    .keyboardShortcut("f", modifiers: .command)
                    .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
                if !vs.search.isEmpty {
                    Button { vs.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dim) }
                        .buttonStyle(.plain).named(L("Clear"))
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.well))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line, lineWidth: 1))

            Menu {
                Picker(L("Sort by"), selection: $vs.sort) {
                    ForEach(SortOrder.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                Divider()
                Toggle(L("Show Dependencies"), isOn: $showDeps)
                Divider()
                Button(L("Export List…")) { ListExport.save(visible) }.disabled(visible.isEmpty)
            } label: {
                Image(systemName: "line.3.horizontal.decrease.circle").font(.system(size: 16))
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .named(L("Sort and filter"))

            // 視窗窄、文字又長時只顯示圖示
            ViewThatFits(in: .horizontal) {
                checkButton { Label(L("Check for Updates"), systemImage: "arrow.clockwise").fixedSize() }
                checkButton { Image(systemName: "arrow.clockwise") }.named(L("Check for Updates"))
            }
            .layoutPriority(1)

            // 選了好幾個時，只更新選到的
            let several = vs.extra.count > 1, picked = vs.pickedUpdates
            Button { Actions.confirmAndUpdate(several ? picked : store.updatable) } label: {
                Label(several ? L("Update These %@…", picked.count) : L("Update All"), systemImage: "bolt.fill").fixedSize()
            }
            .buttonStyle(NeonButtonStyle(color: Theme.green, filled: true))
            .disabled(several ? picked.isEmpty : store.updatable.isEmpty || runner.running)

            Button { AppDelegate.shared.openInstall() } label: { Image(systemName: "plus") }
                .buttonStyle(NeonButtonStyle(color: Theme.dim))
                .named(L("Install Software"))

            Button { AppDelegate.shared.openSettings() } label: { Image(systemName: "gearshape") }
                .buttonStyle(NeonButtonStyle(color: Theme.dim))
                .named(L("Settings…"))
        }
    }

    private func checkButton<C: View>(@ViewBuilder _ label: () -> C) -> some View {
        Button { store.refresh(checkUpdates: true, manual: true) } label: { label() }
            .buttonStyle(NeonButtonStyle())
            .disabled(store.loading || store.checking || runner.running)
    }

    // MARK: 統計卡片

    private var stats: some View {
        let ups = base.filter(\.hasUpdate)
        return HStack(spacing: 12) {
            card(.all, StatCard(title: L("Installed"), value: "\(base.filter { showDeps || !$0.isDependency || $0.hasUpdate }.count)",
                     symbol: "square.stack.3d.up", color: Theme.cyan))
            card(.updates, StatCard(title: L("Updates"), value: "\(ups.count)", symbol: "arrow.down.circle",
                     color: ups.isEmpty ? Theme.green : Theme.red))
            card(.major, StatCard(title: L("Major updates"), value: "\(ups.filter(\.isMajorUpdate).count)",
                     symbol: "exclamationmark.triangle", color: Theme.orange))
            card(.cantUpdate, StatCard(title: L("Can't update"), value: "\(base.filter { $0.cantUpdateReason != nil }.count)",
                     symbol: "nosign", color: Theme.dim))
                .help(L("Show the items Stackvane can't update, and why"))
            StatCard(title: L("Last checked"),
                     value: store.checking ? "…" : (store.lastChecked.map { Age.stamp($0) } ?? "—"),
                     symbol: "clock", color: Theme.purple, busy: store.checking || store.loading)
        }
        .fixedSize(horizontal: false, vertical: true)   // 每張卡一樣高
    }

    /// 可以點的統計卡：點了切換到對應的清單，選中的那張外框亮起來
    private func card(_ f: Filter, _ c: StatCard) -> some View {
        Button { vs.filter = f } label: {
            c.overlay(RoundedRectangle(cornerRadius: 12).stroke(c.color.opacity(vs.filter == f ? 0.9 : 0), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(vs.filter == f ? .isSelected : [])
        .onHover { $0 ? NSCursor.pointingHand.push() : NSCursor.pop() }
    }


    @ViewBuilder private var notesBanner: some View {
        let notes = store.notes.filter { !Prefs.hiddenSources.contains($0.key) }
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(notes.sorted { $0.key.title < $1.key.title }, id: \.key) { _, note in
                    Label(note, systemImage: "exclamationmark.triangle").font(.system(size: 12)).foregroundStyle(Theme.orange)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .panel(glow: Theme.orange)
        }
    }

    // MARK: 清單

    /// 欄位標題：點一下照這一欄排序，再點一下反過來
    private func header(_ title: String, _ order: SortOrder) -> some View {
        let on = vs.sort == order
        return Button { vs.sortBy(order) } label: {
            HStack(spacing: 4) {
                Text(title).lineLimit(1)
                Image(systemName: vs.descending && on ? "chevron.down" : "chevron.up").font(.system(size: 8, weight: .bold)).opacity(on ? 1 : 0)
            }
            .foregroundStyle(on ? Theme.text : Theme.dim)
            .padding(.vertical, 4).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                header(L("Name"), .name).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 42)
                header(L("Source"), .source).frame(width: 130, alignment: .leading)
                header(L("Version"), .version).frame(width: 150, alignment: .leading)
                header(L("Status"), .updatesFirst).frame(width: 150, alignment: .leading)
                Text(L("Uninstall")).lineLimit(1).minimumScaleFactor(0.6).frame(width: 74)
            }
            .font(Theme.mono(10, .semibold)).foregroundStyle(Theme.dim)
            .textCase(.uppercase)
            .padding(.horizontal, 14).padding(.vertical, 5)
            Rectangle().fill(Theme.line).frame(height: 1)

            if store.items.isEmpty && store.loading {
                VStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(L("Reading installed apps…")).foregroundStyle(Theme.dim)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if visible.isEmpty {
                Text(vs.search.isEmpty ? L("Nothing here") : L("Nothing matches “%@”", vs.search))
                    .foregroundStyle(Theme.dim).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let picked = vs.pickedUpdates
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(visible.enumerated()), id: \.element.id) { i, item in
                                ItemRow(item: item, checked: store.wasChecked(item.source), job: runner.shownJob(for: item), icon: store.icon(for: item),
                                        striped: i % 2 == 1, selected: vs.picks.contains(item.id), picked: picked)
                                    .onHover { inside in
                                        if inside { vs.hovered = item.id } else if vs.hovered == item.id { vs.hovered = nil }
                                    }
                                    // 點一下選取（⌘、⇧ 可以選好幾個）、點兩下更新
                                    .onTapGesture {
                                        // 點一下的當時有沒有按著 ⌘、⇧：輪到這裡執行時，按鍵可能已經放開了
                                        let k = NSEvent.modifierFlags.union(NSApp.currentEvent?.modifierFlags ?? [])
                                        vs.click(item.id, command: k.contains(.command), shift: k.contains(.shift))
                                    }
                                    .simultaneousGesture(TapGesture(count: 2).onEnded {
                                        guard NSEvent.modifierFlags.isDisjoint(with: [.command, .shift]) else { return }
                                        vs.selected = item.id
                                        _ = vs.activate()
                                    })
                            }
                        }
                    }
                    .onChange(of: vs.selected) { _, id in
                        if let id { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) } }
                    }
                }
            }
        }
        .panel()
    }
}

// MARK: - 側邊欄

struct Sidebar: View {
    @ObservedObject var store: Store
    @ObservedObject var vs: ViewState
    var base: [Item]
    var showDeps: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 38, height: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L("Stackvane")).font(.system(size: 17, weight: .bold))
                    Text("CONTROL CENTER").font(Theme.mono(9, .semibold)).foregroundStyle(Theme.cyan).tracking(1.5)
                }
            }
            .padding(.horizontal, 18).padding(.top, 40).padding(.bottom, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    row(.all, L("All"), "square.grid.2x2", base.filter { showDeps || !$0.isDependency || $0.hasUpdate }.count, 0, Theme.cyan)
                    row(.updates, L("Updates"), "arrow.down.circle", store.updateCount, store.updateCount, Theme.red)
                    row(.cantUpdate, L("Can't update"), "nosign", base.filter { $0.cantUpdateReason != nil }.count, 0, Theme.orange)
                    Button { AppDelegate.shared.openInstall(byAuthor: true) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles").frame(width: 18).foregroundStyle(Theme.dim)
                            Text(L("More from the author of Stackvane")).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(Theme.text.opacity(0.8))
                            Spacer(minLength: 4)
                            Image(systemName: "arrow.up.forward").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.dim)
                        }
                        .font(.system(size: 13)).padding(.horizontal, 12).padding(.vertical, 7).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).padding(.horizontal, 8)
                    ForEach(Source.Group.allCases, id: \.self) { g in
                        let sources = store.availableSources.filter { $0.group == g && !Prefs.hiddenSources.contains($0) }
                        if !sources.isEmpty {
                            Text(g.title).font(Theme.mono(10, .semibold)).foregroundStyle(Theme.dim).textCase(.uppercase)
                                .tracking(1).padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 4)
                            ForEach(sources) { s in
                                let l = base.filter { $0.source == s }
                                row(.source(s), s.title, s.symbol, l.filter { showDeps || !$0.isDependency || $0.hasUpdate }.count,
                                    l.filter(\.hasUpdate).count, s.color)
                            }
                        }
                    }
                }
                .padding(.bottom, 10)
            }

            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(spacing: 8) {
                let busy = store.loading || store.checking
                PulseDot(color: busy ? Theme.cyan : (store.updateCount > 0 ? Theme.red : store.confirmedUpToDate ? Theme.green : Theme.dim), pulsing: busy)
                Text(store.statusText)
                    .font(Theme.mono(11)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .padding(14)
        }
        .background(Theme.well.opacity(0.7))
    }

    private func row(_ f: Filter, _ title: String, _ symbol: String, _ count: Int, _ updates: Int, _ color: Color) -> some View {
        let selected = vs.filter == f
        return Button { vs.filter = f } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(selected ? color : Theme.dim)
                Text(title).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(selected ? Theme.text : Theme.text.opacity(0.8))
                Spacer(minLength: 4)
                if updates > 0 {
                    Text("\(updates)").font(Theme.mono(10, .bold)).foregroundStyle(Theme.bg)
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Capsule().fill(Theme.red)).shadow(color: Theme.red.opacity(0.6), radius: 4)
                }
                Text("\(count)").font(Theme.mono(11)).foregroundStyle(Theme.dim)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected ? color.opacity(0.14) : .clear)
                    .overlay(alignment: .leading) {
                        if selected {
                            Capsule().fill(color).frame(width: 3).padding(.vertical, 6).shadow(color: color, radius: 4)
                        }
                    }
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .padding(.horizontal, 8)
    }
}

// MARK: - 統計卡片

struct StatCard: View {
    var title: String
    var value: String
    var symbol: String
    var color: Color
    var busy = false

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(color.opacity(0.14))
                Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(color)
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.mono(10, .semibold)).foregroundStyle(Theme.dim).textCase(.uppercase)
                    .lineLimit(title.contains(where: { " -".contains($0) }) ? 2 : 1)   // 只有一個字時縮小，不要從中間拆開
                    .minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Text(value).font(Theme.mono(22, .bold)).foregroundStyle(Theme.text).lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if busy { ProgressView().controlSize(.mini) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .panel(glow: color.opacity(0.6))
    }
}

// MARK: - 更新進度面板

/// 更新結束後列出失敗的項目和原因；權限造成的失敗給一個打開權限精靈的按鈕
struct FailureList: View {
    @ObservedObject var runner: Runner
    var compact = false
    var openPermissions: () -> Void

    var body: some View {
        let failed = runner.failedJobs
        if !runner.running && !failed.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(failed.prefix(compact ? 3 : 6)) { j in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "xmark.octagon.fill").foregroundStyle(Theme.red).font(.system(size: compact ? 10 : 11))
                        (Text(j.item.name).bold() + Text("：" + (j.failure?.text ?? "")))
                            .font(.system(size: compact ? 10.5 : 11.5)).foregroundStyle(Theme.text)
                            .lineLimit(compact ? 2 : 3).fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                }
                if failed.count > (compact ? 3 : 6) {
                    Text(L("…and %@ more", failed.count - (compact ? 3 : 6))).font(.system(size: 10.5)).foregroundStyle(Theme.dim)
                }
                if runner.hasPermissionFailure {
                    Button { openPermissions() } label: { Label(L("Permissions…"), systemImage: "lock.shield") }
                        .buttonStyle(NeonButtonStyle(color: Theme.orange, filled: true))
                        .padding(.top, 2)
                }
            }
        }
    }
}

struct RunnerPanel: View {
    @ObservedObject var runner: Runner
    @ObservedObject var vs: ViewState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                PulseDot(color: runner.running ? Theme.cyan : (runner.failedCount > 0 ? Theme.red : Theme.green), pulsing: runner.running)
                Text(runner.running ? runner.headline
                     : runner.summary)
                    .font(.system(size: 13, weight: .semibold))
                if let j = runner.currentJob {
                    Text("· \(j.item.name) · \(j.phase)").font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1)
                }
                Spacer()
                Text("\(Int(runner.overall * 100))%").font(Theme.mono(13, .bold)).foregroundStyle(Theme.cyan)
                Button { vs.showLog.toggle() } label: {
                    Label(vs.showLog ? L("Hide Log") : L("Show Log"), systemImage: "text.alignleft")
                }
                .buttonStyle(NeonButtonStyle(color: Theme.dim))
                if runner.running {
                    Button { runner.cancel() } label: { Label(L("Stop"), systemImage: "stop.fill") }
                        .buttonStyle(NeonButtonStyle(color: Theme.red))
                } else {
                    Button { runner.clear() } label: { Label(L("Clear"), systemImage: "xmark") }
                        .buttonStyle(NeonButtonStyle(color: Theme.dim))
                }
            }
            NeonProgress(value: runner.overall, color: runner.running ? Theme.cyan : (runner.failedCount > 0 ? Theme.orange : Theme.green),
                         height: 8, scanning: runner.running)
            FailureList(runner: runner) { AppDelegate.shared.openPermissions() }
            if vs.showLog {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 1) {
                            ForEach(Array(runner.log.enumerated()), id: \.offset) { i, line in
                                Text(line).font(Theme.mono(10.5))
                                    .foregroundStyle(line.hasPrefix("▶") ? Theme.cyan : line.hasPrefix("✘") ? Theme.red
                                                     : line.hasPrefix("✔") ? Theme.green : Theme.dim)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id(i)
                            }
                        }
                        .padding(8)
                    }
                    .frame(height: 140)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.well))
                    .onChange(of: runner.log.count) { _, n in proxy.scrollTo(n - 1, anchor: .bottom) }
                }
            }
        }
        .padding(14)
        .panel(glow: runner.running ? Theme.cyan : nil)
    }
}

// MARK: - 一列

struct ItemRow: View {
    var item: Item
    var checked = true   // 這個來源查成功了
    var job: Runner.Job?
    var icon: NSImage?
    var striped: Bool
    var selected = false
    var picked: [Item] = []   // 選了好幾個時，其中可以更新的

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if let icon {
                    Image(nsImage: icon).resizable().frame(width: 26, height: 26)
                } else {
                    RoundedRectangle(cornerRadius: 7).fill(item.source.color.opacity(0.13)).frame(width: 26, height: 26)
                    Image(systemName: item.source.symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(item.source.color)
                }
            }
            .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name).font(.system(size: 13, weight: .medium)).lineLimit(1).layoutPriority(1)
                    if item.isDependency { Chip(text: L("dependency")).fixedSize() }
                }
                Text(item.vendor.isEmpty ? item.detail : item.vendor)
                    .font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(item.detail.isEmpty ? (item.path ?? item.key) : item.detail)

            HStack { Chip(text: item.source.title, color: item.source.color); Spacer(minLength: 0) }
                .frame(width: 130)

            HStack(spacing: 5) {
                Text(item.version).foregroundStyle(item.hasUpdate ? Theme.dim : Theme.text)
                if let l = item.latest {
                    Image(systemName: "arrow.forward").font(.system(size: 9)).foregroundStyle(Theme.dim)
                    Text(l).foregroundStyle(item.isMajorUpdate ? Theme.orange : Theme.green)
                } else if let s = item.skippedVersion {
                    Image(systemName: "arrow.forward").font(.system(size: 9)).foregroundStyle(Theme.dim.opacity(0.6))
                    Text(s).strikethrough().foregroundStyle(Theme.dim.opacity(0.7))
                }
            }
            .font(Theme.mono(11.5)).lineLimit(1).minimumScaleFactor(0.8)
            .frame(width: 150, alignment: .leading)

            status.frame(width: 150, alignment: .leading)

            ZStack {   // 用 ZStack：沒有按鈕的列也要留同樣的寬度，欄位才會對齊
                Color.clear.frame(height: 1)
                if Actions.canRemove(item), job.map({ $0.status.finished }) ?? true {
                    Button { Actions.confirmRemove(item) } label: { Image(systemName: "trash").font(.system(size: 12)).frame(width: 26, height: 26).contentShape(Rectangle()) }
                        .buttonStyle(.plain).foregroundStyle(Theme.dim).named(L("Uninstall…"))
                }
            }
            .frame(width: 74)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(striped ? Theme.stripe : .clear)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 8).fill(Theme.cyan.opacity(0.13))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Theme.cyan).frame(width: 3).padding(.vertical, 9).shadow(color: Theme.cyan, radius: 4)
                    }
                    .padding(.horizontal, 4)
            }
        }
        .contentShape(Rectangle())
        .contextMenu { menu }
        // 旁白：整列一起唸，列裡的按鈕變成這一列的動作
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var status: some View {
        if let job {
            switch job.status {
            case .queued:
                Chip(text: L("Queued"), color: Theme.dim)
            case .running:
                VStack(alignment: .leading, spacing: 4) {
                    NeonProgress(value: job.progress, scanning: true)
                    HStack {
                        Text(job.phase).lineLimit(1)
                        Spacer()
                        Text("\(Int(job.progress * 100))%")
                    }
                    .font(Theme.mono(10)).foregroundStyle(Theme.cyan)
                }
            case .done:
                Label(job.doneText, systemImage: "checkmark.circle.fill").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.green)
            case .failed(let why):
                HStack(spacing: 8) {
                    Label(L("Failed"), systemImage: "xmark.octagon.fill").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.red).help(why)
                    // 失敗後可以直接再試，跟面板一樣
                    if item.hasUpdate, item.update != nil {
                        Button { Actions.updateFromRow(item) } label: { Image(systemName: "arrow.down.circle") }
                            .buttonStyle(NeonButtonStyle(color: item.isMajorUpdate ? Theme.orange : Theme.cyan))
                            .named(L("Update"))
                    }
                }
            case .cancelled:
                Chip(text: L("Cancelled"), color: Theme.dim)
            }
        } else if item.hasUpdate {
            if item.source == .macOS {
                Button(L("Open Software Update")) { Updater.openSoftwareUpdate() }
                    .buttonStyle(NeonButtonStyle(color: Theme.orange))
            } else if item.update != nil {
                Button { Actions.updateFromRow(item) } label: {
                    Label(L("Update"), systemImage: "arrow.down.circle")
                }
                .buttonStyle(NeonButtonStyle(color: item.isMajorUpdate ? Theme.orange : Theme.cyan))
            } else if item.feed != nil {
                Button { Actions.openDownload(item) } label: {
                    Label(item.downloadPage != nil ? L("Download page") : L("Open to update"), systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(NeonButtonStyle(color: item.isMajorUpdate ? Theme.orange : Theme.cyan))
                .help(L("Stackvane can't install this app itself; get the new version from its maker"))
            } else if let m = item.managedBy {
                Text(m).font(.system(size: 10)).foregroundStyle(Theme.dim).lineLimit(2)
            }
        } else if item.skippedVersion != nil || item.neverUpdates {
            Button { Skips.unskip(item.id) } label: {
                Label(L("Skipped"), systemImage: "forward.end")
            }
            .buttonStyle(NeonButtonStyle(color: Theme.dim))
            .help(item.neverUpdates ? L("Stop Skipping") : L("Click to stop skipping this version"))
        } else if let why = item.cantUpdateReason {
            HStack(alignment: .top, spacing: 5) {
                Image(systemName: "nosign").font(.system(size: 10)).foregroundStyle(Theme.orange.opacity(0.8)).padding(.top, 1)
                Text(why).font(.system(size: 10)).foregroundStyle(Theme.dim).lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .help(why)
        } else if item.source == .apple {
            HStack(spacing: 5) {
                Image(systemName: "apple.logo").font(.system(size: 10)).foregroundStyle(Theme.dim)
                Text(L("Updated with macOS")).font(.system(size: 11)).foregroundStyle(Theme.dim)
            }
        } else {
            HStack(spacing: 5) {
                Circle().fill(checked ? Theme.green.opacity(0.8) : Theme.dim).frame(width: 6, height: 6)
                Text(checked ? L("Up to date") : L("Not checked yet")).font(.system(size: 11)).foregroundStyle(Theme.dim)
            }
        }
    }

    @ViewBuilder private var menu: some View {
        if selected, picked.count > 1 {
            Button(L("Update These %@…", picked.count)) { Actions.confirmAndUpdate(picked) }
            Divider()
        }
        if item.hasUpdate, item.update != nil {
            Button(L("Update…")) { Actions.updateFromRow(item) }
            Divider()
        } else if item.hasUpdate, item.source == .macOS {
            Button(L("Open Software Update")) { Updater.openSoftwareUpdate() }
            Divider()
        } else if item.hasUpdate, item.feed != nil {
            Button(item.downloadPage != nil ? L("Download page") : L("Open to update")) { Actions.openDownload(item) }
            Divider()
        } else if item.source == .setapp {
            Button(L("Open Setapp")) { Setapp.open() }
            Divider()
        }
        if item.hasUpdate, let l = item.latest {
            if ReleaseNotes.page(for: item) != nil { Button(L("What's New")) { ReleaseNotes.open(item) } }
            Button(L("Skip Version %@", l)) { Skips.skip(item) }
            Button(L("Never Show Updates")) { Skips.skipAll(item) }
            Divider()
        } else if let s = item.skippedVersion {
            Button(item.neverUpdates ? L("Stop Skipping") : L("Stop Skipping %@", s)) { Skips.unskip(item.id) }
            Divider()
        } else if item.neverUpdates {
            Button(L("Stop Skipping")) { Skips.unskip(item.id) }
            Divider()
        }
        if let p = item.path { Button(L("Show in Finder")) { NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "") } }
        if let h = item.homepage, Shell.isWebURL(h), let u = URL(string: h) { Button(L("Open Website")) { NSWorkspace.shared.open(u) } }
        Button(L("Copy Name")) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(item.name, forType: .string)
        }
        if Actions.canRemove(item) {   // 移除放在最下面，比較不會誤按
            Divider()
            Button(L("Uninstall…"), role: .destructive) { Actions.confirmRemove(item) }.disabled(job.map { !$0.status.finished } ?? false)
        }
    }
}
