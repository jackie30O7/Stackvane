import AppKit
import Combine
import Network

/// Stackvane 的資料中心：所有項目、檢查狀態。Menu Bar 和主視窗都看這裡。
@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var items: [Item] = []
    #if DEBUG
    func setItemsForTesting(_ list: [Item]) { items = list }
    #endif
    @Published private(set) var loading = false
    @Published private(set) var checking = false
    @Published private(set) var checkingMacOS = false     // macOS 系統更新另外查（要十幾秒，不擋其他結果）
    @Published private(set) var lastChecked: Date?
    @Published private(set) var notes: [Source: String] = [:]
    @Published private(set) var macOSUpdates: [String] = []
    /// macOS 系統更新查成功了嗎；nil = 還沒查完過
    @Published private(set) var macOSChecked: Bool?
    @Published private(set) var failedSources: Set<Source> = []   // 上次沒查成功的來源
    @Published private(set) var waitingForNetwork = false          // 沒網路：等連上再查

    /// 上次開始檢查的時間（定時檢查用時鐘時間算，睡眠的時間也算進去）
    private(set) var lastAttempt = Date()
    private var online = true
    private let pathMonitor = NWPathMonitor()

    private init() {
        #if DEBUG
        if CommandLine.arguments.contains("--self-test") { return }   // 自動測試會模擬斷網，不能被真實的網路狀態蓋掉
        #endif
        pathMonitor.pathUpdateHandler = { path in
            let ok = path.status != .unsatisfied
            Task { @MainActor in Store.shared.networkChanged(ok) }
        }
        pathMonitor.start(queue: DispatchQueue(label: "stackvane.network"))
    }

    func networkChanged(_ ok: Bool) {
        guard ok != online else { return }
        online = ok
        if !ok && checking { droppedDuringCheck = true }
        Log.info("network: \(ok ? "online" : "offline")")
        guard ok, waitingForNetwork else { return }
        // 剛連上時 DNS 可能還沒好，等幾秒再查
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            guard self.online, self.waitingForNetwork, !Runner.shared.running else { return }
            self.refresh(checkUpdates: true)
        }
    }

    /// 有來源沒查成功（不算隱藏的來源）
    var incomplete: Bool {
        !failedSources.subtracting(Prefs.hiddenSources).isEmpty || (macOSChecked == false && !Prefs.hiddenSources.contains(.macOS))
    }
    /// macOS 系統更新比較慢，其他來源都查完了還在等它
    private var waitingForMacOS: Bool { checkingMacOS && macOSChecked == nil && !Prefs.hiddenSources.contains(.macOS) }

    /// 面板和主視窗共用的狀態文字
    var statusText: String {
        if loading || checking { return L("Checking for updates…") }
        if waitingForNetwork { return L("Offline: will check when reconnected") }
        if lastChecked == nil { return L("Not checked yet") }
        if updateCount > 0 { return L("%@ updates available", updateCount) }
        if waitingForMacOS { return L("Checking for updates…") }
        return incomplete ? L("Some sources couldn't be checked") : L("Everything is up to date ✓")
    }
    /// 只有真的都查過、都沒有更新，才能亮綠燈
    var confirmedUpToDate: Bool { lastChecked != nil && !waitingForNetwork && !incomplete && !waitingForMacOS && updateCount == 0 }

    /// 這個來源查過而且查成功了，才能說它的項目是最新的
    func wasChecked(_ source: Source) -> Bool {
        source == .macOS ? macOSChecked == true : lastChecked != nil && !failedSources.contains(source)
    }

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
        // 正在讀清單：記下來，等它做完再檢查一次
        guard !loading else { if checkUpdates { recheckNeeded = true } else { rereadNeeded = true }; return }
        loading = true
        rereadNeeded = false
        if checkUpdates { recheckNeeded = false }
        Task.detached(priority: .userInitiated) {
            var fresh = Inventory.collect(sync: false)
            fresh.sort { $0.sortName < $1.sortName }
            let sorted = fresh
            await MainActor.run {
                // 版本沒變的項目，保留查到的新版本資訊。要用「現在」的清單：讀清單的途中可能剛好查完了
                let previous = Dictionary(self.items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
                var list = sorted
                for i in list.indices {
                    if let old = previous[list[i].id], old.version == list[i].version { list[i].latest = old.latest }
                }
                self.items = list
                self.iconCache.removeAll()   // App 更新後圖示可能換了
                self.loading = false
                Log.info("items: \(list.count)")
                if checkUpdates { self.checkForUpdates(forceMacOS: manual); self.syncData() } else { self.recheckIfNeeded() }
                if self.rereadNeeded { self.refresh(checkUpdates: false) }
            }
        }
    }

    private var syncing = false
    private var rereadNeeded = false      // 讀清單的途中又要求重讀（例如換了語言）
    private var droppedDuringCheck = false   // 這次檢查的途中斷過網路
    private var recheckNeeded = false     // 對照資料換新了，或檢查到一半又要求檢查：等目前的做完再查一次

    /// 清單顯示之後才在背景下載對照資料；有換新的話再檢查一次
    private func syncData() {
        guard online, !syncing else { return }
        syncing = true
        Task.detached(priority: .utility) {
            let changed = Inventory.syncData()
            await MainActor.run {
                self.syncing = false
                guard changed else { return }
                Log.info("lookup data updated")
                self.recheckNeeded = true
                self.recheckIfNeeded()
            }
        }
    }

    private func recheckIfNeeded() {
        guard recheckNeeded, !loading, !checking, !Runner.shared.running else { return }   // 更新做完後本來就會再檢查
        recheckNeeded = false
        refresh(checkUpdates: true)
    }

    func checkForUpdates(forceMacOS: Bool = false) {
        guard !checking else { recheckNeeded = true; return }
        lastAttempt = Date()
        waitingForNetwork = !online
        droppedDuringCheck = false
        guard online else { Log.info("check postponed: offline"); return }
        checking = true
        let snapshot = items
        Task.detached(priority: .utility) {
            let outcome = UpdateCheck.run(items: snapshot, includeMacOS: false)
            await MainActor.run { self.apply(outcome, checked: snapshot) }
        }
        checkMacOS(force: forceMacOS)
    }

    /// macOS 系統更新：softwareupdate 要問 Apple 的伺服器，常常要十幾秒，所以另外跑。
    /// 自動檢查時，不久前查過就沿用上次的結果
    func checkMacOS(force: Bool) {
        guard !checkingMacOS else { return }
        if !force, let cached = MacOSUpdateCache.fresh() { applyMacOS(cached); return }
        checkingMacOS = true
        Task.detached(priority: .utility) {
            let names = UpdateCheck.softwareUpdate()
            if let names { MacOSUpdateCache.save(names) }
            await MainActor.run { self.finishMacOS(names) }
        }
    }

    /// names = nil：沒查成功，沿用上次的結果，但不能說全部都是最新
    func finishMacOS(_ names: [String]?) {
        checkingMacOS = false
        if let names { applyMacOS(names); return }
        macOSChecked = false
        Log.info("macOS check failed, keeping the last result")
        NotificationCenter.default.post(name: .storeDidCheck, object: nil)
    }

    private func applyMacOS(_ names: [String]) {
        macOSUpdates = names
        macOSChecked = true
        if let idx = items.firstIndex(where: { $0.source == .macOS }) {
            items[idx].latest = names.isEmpty ? nil : names.joined(separator: "、")
        }
        Log.info("macOS check done: \(names.count)")
        guard !checking else { return }          // 其他來源還在查：等它們做完一起通知
        Notifier.shared.checkDone(visibleItems.filter(\.hasUpdate), quiet: [])
        NotificationCenter.default.post(name: .storeDidCheck, object: nil)
    }

    private func apply(_ o: UpdateCheck.Outcome, checked: [Item]) {
        // 用「id＋版本」的集合比對：就算有兩個項目 id 相同、版本不同，也不會一直以為版本變了而重查不停
        let seen = Set(checked.map { [$0.id, $0.version] })
        for i in items.indices where items[i].source != .macOS {   // macOS 由 checkMacOS 另外填
            // 檢查途中剛好更新完的項目：這次查的是舊版本，不能套用
            // 那就再查一次，不然會沒查過就顯示已是最新
            guard seen.contains([items[i].id, items[i].version]) else { recheckNeeded = true; continue }
            // 沒查成功的來源沿用上次的結果，不要讓更新憑空消失
            let kept = o.failed.contains(items[i].source) ? items[i].latest : nil
            items[i].latest = o.latest[items[i].id] ?? kept
        }
        failedSources = o.failed
        // 檢查途中斷過網路：連上了就再查一次，還沒連上就等連上
        if droppedDuringCheck && !o.failed.isEmpty {
            if online { recheckNeeded = true } else { waitingForNetwork = true }
        }
        droppedDuringCheck = false
        notes = o.notes
        lastChecked = Date()
        checking = false
        Log.info("check done: \(updateCount) updates")
        let ups = visibleItems.filter(\.hasUpdate)
        let auto = AutoUpdate.candidates(ups)
        // 要自動更新的就不另外通知「有新的更新」，做完後會發一則總結
        Notifier.shared.checkDone(ups, quiet: Set(auto.map(\.id)))
        AutoUpdate.start(auto)
        recheckIfNeeded()
        NotificationCenter.default.post(name: .storeDidCheck, object: nil)
    }
}

extension Notification.Name {
    static let storeDidCheck = Notification.Name("storeDidCheck")
}
