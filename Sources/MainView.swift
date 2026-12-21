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
    @AppStorage("hiddenSources") private var hiddenRaw = ""   // 讓隱藏來源一改就重畫

    private var base: [Item] { _ = hiddenRaw; return store.visibleItems }

    private var visible: [Item] {
        var list = base
        switch vs.filter ?? .all {
        case .all: if !showDeps { list = list.filter { !$0.isDependency } }
        case .updates: list = list.filter(\.hasUpdate)   // 可更新的相依套件也列出，數字才對得上
        case .source(let s):
            list = list.filter { $0.source == s }
            if !showDeps { list = list.filter { !$0.isDependency } }
        }
        let q = vs.search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter {
                $0.name.localizedCaseInsensitiveContains(q) || $0.vendor.localizedCaseInsensitiveContains(q)
                    || $0.detail.localizedCaseInsensitiveContains(q) || $0.key.localizedCaseInsensitiveContains(q)
            }
        }
        return list.sorted(using: vs.sortOrder)
    }

    private func count(_ s: Source) -> (all: Int, updates: Int) {
        let l = base.filter { $0.source == s }
        return (l.filter { showDeps || !$0.isDependency }.count, l.filter(\.hasUpdate).count)
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $vs.filter) {
                Section {
                    sidebarRow(L("All"), symbol: "square.grid.2x2",
                               count: base.filter { showDeps || !$0.isDependency }.count, updates: 0)
                        .tag(Filter.all)
                    sidebarRow(L("Updates"), symbol: "arrow.down.circle", count: store.updateCount, updates: 0)
                        .tag(Filter.updates)
                }
                ForEach(Source.Group.allCases, id: \.self) { g in
                    let sources = store.availableSources.filter { $0.group == g && !Prefs.hiddenSources.contains($0) }
                    if !sources.isEmpty {
                        Section(g.title) {
                            ForEach(sources) { s in
                                let c = count(s)
                                sidebarRow(s.title, symbol: s.symbol, count: c.all, updates: c.updates)
                                    .tag(Filter.source(s))
                            }
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230)
        } detail: {
            VStack(spacing: 0) {
                notesBanner
                table
                Divider()
                statusBar
            }
            .searchable(text: $vs.search, placement: .toolbar, prompt: L("Search name, vendor, description"))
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
                Text(verbatim: "\(updates)")
                    .font(.caption.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(.red))
                    .help(L("%@ updates available", updates))
            }
            Text(verbatim: "\(count)").foregroundStyle(.secondary).monospacedDigit()
        }
    }

    // MARK: 表格

    private var table: some View {
        Table(visible, selection: $vs.selection, sortOrder: $vs.sortOrder) {
            TableColumn(L("Name"), value: \.sortName) { item in
                HStack(spacing: 6) {
                    if let icon = store.icon(for: item) {
                        Image(nsImage: icon)
                    } else {
                        Image(systemName: item.source.symbol).frame(width: 18).foregroundStyle(.secondary)
                    }
                    Text(item.name).lineLimit(1)
                    if item.isDependency {
                        Text(L("dependency")).font(.caption2).foregroundStyle(.secondary)
                            .padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 3).stroke(.secondary.opacity(0.5)))
                    }
                }
                .help(item.path ?? item.key)
            }
            .width(min: 180, ideal: 240)
            TableColumn(L("Source"), value: \.sortSource) { Text($0.source.title).foregroundStyle(.secondary) }
                .width(min: 90, ideal: 130)
            TableColumn(L("Version"), value: \.version) { Text($0.version).monospacedDigit().lineLimit(1) }
                .width(min: 70, ideal: 100)
            TableColumn(L("Available"), value: \.sortLatest) { item in
                if let l = item.latest {
                    HStack(spacing: 3) {
                        Text(l).monospacedDigit().lineLimit(1)
                        if item.isMajorUpdate { Image(systemName: "exclamationmark.triangle.fill") }
                    }
                    .foregroundStyle(item.isMajorUpdate ? .orange : .green)
                    .help(item.isMajorUpdate ? L("Major update: usually bigger changes; paid apps may need a new license") : L("A new version is available"))
                }
            }
            .width(min: 80, ideal: 110)
            TableColumn(L("Vendor"), value: \.vendor) { Text($0.vendor).lineLimit(1) }
                .width(min: 100, ideal: 160)
            TableColumn(L("Description"), value: \.detail) { Text($0.detail).foregroundStyle(.secondary).lineLimit(1).help($0.detail) }
        }
        .contextMenu(forSelectionType: Item.ID.self) { ids in
            let chosen = store.items.filter { ids.contains($0.id) }
            let canUpdate = chosen.filter { $0.hasUpdate && ($0.update != nil || $0.source == .macOS) }
            Button(canUpdate.count > 1 ? L("Update These %@…", canUpdate.count) : L("Update…")) { Actions.confirmAndUpdate(canUpdate) }
                .disabled(canUpdate.isEmpty)
            Divider()
            if chosen.count == 1, let it = chosen.first {
                if let p = it.path { Button(L("Show in Finder")) { NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "") } }
                if let h = it.homepage, let u = URL(string: h) { Button(L("Open Website")) { NSWorkspace.shared.open(u) } }
                if let m = it.managedBy { Text(m) }
            }
            Button(L("Copy Name")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(chosen.map(\.name).joined(separator: "\n"), forType: .string)
            }
        } primaryAction: { ids in
            guard let it = store.items.first(where: { ids.contains($0.id) }) else { return }
            if let p = it.path, it.source.group == .apps { NSWorkspace.shared.selectFile(p, inFileViewerRootedAtPath: "") }
            else if let h = it.homepage, let u = URL(string: h) { NSWorkspace.shared.open(u) }
        }
        .overlay {
            if store.items.isEmpty && store.loading { ProgressView(L("Reading installed apps…")) }
            else if visible.isEmpty {
                Text(vs.search.isEmpty ? L("Nothing here") : L("Nothing matches “%@”", vs.search)).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: 上方提醒、下方狀態列、工具列

    @ViewBuilder private var notesBanner: some View {
        let notes = store.notes.filter { !Prefs.hiddenSources.contains($0.key) }
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(notes.sorted { $0.key.title < $1.key.title }, id: \.key) { _, note in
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
            Text(L("Showing %@ · %@ updates", visible.count, store.updateCount))
            Spacer()
            if store.loading { ProgressView().controlSize(.small); Text(L("Reading…")) }
            else if store.checking { ProgressView().controlSize(.small); Text(L("Checking for updates…")) }
            else if let d = store.lastChecked { Text(L("Last checked: %@", d.formatted(date: .omitted, time: .shortened))) }
        }
        .font(.callout).foregroundStyle(.secondary)
        .padding(.horizontal, 10).padding(.vertical, 5)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Toggle(isOn: $showDeps) { Label(L("Show Dependencies"), systemImage: "point.3.connected.trianglepath.dotted") }
                .help(L("Show Homebrew packages that were installed only because another package needs them"))
            Button { store.refresh(checkUpdates: true) } label: { Label(L("Check for Updates"), systemImage: "arrow.clockwise") }
                .disabled(store.loading || store.checking)
                .help(L("Reload the list and check for updates"))
            Button { Actions.confirmAndUpdate(store.updatable) } label: { Label(L("Update All"), systemImage: "arrow.down.circle") }
                .disabled(store.updatable.isEmpty)
                .help(L("Update everything that has an update, in Terminal"))
            Button { AppDelegate.shared.openSettings() } label: { Label(L("Settings"), systemImage: "gearshape") }
                .help(L("Settings…"))
        }
    }
}
