import CryptoKit
import Foundation

/// 從網路同步的社群食譜：OpenUpdater（https://github.com/chenasraf/OpenUpdater，MIT 授權）。
/// 做法參考 OpenUpdater 的 RemoteRecipes：先抓 RecipeManifest.json，hash 跟上次不同才下載，
/// 每個檔案用 manifest 裡的 SHA-256 驗證，只重新下載有變動的。一天最多檢查一次。
/// 沒有網路或還沒同步過時，用 App 裡附的那一份（Resources/OpenUpdaterRecipes）。
///
/// 安全：食譜只會讓 Stackvane 去讀網址、比對文字，不會執行任何指令
/// （installed_version 用 command 的食譜直接不採用）。
enum RecipeSync {
    static let rawBase = "https://raw.githubusercontent.com/chenasraf/OpenUpdater/master/OpenUpdater"
    static let directory = URL(fileURLWithPath: Shell.home + "/Library/Application Support/Stackvane/OpenUpdaterRecipes")
    private static let stateURL = URL(fileURLWithPath: Shell.home + "/Library/Application Support/Stackvane/OpenUpdaterRecipes.state.json")

    struct Manifest: Codable {
        let hash: String
        let recipes: [Entry]
        struct Entry: Codable { let file: String; let minApp: String; let sha: String }
    }
    struct State: Codable { let hash: String; let synced: Date; let count: Int }

    static var state: State? {
        (try? Data(contentsOf: stateURL)).flatMap { try? JSONDecoder().decode(State.self, from: $0) }
    }

    private static let syncLock = NSLock()

    /// 上次檢查超過 maxAge 才連網路。回傳是否有變動
    @discardableResult
    static func syncIfNeeded(maxAge: TimeInterval = 86_400, force: Bool = false) -> Bool {
        syncLock.lock(); defer { syncLock.unlock() }   // 設定的「立即同步」和背景同步不要同時寫檔
        if !force, let s = state, Date().timeIntervalSince(s.synced) < maxAge { return false }
        let r = Shell.run("curl", ["-sSfL", "-m", "30", "-A", "Stackvane", rawBase + "/RecipeManifest.json"], timeout: 40)
        guard r.ok, let m = try? JSONDecoder().decode(Manifest.self, from: Data(r.out.utf8)), !m.recipes.isEmpty else {
            Log.info("recipe sync: manifest unavailable")
            return false
        }
        let fm = FileManager.default
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        if m.hash == state?.hash {
            save(State(hash: m.hash, synced: Date(), count: m.recipes.count))
            return false
        }
        var fetched = 0, failed = 0
        let wanted = Set(m.recipes.map(\.file))
        for e in m.recipes {
            // 檔名只能是單純的檔名，避免 ../ 之類寫到別的地方
            guard e.file.hasSuffix(".yml"), !e.file.contains("/"), !e.file.hasPrefix(".") else { continue }
            let dest = directory.appendingPathComponent(e.file)
            if let d = try? Data(contentsOf: dest), sha256(d) == e.sha { continue }
            // App 裡附的那份就是這個版本：直接複製，不用下載（新使用者可以省下一百多次連線）
            if let b = Bundle.main.url(forResource: "OpenUpdaterRecipes", withExtension: nil)?.appendingPathComponent(e.file),
               let d = try? Data(contentsOf: b), sha256(d) == e.sha, (try? d.write(to: dest, options: .atomic)) != nil { continue }
            let tmp = directory.appendingPathComponent(".download")
            let dl = Shell.run("curl", ["-sSfL", "-m", "20", "-A", "Stackvane", "-o", tmp.path,
                                        rawBase + "/Recipes/" + e.file], timeout: 30)
            guard dl.ok, let d = try? Data(contentsOf: tmp), sha256(d) == e.sha else { failed += 1; continue }
            try? fm.removeItem(at: dest)
            try? fm.moveItem(at: tmp, to: dest)
            fetched += 1
        }
        try? fm.removeItem(at: directory.appendingPathComponent(".download"))
        // 上游已經刪掉的食譜，本機也刪掉
        for f in (try? fm.contentsOfDirectory(atPath: directory.path)) ?? [] where f.hasSuffix(".yml") && !wanted.contains(f) {
            try? fm.removeItem(at: directory.appendingPathComponent(f))
        }
        // 有檔案下載失敗時不記 hash，下次再補
        save(State(hash: failed == 0 ? m.hash : "", synced: Date(), count: m.recipes.count - failed))
        Log.info("recipe sync: \(fetched) downloaded, \(failed) failed, \(m.recipes.count) total")
        lock.lock(); cache = nil; lock.unlock()
        return fetched > 0
    }

