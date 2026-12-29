import Foundation

/// 可以用 Homebrew 安裝的一個軟體：官方庫裡的，或作者自己的 tap 裡的
struct BrewPackage: Codable, Identifiable, Hashable {
    var name: String                // formula 名稱或 cask token
    var isApp: Bool                 // true：cask（圖形介面 App）；false：formula（命令列工具）
    var title: String
    var desc: String
    var version: String
    var homepage: String?
    var url: String?                // 下載網址
    var repos: [String] = []        // 相關的 GitHub 專案（小寫的「擁有者/專案」）
    var mayAskPassword = false
    var tap: String?                // 第三方 tap（「擁有者/名稱」）；nil 是官方庫
    var sourcePage: String?         // 第三方 tap：這份定義檔在 GitHub 上的頁面
    var installs: Int? = nil        // 最近 30 天的安裝次數（Homebrew 公開的統計），用來把熱門的排前面

    var source: Source { isApp ? .brewCask : .brewFormula }
    var id: String { (tap ?? "") + "|" + itemID }
    /// 裝好後在清單裡的 id
    var itemID: String { source.rawValue + ":" + name }
    /// 第三方的一定要用完整名稱：Homebrew 只會信任這一項，不會信任整個 tap
    var fullName: String { tap.map { $0 + "/" + name } ?? name }

    var installItem: Item {
        var it = Item(name: title, source: source, key: name, version: "")
        it.latest = version.isEmpty ? nil : version
        it.detail = desc
        it.homepage = homepage
        it.mayAskPassword = mayAskPassword
        it.action = .install
        it.update = Command(program: "brew", args: ["install", isApp ? "--cask" : "--formula", fullName])
        return it
    }

    /// 名稱會交給 brew 當參數：只接受 Homebrew 名稱用得到的字元，也不能用「-」開頭
    static func validName(_ s: String) -> Bool {
        s.range(of: #"^[A-Za-z0-9][A-Za-z0-9._+@-]*$"#, options: .regularExpression) != nil
    }
}

/// Homebrew 官方庫的目錄（formulae.brew.sh 的公開資料）。
/// 原始檔很大，所以只有打開安裝視窗時才下載（一天最多一次），整理成小索引，關窗後從記憶體放掉。
enum BrewCatalog {
    static var indexURL: URL { Updater.folder.appendingPathComponent("brew-catalog-2.json") }
    private static let loading = NSLock()
    private static let base = "https://formulae.brew.sh/api/"

    /// 讀目錄，太舊就重新下載；下載失敗時沿用舊的。會連網路，要在背景執行緒呼叫
    static func load(maxAge: TimeInterval = 86_400) -> [BrewPackage]? {
        loading.lock(); defer { loading.unlock() }     // 關窗又馬上打開：等前一次下載完，不要同時寫同一個檔案
        let saved = (try? FileManager.default.attributesOfItem(atPath: indexURL.path))?[.modificationDate] as? Date
        let old = { (try? Data(contentsOf: indexURL)).flatMap { try? JSONDecoder().decode([BrewPackage].self, from: $0) } }
        if let saved, !Age.due(saved, maxAge), let list = old() { return list }
        guard let f = download("formula.json"), let c = download("cask.json"), f.count > 1000, c.count > 1000 else { return old() }
        // 安裝次數只影響排序，拿不到也沒關係
        let tools = installs("analytics/install-on-request/homebrew-core/30d.json"), apps = installs("analytics/cask-install/homebrew-cask/30d.json")
        let list = (f.compactMap(formula) + c.compactMap(cask)).map { var p = $0; p.installs = (p.isApp ? apps : tools)[p.name]; return p }
        try? FileManager.default.removeItem(at: Updater.folder.appendingPathComponent("brew-catalog.json"))     // 2.36 以前的格式
        if let d = try? JSONEncoder().encode(list) { try? d.write(to: indexURL, options: .atomic) }
        return list
    }

    private static func installs(_ file: String) -> [String: Int] { counts(fetch(file)) }

    /// {"formulae": {"node": [{"formula": "node", "count": "604,279"}, …]}}：第一筆是一般安裝
    static func counts(_ json: Any?) -> [String: Int] {
        ((json as? [String: Any])?["formulae"] as? [String: [[String: Any]]] ?? [:]).compactMapValues { l in
            (l.first?["count"] as? String).flatMap { Int($0.replacingOccurrences(of: ",", with: "")) }
        }
    }

    private static func download(_ file: String) -> [[String: Any]]? { fetch(file) as? [[String: Any]] }

    private static func fetch(_ file: String) -> Any? {
        let tmp = Updater.folder.appendingPathComponent(file.replacingOccurrences(of: "/", with: "-") + ".download")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let r = Shell.run("curl", ["-sSfL", "--compressed", "-m", "120", "-A", "Stackvane", "-o", tmp.path, base + file], timeout: 150)
        guard r.ok, let d = try? Data(contentsOf: tmp) else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }

