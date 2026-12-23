import SwiftUI

/// 面板的搜尋文字（命令列工具附的 Swift 沒有 @State 巨集，所以用 ObservableObject）
@MainActor
final class PanelState: ObservableObject {
    static let shared = PanelState()
    @Published var query = "" { didSet { if query != oldValue { selected = nil } } }
    /// 用上下鍵選到的項目（Item.id）
    @Published var selected: String?
    /// 每一列在面板裡的位置（SwiftUI 座標，左上為原點），按右鍵時用來找出點到哪一列
    var rowFrames: [String: CGRect] = [:]
    /// 清單可見區域，避免點到捲出畫面的列
    var listFrame: CGRect = .zero
    func row(at p: CGPoint) -> String? {
        guard listFrame.contains(p) else { return nil }
        return items.first { rowFrames[$0.id]?.contains(p) == true }?.id
    }

    var trimmed: String { query.trimmingCharacters(in: .whitespaces) }
    var allUpdates: [Item] { Store.shared.visibleItems.filter(\.hasUpdate).sorted { $0.sortName < $1.sortName } }
    /// 面板清單：可更新的項目，套用搜尋
    var items: [Item] {
        let q = trimmed
        guard !q.isEmpty else { return allUpdates }
        return allUpdates.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.vendor.localizedCaseInsensitiveContains(q)
                || $0.key.localizedCaseInsensitiveContains(q) || $0.source.title.localizedCaseInsensitiveContains(q)
        }
    }

    /// ↑ ↓：移動選取（沒選時 ↓ 選第一個、↑ 選最後一個）
    func move(_ d: Int) {
        let list = items
        guard !list.isEmpty else { return }
        if let s = selected, let i = list.firstIndex(where: { $0.id == s }) {
            selected = list[min(max(i + d, 0), list.count - 1)].id
        } else {
            selected = (d > 0 ? list.first : list.last)?.id
        }
    }

    /// Return：更新選到的項目。回傳 true 表示有處理（沒選到就交給搜尋框）
    func activate(close: () -> Void) -> Bool {
        guard let s = selected, let it = items.first(where: { $0.id == s }) else { return false }
        if it.source == .macOS { Updater.openSoftwareUpdate(); close(); return true }
        if it.update == nil, it.feed != nil { Actions.openDownload(it); close(); return true }
        guard it.update != nil, Runner.shared.job(for: it.id).map({ $0.status.finished }) ?? true else { return true }
        Actions.updateFromRow(it, fromPanel: true)
        return true
    }
}