    private static func save(_ s: State) {
        if let d = try? JSONEncoder().encode(s) { try? d.write(to: stateURL, options: .atomic) }
    }

    private static func sha256(_ d: Data) -> String {
        SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: 載入

    private static let lock = NSLock()
    private static var cache: [String: CommunityRecipe]?

    static func all() -> [String: CommunityRecipe] {
        lock.lock(); defer { lock.unlock() }
        if let cache { return cache }
        let fm = FileManager.default
        var dirs: [URL] = []
        if state != nil { dirs.append(directory) }
        if let b = Bundle.main.url(forResource: "OpenUpdaterRecipes", withExtension: nil) { dirs.append(b) }
        var m: [String: CommunityRecipe] = [:]
        for dir in dirs {
            for f in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where f.hasSuffix(".yml") {
                guard let text = try? String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8),
                      let map = MiniYAML.parse(text) as? [String: Any], let r = CommunityRecipe(map) else { continue }
                for id in [r.id] + r.aliases where m[id] == nil { m[id] = r }   // 同步下來的優先
            }
        }
        cache = m
        return m
    }

    static func recipe(bundleID: String?) -> CommunityRecipe? { bundleID.flatMap { all()[$0] } }
}

/// OpenUpdater 的一份食譜（只支援 Stackvane 能安全做到的部分）
struct CommunityRecipe: Hashable {
    let id: String
    let aliases: [String]
    let homepage: String?
    let changelog: String?
    let type: String
    let repo: String?
    let prereleases: Bool
    let tagPattern: String?
    let tagIgnore: String?
    let assetPattern: String?
    let url: String?
    let pattern: String?
    let path: String?
    let select: String?
    let stripPrefix: String?
    let versionPattern: String?
    let arch: String
    /// 這台 Mac 的晶片：Intel 要查 Intel 版的檔案
    #if arch(arm64)
    static let machine = "arm64"
    #else
    static let machine = "x86_64"
    #endif
    let installedKey: String?
    let installedPattern: String?

    init?(_ m: [String: Any]) {
        guard let id = m["id"] as? String, let check = m["check"] as? [String: Any],
              let type = check["type"] as? String,
              ["github_releases", "sparkle", "html", "xml", "json", "yaml", "redirect"].contains(type),
              check["resolve"] == nil else { return nil }
        let iv = m["installed_version"] as? [String: Any]
        if iv?["command"] != nil { return nil }          // 不執行 App 裡的程式
        self.id = id
        aliases = m["bundle_ids"] as? [String] ?? []
        homepage = m["homepage"] as? String
        changelog = (m["changelog"] as? [String: Any])?["url"] as? String
        self.type = type
        repo = check["repo"] as? String
        prereleases = (check["prereleases"] as? String) == "true"
        tagPattern = check["tag_pattern"] as? String
        tagIgnore = check["tag_ignore"] as? String
        assetPattern = check["asset_pattern"] as? String
        url = (check["url"] ?? check["feed"]) as? String
        pattern = check["pattern"] as? String
        path = check["path"] as? String
        select = check["select"] as? String
        let v = m["version"] as? [String: Any]
        stripPrefix = v?["strip_prefix"] as? String
        versionPattern = v?["pattern"] as? String
        arch = (m["arch"] as? [String: Any])?[Self.machine] as? String ?? Self.machine
        installedKey = iv?["key"] as? String
        installedPattern = iv?["pattern"] as? String
        if type == "github_releases" && repo == nil { return nil }
        if type != "github_releases" && url == nil { return nil }
    }

    var downloadPage: String? { homepage ?? changelog }

    /// 食譜指定的「已安裝版本」讀法（只支援讀 Info.plist 的某個欄位）
    func installedVersion(plist: [String: Any]?) -> String? {
        guard installedKey != nil || installedPattern != nil else { return nil }
        var raw = (installedKey.flatMap { plist?[$0] } ?? plist?["CFBundleShortVersionString"]).map { "\($0)" }
        if let p = installedPattern, let r = raw { raw = RecipeEngine.group(p, in: r) }
        return raw
    }
}

