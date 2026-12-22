import Foundation

/// 用 Homebrew Cask 的公開資料（https://formulae.brew.sh/api/cask.json，BSD-2-Clause）
/// 檢查「不是用 Homebrew 安裝」的 App 有沒有新版。
/// 原始資料約 20 MB（壓縮後下載約 2 MB），一天最多下載一次，壓成「App 檔名 → cask」的小索引存在本機。
enum CaskIndex {
    struct Entry: Codable, Equatable {
        let token: String
        let version: String          // 已去掉「,組建編號」
        let homepage: String?
        let bundleIDs: [String]      // cask 在 uninstall quit 裡寫的 bundle ID；空的代表沒寫
    }

    static let indexURL = URL(fileURLWithPath: Shell.home + "/Library/Application Support/Stackvane/cask-index.json")
    static let source = "https://formulae.brew.sh/api/cask.json"

    private static let lock = NSLock()
    private static var cache: [String: [Entry]]?

    /// 索引超過一天就重新下載（失敗時沿用舊的）。會連網路，要在背景執行緒呼叫。
    /// 回傳內容是否真的換新了：回傳 true 會讓 Store 重新檢查一次，所以沒變或存不進去都要回傳 false
    @discardableResult
    static func refreshIfNeeded(maxAge: TimeInterval = 86_400) -> Bool {
        // 不能用 indexURL.resourceValues：URL 會記住第一次讀到的時間，之後永遠當成過期
        let age = ((try? FileManager.default.attributesOfItem(atPath: indexURL.path))?[.modificationDate] as? Date)
            .map { Date().timeIntervalSince($0) } ?? .infinity
        guard age > maxAge else { return false }
        let tmp = indexURL.deletingLastPathComponent().appendingPathComponent("cask.json.download")
        try? FileManager.default.createDirectory(at: tmp.deletingLastPathComponent(), withIntermediateDirectories: true)
        let r = Shell.run("curl", ["-sSfL", "--compressed", "-m", "120", "-A", "Stackvane", "-o", tmp.path, source], timeout: 150)
        defer { try? FileManager.default.removeItem(at: tmp) }
        guard r.ok, let d = try? Data(contentsOf: tmp),
              let list = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]], list.count > 1000 else { return false }
        let index = build(list)
        try? FileManager.default.createDirectory(at: indexURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let old = (try? Data(contentsOf: indexURL)).flatMap { try? JSONDecoder().decode([String: [Entry]].self, from: $0) }
        guard let out = try? JSONEncoder().encode(index), (try? out.write(to: indexURL, options: .atomic)) != nil else {
            Log.info("cask data could not be saved")
            return false
        }
        lock.lock(); cache = index; lock.unlock()
        return old != index
    }

    static func build(_ list: [[String: Any]]) -> [String: [Entry]] {
        var index: [String: [Entry]] = [:]
        for c in list {
            guard let token = c["token"] as? String, var version = c["version"] as? String,
                  !(c["deprecated"] as? Bool ?? false), !(c["disabled"] as? Bool ?? false) else { continue }
            if let comma = version.firstIndex(of: ",") { version = String(version[..<comma]) }
            guard version.first?.isNumber == true else { continue }          // 「latest」之類的不能比版本
            let arts = c["artifacts"] as? [[String: Any]] ?? []
            var apps: [String] = []
            var ids: [String] = []
            for a in arts {
                apps += installedNames(a["app"] as? [Any] ?? [])
                for u in a["uninstall"] as? [Any] ?? [] {
                    guard let d = u as? [String: Any] else { continue }
                    if let q = d["quit"] as? String { ids.append(q) }
                    if let q = d["quit"] as? [String] { ids += q }
                }
            }
            let e = Entry(token: token, version: version, homepage: c["homepage"] as? String, bundleIDs: ids)
            for app in Set(apps) {
                let name = ((app as NSString).lastPathComponent as NSString).deletingPathExtension.lowercased()
                guard !name.isEmpty else { continue }
                index[name, default: []].append(e)
            }
        }
        return index
    }

    /// cask 的 app 欄位：「["A.app", {"target": "B.app"}]」表示安裝時改名成 B.app，這時 A.app 不算
    static func installedNames(_ list: [Any]) -> [String] {
        let renamed = list.compactMap { ($0 as? [String: Any])?["target"] as? String }
        return renamed.isEmpty ? list.compactMap { $0 as? String } : renamed
    }

    /// 測試版的 cask（「chime@alpha」）。「1password@7」這種舊版本不算
    static func isPrerelease(_ token: String) -> Bool {
        guard let at = token.firstIndex(of: "@") else { return false }
        return ["alpha", "beta", "nightly", "dev", "canary", "preview", "insiders", "edge", "rc", "snapshot", "tip"]
            .contains(String(token[token.index(after: at)...].prefix { $0.isLetter }))
    }

    private static func load() -> [String: [Entry]] {
        lock.lock(); defer { lock.unlock() }
        if let cache { return cache }
        let i = (try? Data(contentsOf: indexURL)).flatMap { try? JSONDecoder().decode([String: [Entry]].self, from: $0) } ?? [:]
        cache = i
        return i
    }

    /// 找這個 App 對應的 cask：檔名要相同；cask 有寫 bundle ID 的話也要相同。
    /// 同名的有好幾個（例如 firefox、firefox@beta）時，優先選正式版，再選 bundle ID 對得上、名稱沒有「@」的
    static func lookup(appPath: String, bundleID: String?) -> Entry? {
        let name = ((appPath as NSString).lastPathComponent as NSString).deletingPathExtension.lowercased()
        guard let cands = load()[name] else { return nil }
        func idMatches(_ e: Entry) -> Bool { bundleID.map { e.bundleIDs.contains($0) } ?? false }
        let ok = cands.filter { e in e.bundleIDs.isEmpty || idMatches(e) }
        func score(_ e: Entry) -> Int { (isPrerelease(e.token) ? 4 : 0) + (idMatches(e) ? 0 : 2) + (e.token.contains("@") ? 1 : 0) }
        return ok.min { score($0) < score($1) }
    }

    static func version(token: String) -> String? {
        for list in load().values { if let e = list.first(where: { $0.token == token }) { return e.version } }
        return nil
    }
}
