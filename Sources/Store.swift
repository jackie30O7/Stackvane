import AppKit
import Combine

/// Stackvane 的資料中心：所有項目、檢查狀態。Menu Bar 和主視窗都看這裡。
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var items: [Item] = []
    @Published private(set) var loading = false
    @Published private(set) var checking = false
    @Published private(set) var checkingMacOS = false     // macOS 系統更新另外查（要十幾秒，不擋其他結果）
    @Published private(set) var lastChecked: Date?
    @Published private(set) var notes: [Source: String] = [:]
    @Published private(set) var macOSUpdates: [String] = []

    /// 偵測到項目的來源。沒有任何項目的來源視為關閉，等偵測到了才自動出現。
    var availableSources: [Source] {
        let present = Set(items.map(\.source))
        return Source.allCases.filter { present.contains($0) }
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
    /// manual：使用者自己按「重新檢查」，連 macOS 系統更新也一定重新查
    func refresh(checkUpdates: Bool, manual: Bool = false) {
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
                if checkUpdates { self.checkForUpdates(forceMacOS: manual) }
            }
        }
    }

    func checkForUpdates(forceMacOS: Bool = false) {
        guard !checking else { return }
        checking = true
        let snapshot = items
        Task.detached(priority: .utility) {
            let outcome = UpdateCheck.run(items: snapshot, includeMacOS: false)
            await MainActor.run { self.apply(outcome) }
        }
        checkMacOS(force: forceMacOS)
    }

    /// macOS 系統更新：softwareupdate 要問 Apple 的伺服器，常常要十幾秒，所以另外跑。
    /// 自動檢查時，3 小時內查過就沿用上次的結果
    func checkMacOS(force: Bool) {
        guard !checkingMacOS else { return }
        if !force, let cached = MacOSUpdateCache.fresh(maxAge: 3 * 3600) { applyMacOS(cached); return }
        checkingMacOS = true
        Task.detached(priority: .utility) {
            let names = UpdateCheck.softwareUpdate()
            MacOSUpdateCache.save(names)
            await MainActor.run {
                self.checkingMacOS = false
                self.applyMacOS(names)
            }
        }
    }

    private func applyMacOS(_ names: [String]) {
        macOSUpdates = names
        if let idx = items.firstIndex(where: { $0.source == .macOS }) {
            items[idx].latest = names.isEmpty ? nil : names.joined(separator: "、")
        }
        Log.info("macOS check done: \(names.count)")
        guard !checking else { return }          // 其他來源還在查：等它們做完一起通知
        Notifier.shared.checkDone(visibleItems.filter(\.hasUpdate), quiet: [])
        NotificationCenter.default.post(name: .storeDidCheck, object: nil)
    }

    private func apply(_ o: UpdateCheck.Outcome) {
        for i in items.indices where items[i].source != .macOS {   // macOS 由 checkMacOS 另外填
            items[i].latest = o.latest[items[i].id]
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