enum RecipeEngine {
    /// 查最新版本（會連網路）
    static func latest(_ r: CommunityRecipe, installed: String, build: String? = nil) -> String? {
        let raw: String?
        switch r.type {
        case "github_releases": raw = github(r)
        case "sparkle": raw = AppFeeds.sparkle(get(fill(r.url!, r)), installed: installed, build: build)
        case "html", "xml":
            let body = get(fill(r.url!, r))
            guard let p = r.pattern.map({ fill($0, r) }) else { return nil }
            raw = r.select == "latest" ? groups(p, in: body).max { Version.newer($1, than: $0) } : group(p, in: body)
        case "json":
            raw = r.path.flatMap { jsonPath(Inventory.json(get(fill(r.url!, r))), fill($0, r)) }
        case "yaml":
            raw = r.path.flatMap { jsonPath(MiniYAML.parse(get(fill(r.url!, r))), fill($0, r)) }
        case "redirect":
            let final = Shell.run("curl", ["-sSIL", "-m", "20", "-A", "Stackvane", "-o", "/dev/null",
                                           "-w", "%{url_effective}", fill(r.url!, r)], timeout: 30).out
            raw = r.pattern.flatMap { group(fill($0, r), in: final.removingPercentEncoding ?? final) }
        default: raw = nil
        }
        guard var v = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        if let p = r.stripPrefix, v.hasPrefix(p) { v = String(v.dropFirst(p.count)) }
        if let p = r.versionPattern, let g = group(p, in: v) { v = g }
        return v
    }

    private static func fill(_ s: String, _ r: CommunityRecipe) -> String {
        s.replacingOccurrences(of: "{arch}", with: r.arch)
         .replacingOccurrences(of: "{os_major}", with: String(ProcessInfo.processInfo.operatingSystemVersion.majorVersion))
    }

    private static func github(_ r: CommunityRecipe) -> String? {
        let simple = !r.prereleases && r.tagPattern == nil && r.tagIgnore == nil && r.assetPattern == nil
        if simple {
            return (GitHubAPI.json("repos/\(r.repo!)/releases/latest") as? [String: Any])?["tag_name"] as? String
        }
        let list = GitHubAPI.json("repos/\(r.repo!)/releases?per_page=30") as? [[String: Any]] ?? []
        for rel in list {
            guard let tag = rel["tag_name"] as? String, !(rel["draft"] as? Bool ?? false) else { continue }
            if !r.prereleases, rel["prerelease"] as? Bool ?? false { continue }
            if let p = r.tagPattern, group("(" + p + ")", in: tag) == nil { continue }
            if let p = r.tagIgnore, group("(" + p + ")", in: tag) != nil { continue }
            if let p = r.assetPattern {
                let names = (rel["assets"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
                if !names.contains(where: { group("(" + p + ")", in: $0) != nil }) { continue }
            }
            return tag
        }
        return nil
    }

    /// 「a.b.0.c」「releases.[fraction=1,os=mac].version」「download.[link~mac].link」
    static func jsonPath(_ root: Any?, _ path: String) -> String? {
        var obj = root
        for seg in path.split(separator: ".").map(String.init) {
            if seg.hasPrefix("["), seg.hasSuffix("]") {
                let conds = seg.dropFirst().dropLast().split(separator: ",").map(String.init)
                guard let arr = obj as? [Any] else { return nil }
                obj = arr.first { el in
                    guard let d = el as? [String: Any] else { return false }
                    return conds.allSatisfy { c in
                        if let i = c.firstIndex(of: "~") {
                            return "\(d[String(c[..<i])] ?? "")".contains(String(c[c.index(after: i)...]))
                        }
                        guard let i = c.firstIndex(of: "=") else { return false }
                        return d[String(c[..<i])].map { "\($0)" } == String(c[c.index(after: i)...])
                    }
                }
            } else if let d = obj as? [String: Any] { obj = d[seg] }
            else if let a = obj as? [Any], let i = Int(seg), a.indices.contains(i) { obj = a[i] }
            else { return nil }
        }
        if let s = obj as? String { return s }
        if let n = obj as? NSNumber { return n.stringValue }
        return nil
    }

    static func group(_ pattern: String, in text: String) -> String? { groups(pattern, in: text, limit: 1).first }

    static func groups(_ pattern: String, in text: String, limit: Int = .max) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        var out: [String] = []
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let r = m.numberOfRanges > 1 ? m.range(at: 1) : m.range
            if r.location != NSNotFound { out.append(ns.substring(with: r)) }
            if out.count >= limit { break }
        }
        return out
    }

    private static func get(_ url: String) -> String {
        Shell.run("curl", ["-sSL", "-m", "20", "--max-filesize", "5000000", "-A", "Stackvane", url], timeout: 30).out
    }
}

/// 只夠讀 OpenUpdater 食譜和 latest-mac.yml 的 YAML 子集：
/// 縮排的對應表、「- 」清單（純值或對應表）、單雙引號、行尾註解
enum MiniYAML {
    private struct Line { let indent: Int; let text: String }

