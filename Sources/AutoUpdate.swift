import Foundation

/// 「自動更新開發工具的小更新」（預設關閉）。
/// 檢查完後，在背景自動更新這些項目：
/// - 開發工具類的來源（Homebrew 命令列、npm、pip、uv、Cargo、Go、Rust、VS Code 擴充套件）
/// - 不是大版本更新、不需要管理員密碼、由 Stackvane 負責更新
/// App（App Store、Homebrew App 等）一律不自動更新，因為更新時可能要先把正在用的 App 結束。
/// 失敗的項目這次執行期間不再自動重試，避免一直重複。
@MainActor
enum AutoUpdate {
    static var enabled: Bool { UserDefaults.standard.bool(forKey: "autoUpdateDevTools") }

    private static var attempted = Set<String>()     // id@版本，這次執行期間試過的
    private(set) static var active = Set<String>()   // 這一批自動開始的項目 id

    private static func tag(_ i: Item) -> String { i.id + "@" + (i.latest ?? "") }

    static func candidates(_ ups: [Item], force: Bool = false) -> [Item] {
        guard enabled || force else { return [] }
        return ups.filter {
            $0.source.group == .dev && !$0.isMajorUpdate && $0.update != nil && $0.update?.sudo != true
                && $0.managedBy == nil && !attempted.contains(tag($0))
        }
    }

    /// 開始自動更新；正在更新別的東西時就等下一次檢查
    static func start(_ items: [Item]) {
        guard !items.isEmpty, !Runner.shared.running else { return }
        for i in items { attempted.insert(tag(i)) }
        active = Set(items.map(\.id))
        Log.info("auto update: \(items.count) items")
        Runner.shared.start(items)
    }

    /// Runner 全部做完時呼叫：自動更新的那批發一則總結通知
    static func finished(_ jobs: [Runner.Job]) {
        let mine = jobs.filter { active.contains($0.id) }
        active = []
        guard !mine.isEmpty else { return }
        let ok = mine.filter { $0.status == .done }.map(\.item.name)
        let failed = mine.filter { if case .failed = $0.status { return true } else { return false } }.map(\.item.name)
        Notifier.shared.postAutoSummary(ok: ok, failed: failed)
    }
}
