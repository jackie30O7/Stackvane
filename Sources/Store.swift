import AppKit
import Combine

/// Stackvane 的資料中心：所有項目、檢查狀態。Menu Bar 和主視窗都看這裡。
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var items: [Item] = []
    @Published private(set) var loading = false
    @Published private(set) var checking = false
    @Published private(set) var lastChecked: Date?
    @Published private(set) var notes: [Source: String] = [:]
    @Published private(set) var macOSUpdates: [String] = []

    /// 這台電腦有裝的來源（沒裝的工具不顯示）。
    var availableSources: [Source] {
        // 有項目，或電腦上有裝這個工具（即使目前沒裝任何東西，例如 uv 工具 0 個）就顯示
        Source.allCases.filter { src in
            items.contains { $0.source == src } || (src.tool.map { Shell.which($0) != nil } ?? false)
        }
    }

    /// 扣掉在設定裡隱藏的來源
    var visibleItems: [Item] {
        let hidden = Prefs.hiddenSources
        return Skips.apply(hidden.isEmpty ? items : items.filter { !hidden.contains($0.source) })
    }
    var updatable: [Item] { visibleItems.filter { $0.hasUpdate && ($0.update != nil || $0.source == .macOS) } }
    var updateCount: Int { visibleItems.filter(\.hasUpdate).count }

    private var iconCache: [String: NSImage] = [:]

    func icon(for item: Item) -> NSImage? {
        guard let p = item.path, item.source.group == .apps else { return nil }
        if let i = iconCache[p] { return i }
        let i = NSWorkspace.shared.icon(forFile: p)
        i.size = NSSize(width: 18, height: 18)
        iconCache[p] = i
        return i
    }

    /// 重新讀取本機清單；checkUpdates 為 true 時接著連網路檢查更新。
    func refresh(checkUpdates: Bool) {
        guard !loading else { return }
        loading = true
        let previous = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        Task.detached(priority: .userInitiated) {
            var fresh = Inventory.collect()
            // 版本沒變的項目，保留上次查到的新版本資訊
            for i in fresh.indices {
                if let old = previous[fresh[i].id], old.version == fresh[i].version { fresh[i].latest = old.latest }
            }
            fresh.sort { $0.sortName < $1.sortName }
            let list = fresh
            await MainActor.run {
                self.items = list
                self.loading = false
                Log.info("items: \(list.count)")
                if checkUpdates { self.checkForUpdates() }
            }
        }
    }

    func checkForUpdates() {
        guard !checking else { return }
        checking = true
        let snapshot = items
        Task.detached(priority: .utility) {
            let outcome = UpdateCheck.run(items: snapshot)
            await MainActor.run { self.apply(outcome) }
        }
    }

    private func apply(_ o: UpdateCheck.Outcome) {
        for i in items.indices {
            items[i].latest = o.latest[items[i].id]
        }
        macOSUpdates = o.macOSUpdates
        if let idx = items.firstIndex(where: { $0.source == .macOS }) {
            items[idx].latest = o.macOSUpdates.isEmpty ? nil : o.macOSUpdates.joined(separator: "、")
        }
        notes = o.notes
        lastChecked = Date()
        checking = false
        Log.info("check done: \(updateCount) updates")
        let ups = visibleItems.filter(\.hasUpdate)
        let auto = AutoUpdate.candidates(ups)
        // 要自動更新的就不另外通知「有新的更新」，做完後會發一則總結
        Notifier.shared.checkDone(ups, quiet: Set(auto.map(\.id)))
        AutoUpdate.start(auto)
        NotificationCenter.default.post(name: .storeDidCheck, object: nil)
    }
}

extension Notification.Name {
    static let storeDidCheck = Notification.Name("storeDidCheck")
}