    /// 已停用或準備移除的不列
    private static func gone(_ m: [String: Any]) -> Bool { m["deprecated"] as? Bool == true || m["disabled"] as? Bool == true }

    static func repos(_ urls: [String?]) -> [String] {
        var out: [String] = []
        for u in urls { if let u, let r = CodeRepo.containing(u), r.kind == .github, !out.contains(r.path.lowercased()) { out.append(r.path.lowercased()) } }
        return out
    }

    static func formula(_ m: [String: Any]) -> BrewPackage? {
        guard !gone(m), let n = m["name"] as? String, BrewPackage.validName(n) else { return nil }
        let urls = m["urls"] as? [String: Any]
        let url = (urls?["stable"] as? [String: Any])?["url"] as? String, head = (urls?["head"] as? [String: Any])?["url"] as? String
        let home = m["homepage"] as? String
        return BrewPackage(name: n, isApp: false, title: n, desc: m["desc"] as? String ?? "",
                           version: (m["versions"] as? [String: Any])?["stable"] as? String ?? "",
                           homepage: home, url: url, repos: repos([home, url, head]))
    }

    static func cask(_ m: [String: Any]) -> BrewPackage? {
        guard !gone(m), let t = m["token"] as? String, BrewPackage.validName(t) else { return nil }
        let home = m["homepage"] as? String, url = m["url"] as? String
        let v = m["version"] as? String ?? ""
        return BrewPackage(name: t, isApp: true, title: (m["name"] as? [String])?.first ?? t, desc: m["desc"] as? String ?? "",
                           version: v.split(separator: ",").first.map(String.init) ?? v, homepage: home, url: url, repos: repos([home, url]),
                           mayAskPassword: (m["artifacts"] as? [[String: Any]] ?? []).contains { $0["pkg"] != nil })
    }

    /// 使用者輸入的內容
    enum Query: Equatable {
        case text(String)
        case repo(String)                        // GitHub 上的「擁有者/專案」
        case tapItem(tap: String, name: String)  // 「擁有者/tap/名稱」

        init(_ raw: String) {
            let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let url = s.lowercased().hasPrefix("github.com/") ? "https://" + s : s
            if let r = CodeRepo.containing(url), r.kind == .github { self = .repo(r.path); return }
            let p = s.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            if p.count == 2, p.allSatisfy(BrewPackage.validName) { self = .repo(s); return }
            if p.count == 3, p.allSatisfy(BrewPackage.validName) {
                let owner = p[0].lowercased(), short = p[1].lowercased().hasPrefix("homebrew-") ? String(p[1].dropFirst(9)) : p[1]   // Homebrew 也接受專案的全名
                // 「homebrew/core/名稱」就是官方庫，不是別人的 tap
                if owner == "homebrew", ["core", "cask"].contains(short.lowercased()) { self = .text(p[2]); return }
                self = .tapItem(tap: p[0] + "/" + short, name: p[2]); return
            }
            self = .text(s)
        }
    }

    enum Kind: String, CaseIterable { case all, apps, tools }

    static func search(_ list: [BrewPackage], _ query: Query, kind: Kind = .all, limit: Int = 60) -> [BrewPackage] {
        switch query {
        case .repo(let r):
            let k = r.lowercased(), name = k.split(separator: "/").last.map(String.init) ?? k
            // 名稱跟專案一樣的排前面；測試版（名稱有 @）排後面
            func rank(_ p: BrewPackage) -> Int { (p.name == name ? 0 : 1) + (p.name.contains("@") ? 2 : 0) }
            return Array(list.filter { $0.repos.contains(k) && (kind == .all || $0.isApp == (kind == .apps)) }.sorted { (rank($0), $0.name) < (rank($1), $1.name) }.prefix(limit))
        case .tapItem: return []
        case .text(let t):
            let q = SearchWords.plain(t), groups = SearchWords.groups(t)
            guard t.trimmingCharacters(in: .whitespaces).count > 1, !groups.isEmpty else { return [] }
            var hits: [(Double, BrewPackage)] = []
            for p in list where kind == .all || p.isApp == (kind == .apps) {
                let name = SearchWords.plain(p.name), title = p.isApp ? SearchWords.plain(p.title) : name, desc = SearchWords.plain(p.desc)
                if name == q || title == q { hits.append((-100, p)); continue }      // 完全一樣的一定在最前面
                /// 1 名稱裡某個字的開頭、2 名稱裡、3 說明裡某個字的開頭、4 說明裡、nil 沒有
                func rank(_ w: String) -> Int? {
                    let start = " " + w
                    if name.hasPrefix(w) || title.hasPrefix(w) || name.contains(start) || title.contains(start) { return 1 }
                    let long = w.count > 3 || !w.allSatisfy(\.isASCII)      // 很短的字（ai、zip）只比開頭，不然什麼都符合
                    if long, name.contains(w) || title.contains(w) { return 2 }
                    if desc.hasPrefix(w) || desc.contains(start) { return 3 }
                    return long && desc.contains(w) ? 4 : nil
                }
                // 每一組字都要有；名次看最差的那一組
                var worst = 0
                for g in groups {
                    guard let r = g.compactMap(rank).min() else { worst = -1; break }
                    worst = max(worst, r)
                }
                // 熱門的往前：安裝次數每多十倍，大約抵兩個名次
                if worst > 0 { hits.append((Double(worst + (p.name.contains("@") ? 2 : 0)) / 2 + (p.isApp ? 0 : 0.7) - log10(Double(p.installs ?? 0) + 1), p)) }      // 命令列工具的次數含自動化環境，會偏高
            }
            return hits.sorted { a, b in
                if a.0 != b.0 { return a.0 < b.0 }
                return (a.1.name.count, a.1.name) < (b.1.name.count, b.1.name)
            }.prefix(limit).map(\.1)
        }
    }
}

/// 找作者自己的 tap（GitHub 上名稱是「homebrew-…」的專案）。
/// 只把定義檔當文字讀來顯示，不會執行；使用者確認後才交給 Homebrew 安裝
enum TapFinder {
    enum Found: Equatable { case items([BrewPackage]), failed }

