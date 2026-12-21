import AppKit
import UserNotifications

/// 有新的更新時跳出 macOS 通知。
/// 只通知「上一次檢查還沒有」的更新（同一個版本只通知一次），略過的版本和隱藏的來源不算。
/// 點通知會打開選單列面板。
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    private let seenKey = "notifiedUpdates"

    /// 設定裡的開關，預設打開（還要 macOS 允許通知才會真的跳出來）
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: "notifyNewUpdates") == nil ? true : UserDefaults.standard.bool(forKey: "notifyNewUpdates")
    }

    func setUp() { UNUserNotificationCenter.current().delegate = self }

    /// Store 每檢查完一次呼叫
    func checkDone(_ ups: [Item], quiet: Set<String> = []) {
        func tag(_ i: Item) -> String { i.id + "@" + (i.latest ?? "") }
        let d = UserDefaults.standard
        let now = ups.map(tag)
        guard let seenList = d.stringArray(forKey: seenKey) else {
            d.set(now, forKey: seenKey)   // 第一次：先記下現有的，不通知
            return
        }
        let seen = Set(seenList)
        let new = ups.filter { !seen.contains(tag($0)) && !quiet.contains($0.id) }
        d.set(now, forKey: seenKey)
        guard Self.enabled, !new.isEmpty else { return }
        post(new)
    }

    private func post(_ new: [Item]) {
        let c = UNMutableNotificationContent()
        if new.count == 1, let it = new.first {
            c.title = L("New update: %@", it.name)
            c.body = "\(it.version) → \(it.latest ?? "")" + (it.isMajorUpdate ? "  ⚠️ " + L("Major update") : "")
        } else {
            c.title = L("%@ new updates", new.count)
            let names = new.prefix(4).map(\.name).joined(separator: ", ")
            c.body = new.count > 4 ? L("%@ and %@ more", names, new.count - 4) : names
        }
        c.sound = nil
        let req = UNNotificationRequest(identifier: "new-updates", content: c, trigger: nil)
        Task {
            let s = await UNUserNotificationCenter.current().notificationSettings()
            guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else {
                Log.info("notification skipped: not allowed")
                return
            }
            try? await UNUserNotificationCenter.current().add(req)
            Log.info("notification posted: \(new.count) new")
        }
    }

    /// 自動更新做完後的總結
    func postAutoSummary(ok: [String], failed: [String]) {
        guard Self.enabled else { return }
        let c = UNMutableNotificationContent()
        c.title = L("Automatically updated %@ developer tools", ok.count)
        var body = ok.prefix(4).joined(separator: ", ")
        if ok.count > 4 { body = L("%@ and %@ more", body, ok.count - 4) }
        if !failed.isEmpty { body += (body.isEmpty ? "" : "\n") + L("Failed: %@", failed.joined(separator: ", ")) }
        c.body = body
        let req = UNNotificationRequest(identifier: "auto-update", content: c, trigger: nil)
        Task {
            let s = await UNUserNotificationCenter.current().notificationSettings()
            guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else { return }
            try? await UNUserNotificationCenter.current().add(req)
            Log.info("auto update notification: \(ok.count) ok, \(failed.count) failed")
        }
    }

    // MARK: 權限

    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// 讓 macOS 跳出「允許通知」的詢問
    @discardableResult
    static func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge])) ?? false
    }

    static func openSettings() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=local.stackvane") {
            NSWorkspace.shared.open(u)
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .list] }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run { AppDelegate.shared.showPanel() }
    }
}
