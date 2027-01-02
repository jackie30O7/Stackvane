import Foundation

/// 還沒做完的解除安裝。打開「完全取用磁碟」時 macOS 會要求重新打開 Stackvane，
/// 所以要記在檔案裡，重新打開後才能從中斷的地方繼續。
struct PendingUninstall: Codable, Equatable {
    var path: String
    var name: String
    var source: String
    var key: String
    var version: String
    var bundleID: String
    var leftovers: [String]        // 勾選要移走的
    var declined: [String] = []    // 原本會勾選、使用者取消的
    var confirmed = false          // 按過「解除安裝」
    var removed = false            // App 已經移除，只剩下檔案
    var record: String?            // 已經移走的部分的紀錄編號（見 PutBack）
    var date = Date()

    enum Next { case drop, review, carryOn }

    /// 重新打開後怎麼做：只有使用者確認過、而且 App 已經移走的才自動做完；App 還在就重新讓使用者確認
    func next(now: Date = Date(), exists: (String) -> Bool = Uninstaller.exists) -> Next {
        guard now.timeIntervalSince(date) < 7 * 86_400 else { return .drop }
        if exists(path) { return removed ? .drop : .review }      // 已經移走卻又出現：使用者重新安裝了
        return confirmed && leftovers.contains(where: exists) ? .carryOn : .drop
    }

    var item: Item? {
        guard let s = Source(rawValue: source) else { return nil }
        var x = Item(name: name, source: s, key: key, version: version)
        x.path = path
        x.detail = bundleID
        return x
    }

    // MARK: 存檔

    static var file: String { Shell.home + "/Library/Application Support/Stackvane/pending-uninstalls.json" }

    static func all(in f: String = file) -> [PendingUninstall] {
        FileManager.default.contents(atPath: f).flatMap { try? JSONDecoder().decode([PendingUninstall].self, from: $0) } ?? []
    }

    private static func write(_ a: [PendingUninstall], _ f: String) {
        guard !a.isEmpty else { try? FileManager.default.removeItem(atPath: f); return }
        guard let d = try? JSONEncoder().encode(a) else { return }
        try? d.write(to: URL(fileURLWithPath: f), options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: f)
    }

    /// 最新的放最前面
    func save(in f: String = file) { Self.write([self] + Self.all(in: f).filter { $0.path != path }, f) }
    static func drop(_ path: String, in f: String = file) {
        let a = all(in: f)
        if a.contains(where: { $0.path == path }) { write(a.filter { $0.path != path }, f) }
    }

    enum Outcome { case done, cancelled, failed(permission: Bool, password: Bool) }

    /// 佇列做完一項解除安裝時呼叫。因為權限或密碼而沒做完的留著，其他的不用再記
    static func finished(_ path: String, _ outcome: Outcome, record: String?, access: Bool, in f: String = file) {
        guard var p = all(in: f).first(where: { $0.path == path }) else { return }
        guard case .failed(let permission, let password) = outcome else { return drop(path, in: f) }
        if Uninstaller.exists(path) {
            if !permission { drop(path, in: f) }
            return
        }
        p.removed = true
        p.record = record ?? p.record
        p.leftovers = p.leftovers.filter(Uninstaller.exists)
        // 有權限還是移不動：重開也一樣，不要每次打開都再試
        if p.leftovers.isEmpty || access && !password && !permission { drop(path, in: f) } else { p.save(in: f) }
    }
}