    static func find(_ q: BrewCatalog.Query) -> Found {
        switch q {
        case .text: return .items([])
        case .tapItem(let tap, let name):
            guard let all = contents(of: tap) else { return .failed }
            return .items(details(all.filter { $0.name == name.lowercased() }))
        case .repo(let r):
            let p = r.split(separator: "/").map(String.init)
            guard p.count == 2, p.allSatisfy(BrewPackage.validName), p[0].lowercased() != "homebrew" else { return .items([]) }
            let o: [String: Any]
            switch GitHubAPI.get("search/repositories?q=user:\(p[0])+homebrew+in:name&per_page=30") {
            case .notFound: return .items([])     // 沒有這個帳號
            case .failed: return .failed
            case .ok(let s): guard let j = Inventory.json(s) as? [String: Any] else { return .failed }; o = j
            }
            var found: [BrewPackage] = []
            for tap in taps(o, owner: p[0]).prefix(5) {
                guard let all = contents(of: tap) else { return .failed }
                found += all
            }
            // 作者的 tap 可能有很多軟體：先看名稱對得上的；沒有的話，看內容有沒有提到這個專案
            let named = found.filter { $0.name == p[1].lowercased() }
            if !named.isEmpty { return .items(details(named)) }
            if p[1].lowercased().hasPrefix("homebrew-") { return .items(details(found)) }   // 貼的就是 tap 本身
            return .items(details(found).filter { $0.repos.contains(r.lowercased()) })
        }
    }

    /// 一個 tap 裡的所有軟體
    static func all(in tap: String) -> Found { contents(of: tap).map { .items(details($0)) } ?? .failed }

    /// 搜尋結果裡屬於這位作者的 tap（「擁有者/去掉 homebrew- 的名稱」）
    static func taps(_ o: [String: Any], owner: String) -> [String] {
        (o["items"] as? [[String: Any]] ?? []).compactMap { r in
            guard let full = r["full_name"] as? String, r["archived"] as? Bool != true, r["fork"] as? Bool != true else { return nil }
            let p = full.lowercased().split(separator: "/").map(String.init)
            guard p.count == 2, p[0] == owner.lowercased(), p[1].hasPrefix("homebrew-"), p[1].count > 9, p.allSatisfy(BrewPackage.validName) else { return nil }
            return p[0] + "/" + p[1].dropFirst(9)
        }
    }

    private static func contents(of tap: String) -> [BrewPackage]? {
        let t = tap.lowercased().split(separator: "/").map(String.init)
        guard t.count == 2 else { return [] }
        switch GitHubAPI.get("repos/\(t[0])/homebrew-\(t[1])/git/trees/HEAD?recursive=1") {
        case .notFound: return []
        case .failed: return nil
        case .ok(let s):
            let tree = (Inventory.json(s) as? [String: Any])?["tree"] as? [[String: Any]] ?? []
            return packages(paths: tree.compactMap { $0["path"] as? String }, tap: t[0] + "/" + t[1])
        }
    }