    static func parse(_ text: String) -> Any? {
        var lines: [Line] = []
        for raw in text.components(separatedBy: .newlines) {
            let t = stripComment(raw)
            guard !t.trimmingCharacters(in: .whitespaces).isEmpty, !t.hasPrefix("---") else { continue }
            let indent = t.prefix { $0 == " " }.count
            lines.append(Line(indent: indent, text: String(t.dropFirst(indent))))
        }
        var i = 0
        return block(lines, &i, indent: lines.first?.indent ?? 0)
    }

    private static func block(_ ls: [Line], _ i: inout Int, indent: Int) -> Any? {
        guard i < ls.count else { return nil }
        if ls[i].text.hasPrefix("- ") || ls[i].text == "-" {
            var arr: [Any] = []
            while i < ls.count, ls[i].indent == indent, ls[i].text.hasPrefix("-") {
                let rest = String(ls[i].text.dropFirst(1)).trimmingCharacters(in: .whitespaces)
                let childIndent = indent + 2
                if rest.isEmpty {
                    i += 1
                    if i < ls.count, ls[i].indent > indent { arr.append(block(ls, &i, indent: ls[i].indent) ?? "") }
                } else if let (k, v) = keyValue(rest) {
                    // 「- key: value」開頭的對應表：把這一行當成縮排 childIndent 的第一行
                    var sub = [Line(indent: childIndent, text: k + ":" + (v.isEmpty ? "" : " " + v))]
                    i += 1
                    while i < ls.count, ls[i].indent > indent { sub.append(ls[i]); i += 1 }
                    var j = 0
                    arr.append(block(sub, &j, indent: childIndent) ?? [:])
                } else {
                    arr.append(scalar(rest)); i += 1
                }
            }
            return arr
        }
        var map: [String: Any] = [:]
        while i < ls.count, ls[i].indent == indent, !ls[i].text.hasPrefix("- ") {
            guard let (k, v) = keyValue(ls[i].text) else { i += 1; continue }
            i += 1
            if v.isEmpty {
                if i < ls.count, ls[i].indent > indent || (ls[i].indent == indent && ls[i].text.hasPrefix("- ")) {
                    map[k] = block(ls, &i, indent: ls[i].indent)
                } else { map[k] = "" }
            } else if v == "|" || v == ">" || v.hasPrefix("|") || v.hasPrefix(">") {
                var parts: [String] = []
                while i < ls.count, ls[i].indent > indent { parts.append(ls[i].text); i += 1 }
                map[k] = parts.joined(separator: v.hasPrefix(">") ? " " : "\n")
            } else {
                map[k] = scalar(v)
            }
        }
        return map
    }

    private static func keyValue(_ s: String) -> (String, String)? {
        var inQ: Character? = nil
        for idx in s.indices {
            let c = s[idx]
            if let q = inQ { if c == q { inQ = nil }; continue }
            if c == "'" || c == "\"" { if idx == s.startIndex { inQ = c }; continue }
            if c == ":" {
                let next = s.index(after: idx)
                if next == s.endIndex || s[next] == " " {
                    let k = scalar(String(s[..<idx]).trimmingCharacters(in: .whitespaces))
                    return ("\(k)", String(s[next...]).trimmingCharacters(in: .whitespaces))
                }
            }
        }
        return nil
    }

    private static func scalar(_ s: String) -> Any {
        if s.count >= 2, s.hasPrefix("'"), s.hasSuffix("'") {
            return String(s.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
        }
        if s.count >= 2, s.hasPrefix("\""), s.hasSuffix("\"") {
            return String(s.dropFirst().dropLast())
                .replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\\\", with: "\\")
        }
        if s.hasPrefix("["), s.hasSuffix("]") {
            return s.dropFirst().dropLast().split(separator: ",").map { "\(scalar($0.trimmingCharacters(in: .whitespaces)))" }
        }
        return s
    }

    /// 去掉註解：整行「#」開頭，或引號外的「 #」之後
    private static func stripComment(_ s: String) -> String {
        if s.trimmingCharacters(in: .whitespaces).hasPrefix("#") { return "" }
        var inQ: Character? = nil
        var prev: Character = " "
        for idx in s.indices {
            let c = s[idx]
            if let q = inQ { if c == q { inQ = nil } }
            else if c == "'" || c == "\"" { if prev == " " || prev == ":" { inQ = c } }
            else if c == "#", prev == " " { return String(s[..<idx]).replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression) }
            prev = c
        }
        return s
    }
}