/// 點選單列圖示後跳出的科技風面板（取代系統選單）。
struct MenuPanel: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var runner = Runner.shared
    @ObservedObject var ps = PanelState.shared
    @FocusState private var searchFocused: Bool
    var close: () -> Void

    private var allUps: [Item] { ps.allUpdates }
    private var q: String { ps.trimmed }
    private var ups: [Item] { ps.items }
    private var busy: Bool { store.loading || store.checking }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if runner.running || !runner.jobs.isEmpty { progress }
            list
            buttons
            Rectangle().fill(Theme.line).frame(height: 1)
            footer
        }
        .padding(14)
        .frame(width: 360)
        .background(TechBackground())
        .foregroundStyle(Theme.text)
        .themed()
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(L("Stackvane")).font(.system(size: 15, weight: .bold))
                HStack(spacing: 6) {
                    PulseDot(color: busy ? Theme.cyan : (store.updateCount > 0 ? Theme.red : store.confirmedUpToDate ? Theme.green : Theme.dim), pulsing: busy)
                    Text(store.statusText)
                        .font(Theme.mono(11)).foregroundStyle(Theme.dim).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(1)   // 可更新的數量比「上次檢查」重要，不能被切掉
            Spacer(minLength: 4)
            if let d = store.lastChecked, !busy {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(L("Last checked")).font(Theme.mono(9, .semibold)).foregroundStyle(Theme.dim).textCase(.uppercase)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(Age.stamp(d)).font(Theme.mono(13, .bold)).foregroundStyle(Theme.cyan)
                }
            }
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(runner.running ? L("Updating %@ of %@", min(runner.completedCount + 1, runner.jobs.count), runner.jobs.count)
                     : runner.summary)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(Int(runner.overall * 100))%").font(Theme.mono(12, .bold)).foregroundStyle(Theme.cyan)
            }
            NeonProgress(value: runner.overall, color: runner.running ? Theme.cyan : (runner.failedCount > 0 ? Theme.orange : Theme.green),
                         height: 6, scanning: runner.running)
            if let j = runner.currentJob {
                Text("\(j.item.name) · \(j.phase)").font(Theme.mono(10)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            FailureList(runner: runner, compact: true) { close(); AppDelegate.shared.openPermissions() }
        }
        .padding(10)
        .panel(glow: runner.running ? Theme.cyan : nil)
    }

    private var search: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(Theme.dim)
            TextField(L("Search name, vendor, description"), text: $ps.query)
                .textFieldStyle(.plain).font(.system(size: 12))
                .focused($searchFocused)
                .accessibilityLabel(L("Search name, vendor, description"))
            // ⌘F：跳到搜尋框
            Button("") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
            if !ps.query.isEmpty {
                Text("\(ups.count)/\(allUps.count)").font(Theme.mono(10)).foregroundStyle(Theme.dim)
                Button { ps.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dim) }
                    .buttonStyle(.plain).named(L("Clear"))
            }
        }
        .padding(.horizontal, 9).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.well))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line, lineWidth: 1))
    }

    @ViewBuilder private var list: some View {
        if !allUps.isEmpty { search }
        if ups.isEmpty, !q.isEmpty {
            Text(L("Nothing matches “%@”", q)).font(.system(size: 12)).foregroundStyle(Theme.dim)
                .frame(maxWidth: .infinity).padding(.vertical, 18).panel()
        } else if ups.isEmpty {
            HStack {
                Spacer()
                VStack(spacing: 6) {
                    // 只有真的都查過才打勾；沒網路或有來源查不到時照實說
                    let ok = store.confirmedUpToDate
                    let color = busy ? Theme.cyan : ok ? Theme.green : Theme.orange
                    Image(systemName: busy ? "antenna.radiowaves.left.and.right" : ok ? "checkmark.seal.fill"
                          : store.waitingForNetwork ? "wifi.slash" : "questionmark.circle")
                        .font(.system(size: 26)).foregroundStyle(color)
                        .shadow(color: color.opacity(0.7 * Theme.glow), radius: 8)
                        .accessibilityHidden(true)
                    Text(store.statusText)
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
                Spacer()
            }
            .padding(.vertical, 18)
            .panel()
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(ups) { it in row(it).id(it.id) }
                    }
                }
                .onChange(of: ps.selected) { _, id in
                    if let id { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) } }
                }
            }
            .frame(height: min(CGFloat(ups.count) * 44, 286))
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { ps.listFrame = g.frame(in: .global) }
                    .onChange(of: g.frame(in: .global)) { _, f in ps.listFrame = f }
            })
            .panel()
        }
    }

    private func row(_ it: Item) -> some View {
        let job = runner.shownJob(for: it)
        return HStack(spacing: 9) {
            Group {
                if let icon = store.icon(for: it) {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: it.source.symbol).foregroundStyle(it.source.color)
                }
            }
            .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(it.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                HStack(spacing: 4) {
                    Text(it.version).foregroundStyle(Theme.dim)
                    Image(systemName: "arrow.forward").font(.system(size: 7)).foregroundStyle(Theme.dim)
                    Text(it.latest ?? "").foregroundStyle(it.isMajorUpdate ? Theme.orange : Theme.green)
                }
                .font(Theme.mono(10)).lineLimit(1)
            }
            Spacer(minLength: 4)
            if let job, job.status == .running {
                NeonProgress(value: job.progress, height: 5, scanning: true).frame(width: 70)
            } else if let job, job.status == .queued {
                Chip(text: L("Queued"))
            } else if let job, job.status == .done {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.green)
            } else if it.source == .macOS {
                Button { Updater.openSoftwareUpdate(); close() } label: { Image(systemName: "arrow.up.forward.app") }
                    .buttonStyle(NeonButtonStyle(color: Theme.orange)).named(L("Open Software Update"))
            } else if it.update != nil {
                Button { Actions.updateFromRow(it, fromPanel: true) } label: { Image(systemName: "arrow.down") }
                    .buttonStyle(NeonButtonStyle(color: it.isMajorUpdate ? Theme.orange : Theme.cyan))
                    .named(L("Update"))
            } else if it.feed != nil {
                Button { Actions.openDownload(it); close() } label: { Image(systemName: "arrow.up.forward.app") }
                    .buttonStyle(NeonButtonStyle(color: it.isMajorUpdate ? Theme.orange : Theme.cyan))
                    .named(it.downloadPage != nil ? L("Download page") : L("Open to update"))
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(height: 44)
        .background {
            if ps.selected == it.id {
                RoundedRectangle(cornerRadius: 8).fill(Theme.cyan.opacity(0.14))
                    .overlay(alignment: .leading) {
                        Capsule().fill(Theme.cyan).frame(width: 3).padding(.vertical, 8).shadow(color: Theme.cyan, radius: 4)
                    }
                    .padding(.horizontal, 3)
            }
        }
        .contentShape(Rectangle())
        .background(GeometryReader { g in
            Color.clear
                .onAppear { ps.rowFrames[it.id] = g.frame(in: .global) }
                .onChange(of: g.frame(in: .global)) { _, f in ps.rowFrames[it.id] = f }
        })
        .contextMenu { rowMenu(it) }
        // 旁白：整列一起唸，列裡的按鈕變成這一列的動作
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(ps.selected == it.id ? .isSelected : [])
        // 點一下選取、點兩下更新
        .onTapGesture { ps.selected = it.id }
        .simultaneousGesture(TapGesture(count: 2).onEnded {
            ps.selected = it.id
            _ = ps.activate(close: close)
        })
    }

    /// 右鍵選單：跟主視窗相同的項目
    @ViewBuilder private func rowMenu(_ it: Item) -> some View {
        if it.update != nil {
            Button(L("Update…")) { Actions.updateFromRow(it, fromPanel: true) }
            Divider()
        } else if it.source == .macOS {
            Button(L("Open Software Update")) { Updater.openSoftwareUpdate(); close() }
            Divider()
        } else if it.feed != nil {
            Button(it.downloadPage != nil ? L("Download page") : L("Open to update")) { Actions.openDownload(it); close() }
            Divider()
        } else if it.source == .setapp {
            Button(L("Open Setapp")) { Setapp.open(); close() }
            Divider()
        }
        if let l = it.latest {
            if ReleaseNotes.page(for: it) != nil { Button(L("What's New")) { close(); ReleaseNotes.open(it) } }
            Button(L("Skip Version %@", l)) { Skips.skip(it) }
            Button(L("Never Show Updates")) { Skips.skipAll(it) }
            Divider()
        }
        if let p = it.path {
            Button(L("Show in Finder")) { close(); NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "") }
        }
        if let h = it.homepage, Shell.isWebURL(h), let u = URL(string: h) {
            Button(L("Open Website")) { close(); NSWorkspace.shared.open(u) }
        }
        Button(L("Copy Name")) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(it.name, forType: .string)
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            // 搜尋中：只更新符合的項目
            let targets = q.isEmpty ? store.updatable : ups.filter { $0.update != nil || $0.source == .macOS }
            Button { Actions.confirmAndUpdate(targets, fromPanel: true) } label: {
                Label(q.isEmpty ? (targets.isEmpty ? L("Update All…") : L("Update All (%@)…", targets.count))
                      : L("Update These %@…", targets.count), systemImage: "bolt.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NeonButtonStyle(color: Theme.green, filled: true))
            .disabled(targets.isEmpty || runner.running)
            Button { store.refresh(checkUpdates: true, manual: true) } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(NeonButtonStyle())
                .disabled(busy || runner.running)
                .named(L("Check for Updates Now"))
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button { close(); AppDelegate.shared.openWindow() } label: { Label(L("Open Stackvane…"), systemImage: "macwindow") }
                .buttonStyle(NeonButtonStyle(color: Theme.cyan))
            Spacer()
            Button { close(); AppDelegate.shared.openPermissions() } label: { Image(systemName: "lock.shield") }
                .buttonStyle(NeonButtonStyle(color: Theme.dim)).named(L("Permissions…"))
            Button { close(); AppDelegate.shared.openSettings() } label: { Image(systemName: "gearshape") }
                .buttonStyle(NeonButtonStyle(color: Theme.dim)).named(L("Settings…"))
            Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                .buttonStyle(NeonButtonStyle(color: Theme.red)).named(L("Quit Stackvane"))
        }
    }
}