    /// Homebrew 的規則：formula 放在 Formula/、HomebrewFormula/ 或最外層（用第一個存在的），cask 放在 Casks/
    static func packages(paths: [String], tap: String) -> [BrewPackage] {
        let folder = ["Formula/", "HomebrewFormula/"].first { f in paths.contains { $0.hasPrefix(f) } }
        let p = tap.split(separator: "/")
        return paths.compactMap { path in
            guard path.hasSuffix(".rb") else { return nil }
            let isApp = path.hasPrefix("Casks/")
            guard isApp || (folder.map { path.hasPrefix($0) } ?? !path.contains("/")) else { return nil }
            let name = String((path as NSString).lastPathComponent.dropLast(3))
            guard BrewPackage.validName(name), name == name.lowercased() else { return nil }
            return BrewPackage(name: name, isApp: isApp, title: name, desc: "", version: "", tap: tap,
                               sourcePage: "https://github.com/\(p[0])/homebrew-\(p[1])/blob/HEAD/\(path)")
        }
    }

    /// 讀定義檔的說明、版本和下載網址（最多 30 個）
    private static func details(_ list: [BrewPackage]) -> [BrewPackage] {
        var out = Array(list.prefix(30))
        let lock = NSLock()
        Shell.parallel(out.count) { i in
            lock.lock(); let p = out[i]; lock.unlock()
            guard let raw = p.sourcePage?.replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
                .replacingOccurrences(of: "/blob/HEAD/", with: "/HEAD/") else { return }
            let r = Shell.run("curl", ["-sSfL", "-m", "20", "--max-filesize", "500000", "-A", "Stackvane", raw], timeout: 30)
            guard r.ok else { return }
            let q = describe(p, ruby: r.out)
            lock.lock(); out[i] = q; lock.unlock()
        }
        return out
    }

    /// 從定義檔的文字取出欄位；認不得的就留空，不猜
    static func describe(_ p: BrewPackage, ruby: String) -> BrewPackage {
        func field(_ k: String) -> String? {
            guard let re = try? NSRegularExpression(pattern: "(?m)^\\s*\(k)\\s+[\"']([^\"'\\n]+)[\"']"),
                  let m = re.firstMatch(in: ruby, range: NSRange(ruby.startIndex..., in: ruby)), let r = Range(m.range(at: 1), in: ruby) else { return nil }
            return String(ruby[r])
        }
        var q = p
        q.desc = field("desc") ?? ""
        let version = field("version")
        q.version = version.map { $0.contains("#{") ? "" : $0.split(separator: ",").first.map(String.init) ?? $0 } ?? ""
        q.homepage = field("homepage").flatMap { Shell.isWebURL($0) ? $0 : nil }
        q.url = field("url").map { $0.replacingOccurrences(of: "#{version}", with: version ?? "") }.flatMap { Shell.isWebURL($0) ? $0 : nil }
        if p.isApp, let n = field("name") { q.title = n }
        q.repos = BrewCatalog.repos([q.homepage, q.url])
        q.mayAskPassword = p.isApp && field("pkg") != nil
        return q
    }
}

/// 移除 Homebrew 的項目
enum BrewRemoval {
    static func item(_ it: Item) -> Item? {
        if let args = toolArgs(it) {
            var x = it
            x.latest = nil
            x.action = .remove
            x.update = Command(program: args[0], args: Array(args.dropFirst()))
            return x
        }
        guard it.source == .brewCask || it.source == .brewFormula, it.update?.program == "brew", let full = it.update?.args.last else { return nil }
        var x = it
        x.latest = nil
        x.action = .remove
        // 不用 --zap：App 的設定和資料留著
        x.update = Command(program: "brew", args: ["uninstall", it.source == .brewCask ? "--cask" : "--formula", full])
        return x
    }

    /// 其他工具的解除安裝指令；沒有列的（例如 pip、Rust 工具鏈）可能影響別的東西，不提供
    private static func toolArgs(_ it: Item) -> [String]? {
        guard let c = it.update, let last = c.args.last else { return nil }
        switch c.program {
        case "npm" where !["npm", "corepack"].contains(it.key): return ["npm", "uninstall", "-g", last.hasSuffix("@latest") ? String(last.dropLast(7)) : last]
        case "uv": return ["uv", "tool", "uninstall", last]
        case "pipx": return ["pipx", "uninstall", last]
        case "cargo": return ["cargo", "uninstall", last]
        case "code" where c.args.count > 1: return ["code", "--uninstall-extension", c.args[1]]
        default: return nil
        }
    }

    /// 還有哪些已安裝的項目需要它（會執行 brew，要在背景執行緒呼叫）。查不成功時回傳 nil
    static func users(of it: Item) -> [String]? {
        guard it.source == .brewFormula, let full = it.update?.args.last else { return [] }
        let r = Shell.run("brew", ["uses", "--installed", full], timeout: 120)
        guard r.ok else { return nil }
        return r.out.split(whereSeparator: \.isWhitespace).map(String.init).sorted()
    }
}
