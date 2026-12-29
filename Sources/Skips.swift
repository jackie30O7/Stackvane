import Foundation

/// 「略過這個版本」：記住每個項目略過的新版本號。
/// 略過的版本不算進可更新數量，也不會讓選單列亮紅燈；之後出了更新的版本會再出現。
@MainActor
enum Skips {
    private static let key = "skippedVersions"

    static var map: [String: String] { UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:] }

    static func skip(_ it: Item) {
        guard let l = it.latest else { return }
        var m = map; m[it.id] = l
        save(m)
    }

    /// 記在版本號的位置，表示這個項目的所有更新都不顯示
    private static let every = "*"

    /// 「永遠不顯示更新」
    static func skipAll(_ it: Item) {
        var m = map; m[it.id] = every
        save(m)
    }

    static func unskip(_ id: String) {
        var m = map; m[id] = nil
        save(m)
    }

    private static func save(_ m: [String: String]) {
        UserDefaults.standard.set(m, forKey: key)
        Store.shared.objectWillChange.send()
    }

    /// 把略過的版本套到項目上：latest 清掉，改記在 skippedVersion
    static func apply(_ items: [Item]) -> [Item] {
        let m = map
        guard !m.isEmpty else { return items }
        return items.map { it in
            guard let s = m[it.id], s == every || s == it.latest else { return it }
            var x = it
            x.latest = nil
            x.skippedVersion = it.latest
            x.neverUpdates = s == every
            return x
        }
    }
}

/// 更新紀錄：每更新完一項（成功或失敗）記一筆，存在 Application Support/Stackvane/history.json
@MainActor
final class UpdateHistory: ObservableObject {
    static let shared = UpdateHistory()

    struct Entry: Codable, Identifiable, Hashable {
        var id = UUID()
        var date: Date
        var name: String
        var source: String
        var from: String
        var to: String
        var ok: Bool
        var reason: String?
        var action: String?      // 「install」、「remove」或「restore」；nil 是更新
        var undo: String?        // 解除安裝的紀錄編號，用來放回去（見 PutBack.swift）

        /// 顯示用：版本的變化，或安裝、移除了哪一版
        var change: String {
            switch action {
            case "install": L("Installed") + (to.isEmpty ? "" : " " + to)
            case "remove": L("Removed") + " " + from
            case "restore": L("Put back")
            default: to.isEmpty ? from : "\(from) → \(to)"
            }
        }
    }

    @Published private(set) var entries: [Entry] = []
    private let url: URL = {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Stackvane", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d.appendingPathComponent("history.json")
    }()

    private init() {
        if let d = try? Data(contentsOf: url) {
            let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
            if let e = try? dec.decode([Entry].self, from: d) { entries = e } else {
                // 檔案壞了：移到旁邊留著，下次存檔才不會把它蓋掉
                let aside = url.deletingLastPathComponent().appendingPathComponent("history-damaged.json")
                try? FileManager.default.removeItem(at: aside)
                try? FileManager.default.moveItem(at: url, to: aside)
            }
        }
    }

    func add(_ e: Entry) {
        entries.insert(e, at: 0)
        if entries.count > 300 { entries.removeLast(entries.count - 300) }
        save()
    }

    func clear() { entries.compactMap(\.undo).forEach { Uninstaller.forget($0) }; entries = []; save() }

    private func save() {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = .prettyPrinted
        if let d = try? enc.encode(entries) { try? d.write(to: url, options: .atomic) }
    }
}
