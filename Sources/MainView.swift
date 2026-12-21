import SwiftUI

enum Filter: Hashable {
    case all, updates, source(Source)
}

/// 視窗的畫面狀態。命令列工具附的 Swift 沒有 SwiftUI 的 @State 巨集，所以改用 ObservableObject。
@MainActor
final class ViewState: ObservableObject {
    @Published var filter: Filter? = .all
    @Published var search = ""
    @Published var selection = Set<Item.ID>()
    @Published var sortOrder = [KeyPathComparator(\Item.sortName)]
}

struct MainView: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var vs: ViewState
    @AppStorage("showDependencies") private var showDeps = false

    private var filter: Filter? { vs.filter }
    private var search: String { vs.search }
    private var sortOrder: [KeyPathComparator<Item>] { vs.sortOrder }

    private var visible: [Item] {
        var list = store.items
        if !showDeps { list = list.filter { !$0.isDependency } }
        switch filter ?? .all {
        case .all: break
        case .updates: list = list.filter(\.hasUpdate)
        case .source(let s): list = list.filter { $0.source == s }
        }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter {
                $0.name.localizedCaseInsensitiveContains(q) || $0.vendor.localizedCaseInsensitiveContains(q)
                    || $0.detail.localizedCaseInsensitiveContains(q) || $0.key.localizedCaseInsensitiveContains(q)
            }
        }
        return list.sorted(using: sortOrder)
    }

    private func count(_ s: Source) -> (all: Int, updates: Int) {
        let l = store.items.filter { $0.source == s && (showDeps || !$0.isDependency) }
        return (l.count, l.filter(\.hasUpdate).count)
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $vs.filter) {
                Section {
                    sidebarRow("全部", symbol: "square.grid.2x2",
                               count: store.items.filter { showDeps || !$0.isDependency }.count, updates: 0)
                        .tag(Filter.all)
                    sidebarRow("可更新", symbol: "arrow.down.circle", count: store.updateCount, updates: 0)
                        .tag(Filter.updates)
                }
                ForEach(Source.Group.allCases, id: \.self) { g in
                    let sources = store.availableSources.filter { $0.group == g }
                    if !sources.isEmpty {
                        Section(g.rawValue) {
                            ForEach(sources) { s in
                                let c = count(s)
                                sidebarRow(s.title, symbol: s.symbol, count: c.all, updates: c.updates)
                                    .tag(Filter.source(s))
                            }
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            VStack(spacing: 0) {
                notesBanner
                table
                Divider()
                statusBar
            }
            .searchable(text: $vs.search, placement: .toolbar, prompt: "搜尋名稱、提供商、說明")
            .toolbar { toolbar }
        }
        .frame(minWidth: 900, minHeight: 500)
    }

    // MARK: 側邊欄

    private func sidebarRow(_ title: String, symbol: String, count: Int, updates: Int) -> some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            if updates > 0 {
                Text("\(updates)")
                    .font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(.orange))
                    .help("\(updates) 個可更新")
            }
            Text("\(count)").foregroundStyle(.secondary).monospacedDigit()
        }
    }

    // MARK: 表格

    private var table: some View {
        Table(visible, selection: $vs.selection, sortOrder: $vs.sortOrder) {
            TableColumn("名稱", value: \.sortName) { item in
                HStack(spacing: 6) {
                    if let icon = store.icon(for: item) {
                        Image(nsImage: icon)
                    } else {
                        Image(systemName: item.source.symbol).frame(width: 18).foregroundStyle(.secondary)
                    }
                    Text(item.name).lineLimit(1)
                    if item.isDependency {
                        Text("相依").font(.caption2).foregroundStyle(.secondary)
                            .padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 3).stroke(.secondary.opacity(0.5)))
                    }
                }
                .help(item.path ?? item.key)
            }
            .width(min: 180, ideal: 240)
            TableColumn("來源", value: \.sortSource) { Text($0.source.title).foregroundStyle(.secondary) }
                .width(min: 90, ideal: 120)
            TableColumn("版本", value: \.version) { Text($0.version).monospacedDigit().lineLimit(1) }
                .width(min: 70, ideal: 100)
            TableColumn("可更新到", value: \.sortLatest) { item in
                if let l = item.latest {
                    HStack(spacing: 3) {
                        Text(l).monospacedDigit().lineLimit(1)
                        if item.isMajorUpdate { Image(systemName: "exclamationmark.triangle.fill") }
                    }
                    .foregroundStyle(item.isMajorUpdate ? .orange : .green)
                    .help(item.isMajorUpdate ? "大版本更新：通常改動較大，付費軟體可能要重新購買授權" : "有新版本")
                }
            }
            .width(min: 80, ideal: 110)
            TableColumn("提供商", value: \.vendor) { Text($0.vendor).lineLimit(1) }
                .width(min: 100, ideal: 160)
            TableColumn("說明", value: \.detail) { Text($0.detail).foregroundStyle(.secondary).lineLimit(1).help($0.detail) }
        }
        .contextMenu(forSelectionType: Item.ID.self) { ids in
            let chosen = store.items.filter { ids.contains($0.id) }
            let canUpdate = chosen.filter { $0.hasUpdate && ($0.update != nil || $0.source == .macOS) }
            Button(canUpdate.count > 1 ? "更新這 \(canUpdate.count) 個…" : "更新…") { Actions.confirmAndUpdate(canUpdate) }
                .disabled(canUpdate.isEmpty)
            Divider()
            if chosen.count == 1, let it = chosen.first {
                if let p = it.path { Button("在 Finder 中顯示") { NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "") } }
                if let h = it.homepage, let u = URL(string: h) { Button("打開網頁") { NSWorkspace.shared.open(u) } }
                if let m = it.managedBy { Text(m) }
            }
            Button("複製名稱") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(chosen.map(\.name).joined(separator: "\n"), forType: .string)
            }
        } primaryAction: { ids in
            guard let it = store.items.first(where: { ids.contains($0.id) }) else { return }
            if let p = it.path, it.source.group == .apps { NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "") }
            else if let h = it.homepage, let u = URL(string: h) { NSWorkspace.shared.open(u) }
        }
        .overlay {
            if store.items.isEmpty && store.loading { ProgressView("正在讀取已安裝的程式…") }
            else if visible.isEmpty { Text(search.isEmpty ? "這裡沒有項目" : "找不到符合「\(search)」的項目").foregroundStyle(.secondary) }
        }
    }

    // MARK: 上方提醒、下方狀態列、工具列

    @ViewBuilder private var notesBanner: some View {
        if !store.notes.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(store.notes.sorted { $0.key.title < $1.key.title }, id: \.key) { _, note in
                    Label(note, systemImage: "exclamationmark.triangle").font(.callout)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background(.yellow.opacity(0.15))
        }
    }

    private var statusBar: some View {
        HStack {
            Text("顯示 \(visible.count) 項 · 可更新 \(store.updateCount) 項")
            Spacer()
            if store.loading { ProgressView().controlSize(.small); Text("讀取中…") }
            else if store.checking { ProgressView().controlSize(.small); Text("正在檢查更新…") }
            else if let d = store.lastChecked { Text("上次檢查：" + d.formatted(date: .omitted, time: .shortened)) }
        }
        .font(.callout).foregroundStyle(.secondary)
        .padding(.horizontal, 10).padding(.vertical, 5)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Toggle(isOn: $showDeps) { Label("顯示相依套件", systemImage: "point.3.connected.trianglepath.dotted") }
                .help("顯示被其他套件自動拉進來的 Homebrew 相依套件")
            Button { store.refresh(checkUpdates: true) } label: { Label("檢查更新", systemImage: "arrow.clockwise") }
                .disabled(store.loading || store.checking)
                .help("重新讀取清單並檢查更新")
            Button { Actions.confirmAndUpdate(store.updatable) } label: { Label("全部更新", systemImage: "arrow.down.circle") }
                .disabled(store.updatable.isEmpty)
                .help("在終端機更新所有可更新的項目")
        }
    }
}
