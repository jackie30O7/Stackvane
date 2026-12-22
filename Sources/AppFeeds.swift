import AppKit

/// 從網頁下載的 App：找出它自己的更新來源，查最新版本。
/// 依序嘗試：
/// 1. 各家公司伺服器的「食譜」（Resources/vendor-recipes.json，取自 DuoUpdater，MIT 授權）
/// 2. Sparkle 更新網址（App 的 Info.plist 裡的 SUFeedURL，或食譜裡記錄的網址）
/// 3. GitHub Release（食譜裡記錄的專案）
/// 4. Electron 的 app-update.yml（公司自己的伺服器，或 GitHub）
/// 5. Installomator 的資料（Resources/installomator-recipes.json，Apache-2.0）：
///    用「App 檔名 + 開發者 Team ID」對應，兩個都要相符才採用，避免同名的別家 App 被對錯
enum AppFeeds {
    enum Feed: Hashable {
        case vendor(Recipe)
        case sparkle(String)
        case repo(CodeRepo)          // GitHub、Gitee、Codeberg、GitLab… 上的專案
        case electron(String)        // latest-mac.yml 所在的網址
        case json(url: String, key: String)   // JSON 裡某個欄位（用「.」分隔的路徑）
        case cask(String)            // Homebrew Cask 的公開資料（App 不是用 Homebrew 裝的）
        case recipe(CommunityRecipe)          // OpenUpdater 的社群食譜（從網路同步）
    }

    /// Installomator 的一條規則（tools/extract_installomator.py 轉出來、probe 驗證過的）
    private struct Installo: Codable {
        let kind: String             // repo、sparkle、json、redirect
        let name: String             // App 檔名（不含 .app）
        let teamID: String
        let label: String
        var repo: String?
        var url: String?
        var key: String?
    }

    private static let installomator: [String: [Installo]] = {
        guard let u = Bundle.main.url(forResource: "installomator-recipes", withExtension: "json"),
              let d = try? Data(contentsOf: u),
              let list = try? JSONDecoder().decode([Installo].self, from: d) else { return [:] }
        return Dictionary(grouping: list, by: { $0.name.lowercased() })
    }()

    private static func installomatorFeed(appPath: String) -> (Feed, download: String?)? {
        let name = ((appPath as NSString).lastPathComponent as NSString).deletingPathExtension.lowercased()
        guard let cands = installomator[name], let team = Signing.teamID(of: appPath),
              let r = cands.first(where: { $0.teamID == team }) else { return nil }
        switch r.kind {
        case "repo":
            guard let p = r.repo else { return nil }
            let repo = CodeRepo.github(p)
            return (.repo(repo), repo.releasesPage)
        case "sparkle":
            return r.url.map { (.sparkle($0), nil) }
        case "json":
            guard let u = r.url, let k = r.key else { return nil }
            return (.json(url: u, key: k), nil)
        case "redirect":
            guard let u = r.url else { return nil }
            let rec = Recipe(bundleID: "", url: u, mode: "redirectFilename",
                             pattern: #"([0-9]+(?:\.[0-9]+){1,3})[^/]*$"#, followRedirects: true, download: nil)
            return (.vendor(rec), nil)
        default: return nil
        }
    }

    struct Recipe: Codable, Hashable {
        let bundleID: String
        let url: String
        let mode: String             // responseBody 或 redirectFilename
        let pattern: String
        var followRedirects: Bool?
        var download: String?
        var highest: Bool?           // 頁面列出很多版本：選最高的，不是第一個
        var build: Bool?             // 查到的是建置編號：要跟 App 的 CFBundleVersion 比
        var minSystem: String?       // 抓出新版需要的 macOS 版本；這台太舊就不推薦
        var display: String?         // build 為 true 時，抓出給人看的版本號
    }

    private struct File: Codable {
        let probes: [Recipe]
        let sparkleFeeds: [String: String]
        let github: [GitHubRule]
    }
    private struct GitHubRule: Codable { let bundleID: String; let owner: String; let repo: String }

    private static let file: File? = {
        guard let u = Bundle.main.url(forResource: "vendor-recipes", withExtension: "json"),
              let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(File.self, from: d)
    }()
    private static let recipes: [String: Recipe] = {
        var m: [String: Recipe] = [:]
        for r in file?.probes ?? [] where m[r.bundleID] == nil { m[r.bundleID] = r }
        return m
    }()

    /// 找出這個 App 的更新來源；找不到回傳 nil
    /// 依序找第一個可用、而且管道沒被關掉的更新來源
    static func feed(bundleID: String?, appPath: String, plist: [String: Any]?) -> (Feed, download: String?)? {
        firstFeed(bundleID: bundleID, appPath: appPath, plist: plist, off: Channel.disabled)
    }

    private static func firstFeed(bundleID: String?, appPath: String, plist: [String: Any]?, off: Set<Channel>) -> (Feed, download: String?)? {
        func ok(_ f: (Feed, download: String?)) -> Bool { !off.contains(Channel.of(f.0)) }
        if let id = bundleID, let r = recipes[id], ok((.vendor(r), nil)) { return (.vendor(r), r.download) }
        if !off.contains(.openUpdater), let r = RecipeSync.recipe(bundleID: bundleID) { return (.recipe(r), r.downloadPage) }
        if !off.contains(.appFeed), let s = plist?["SUFeedURL"] as? String, s.hasPrefix("https://") { return (.sparkle(s), nil) }
        if !off.contains(.vendor), let id = bundleID, let s = file?.sparkleFeeds[id] { return (.sparkle(s), nil) }
        if !off.contains(.vendor), !off.contains(.github), let id = bundleID, let g = file?.github.first(where: { $0.bundleID == id }) {
            let r = CodeRepo.github(g.owner + "/" + g.repo)
            return (.repo(r), r.releasesPage)
        }
        if !off.contains(.appFeed), let f = appUpdateYml(appPath), ok(f) { return f }
        if !off.contains(.installomator), let f = installomatorFeed(appPath: appPath), ok(f) { return f }
        if !off.contains(.cask), let c = CaskIndex.lookup(appPath: appPath, bundleID: bundleID) {
            return (.cask(c.token), c.homepage ?? "https://formulae.brew.sh/cask/\(c.token)")
        }
        return nil
    }

    /// Electron 的 app-update.yml（electron-builder 的更新設定）
    private static func appUpdateYml(_ appPath: String) -> (Feed, download: String?)? {
        let yml = appPath + "/Contents/Resources/app-update.yml"
        if let text = try? String(contentsOfFile: yml, encoding: .utf8) {
            var kv: [String: String] = [:]
            for line in text.split(separator: "\n") {
                let p = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if p.count == 2 { kv[p[0]] = p[1].trimmingCharacters(in: CharacterSet(charactersIn: "'\"")) }
            }
            if kv["provider"] == "github", let o = kv["owner"], let r = kv["repo"] {
                let repo = CodeRepo.github(o + "/" + r)
                return (.repo(repo), repo.releasesPage)
            }
            // electron-builder 的 GitLab 設定：provider: gitlab，projectId 或 owner/repo，host 可省略
            if kv["provider"] == "gitlab", let o = kv["owner"], let r = kv["repo"] {
                let repo = CodeRepo(kind: .gitlab, host: kv["host"] ?? "gitlab.com", path: o + "/" + r)
                return (.repo(repo), repo.releasesPage)
            }
            if kv["provider"] == "generic", let u = kv["url"], u.hasPrefix("https://") {
                return (.electron(u.hasSuffix("/") ? String(u.dropLast()) : u), nil)
            }
        }
        return nil
    }

    /// 查最新版本（會連網路）；查不到回傳 nil
    static func latest(_ feed: Feed, installed: String, build: String? = nil) -> String? {
        switch feed {
        case .vendor(let r):
            let text: String
            if r.mode == "redirectFilename" {
                let args = (r.followRedirects ?? true)
                    ? ["-sSIL", "-m", "20", "-A", "Stackvane", "-o", "/dev/null", "-w", "%{url_effective}", r.url]
                    : ["-sS", "-m", "20", "-A", "Stackvane", "-o", "/dev/null", "-w", "%{redirect_url}", r.url]
                text = Shell.run("curl", args, timeout: 30).out.removingPercentEncoding ?? ""
            } else {
                text = get(r.url)
            }
            let found = r.highest == true ? allGroups(r.pattern, in: text).max { Version.newer($1, than: $0) } : firstGroup(r.pattern, in: text)
            if let p = r.minSystem, let need = firstGroup(p, in: text), Version.newer(need, than: macOSVersion) { return installed }
            guard let v = found, r.build == true else { return found }
            guard let build, Version.newer(v, than: build) else { return installed }   // 就是已安裝的這一版（或更舊）
            let shown = r.display.flatMap { firstGroup($0, in: text) } ?? v
            return Version.newer(shown, than: installed) ? shown : "\(installed) (\(v))"
        case .sparkle(let url):
            return sparkle(get(url), installed: installed, build: build)
        case .repo(let repo):
            if case .version(let v) = repo.latest() { return v }
            return nil
        case .recipe(let r):
            return RecipeEngine.latest(r, installed: installed, build: build)
        case .cask(let token):
            return CaskIndex.version(token: token)
        case .json(let url, let key):
            var obj: Any? = Inventory.json(get(url))
            for k in key.split(separator: ".").map(String.init) {
                if let d = obj as? [String: Any] { obj = d[k] }
                else if let a = obj as? [Any], let i = Int(k), a.indices.contains(i) { obj = a[i] }
                else { return nil }
            }
            if let s = obj as? String { return s }
            if let n = obj as? NSNumber { return n.stringValue }
            return nil
        case .electron(let base):
            let t = get(base + "/latest-mac.yml")
            return firstGroup(#"(?m)^version:\s*['"]?([^'"\s]+)"#, in: t)
        }
    }

    private static func get(_ url: String) -> String {
        Shell.run("curl", ["-sSL", "-m", "20", "--max-filesize", "5000000", "-A", "Stackvane", url], timeout: 30).out
    }

    /// 查最新版，並判斷是不是比已安裝的新。查不到時回傳 nil
    static func update(_ feed: Feed, installed: String, build: String?) -> (version: String, newer: Bool)? {
        guard let v = latest(feed, installed: installed, build: build) else { return nil }
        if case .vendor(let r) = feed, r.build == true { return (v, v != installed) }   // 已經用建置編號比過了
        return (v, Version.newer(v, than: installed))
    }

    private static func allGroups(_ pattern: String, in text: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        return re.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { m in
            m.numberOfRanges > 1 ? Range(m.range(at: 1), in: text).map { String(text[$0]) } : nil
        }
    }

    private static func firstGroup(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        let v = String(text[r]).trimmingCharacters(in: .whitespaces)
        return v.isEmpty ? nil : v
    }

    /// 去掉 <!-- … -->。不用正規表示式：很多沒結尾的「<!--」會讓它越跑越慢
    static func withoutComments(_ xml: String) -> String {
        let parts = xml.components(separatedBy: "<!--")
        var out = parts[0]
        for (i, p) in parts.enumerated().dropFirst() {
            if let end = p.range(of: "-->") { out += p[end.upperBound...] }
            else if i == parts.count - 1 { out += "<!--" + p }   // 沒結尾：照原樣留著
        }
        return out
    }

    /// Sparkle appcast：取最高的版本。正式版的使用者不會被推測試版（alpha、beta…）
    /// build 是已安裝的 CFBundleVersion：有些來源只寫建置編號（例如 10639），要跟它比，不能跟「4.1.1」比
    static func sparkle(_ xml: String, installed: String, build: String? = nil) -> String? {
        let mine = installed.lowercased()
        let myTag = prereleaseTag(mine)
        var best: String?
        let live = withoutComments(xml)
        for chunk in live.components(separatedBy: "<item").dropFirst() {
            let item = chunk.components(separatedBy: "</item>").first ?? chunk
            // 這台 Mac 的 macOS 太舊、裝不了的版本不推薦；給 Windows 等其他系統的也不算
            if let min = firstGroup(#"sparkle:minimumSystemVersion(?:="|>)\s*([0-9.]+)"#, in: item), Version.newer(min, than: macOSVersion) { continue }
            if let os = firstGroup(#"sparkle:os="([^"]+)""#, in: item), !os.lowercased().hasPrefix("mac") { continue }
            let short = firstGroup(#"sparkle:shortVersionString(?:="|>)\s*([^"<\s]+)"#, in: item)
            guard var v = short ?? firstGroup(#"sparkle:version(?:="|>)\s*([^"<\s]+)"#, in: item) else { continue }
            if let ch = firstGroup(#"<sparkle:channel>\s*([^<\s]+)"#, in: item), !mine.contains(ch.lowercased()) { continue }
            if let tag = prereleaseTag(v), tag != myTag { continue }
            if short == nil, let build, !Version.newer(v, than: build) { v = installed }   // 就是已安裝的這一版（或更舊）
            if best == nil || Version.newer(v, than: best!) { best = v }
        }
        return best
    }

    static let macOSVersion: String = {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }()

    /// 測試版的標記。前後不能是其他英文字母，「arch」裡的 rc 才不會被當成測試版
    static func prereleaseTag(_ v: String) -> String? {
        let l = v.lowercased()
        if let t = ["alpha", "beta", "rc", "preview", "dev", "nightly"].first(where: {
            l.range(of: "(?<![a-z])" + $0 + "(?![a-z])", options: .regularExpression) != nil
        }) { return t }
        // 「2.0b3」「2.0a1」的縮寫。整串都要符合，commit 編號裡的「3b4」才不會被當成測試版
        guard let r = l.range(of: #"^v?[0-9]+(\.[0-9]+)*[ab][0-9]{1,3}$"#, options: .regularExpression) else { return nil }
        return l[r].contains("a") ? "alpha" : "beta"
    }
}

/// 版本比較：先比數字，數字一樣時正式版比測試版新（3.0.0 比 3.0.0-beta.3 新）
enum Version {
    /// 照 SemVer 的規則比（npm、Cargo、Go 都用這種版本號）：「-」後面一律是測試版，比同號的正式版舊
    static func semverNewer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> (core: [Int], pre: [Substring]) {
            let t = (s.hasPrefix("v") ? s.dropFirst() : Substring(s)).prefix { $0 != "+" }
            let i = t.firstIndex(of: "-") ?? t.endIndex
            return (t[..<i].split(separator: ".").compactMap { Int($0) }, t[i...].dropFirst().split(separator: "."))
        }
        let x = parts(a), y = parts(b)
        guard !x.core.isEmpty, !y.core.isEmpty else { return false }
        for i in 0..<max(x.core.count, y.core.count) {
            let p = i < x.core.count ? x.core[i] : 0, q = i < y.core.count ? y.core[i] : 0
            if p != q { return p > q }
        }
        if x.pre.isEmpty || y.pre.isEmpty { return x.pre.isEmpty && !y.pre.isEmpty }
        for (p, q) in zip(x.pre, y.pre) where p != q {
            switch (Int(p), Int(q)) {
            case (.some(let m), .some(let n)): return m > n
            case (nil, .some): return true          // 文字比數字新
            case (.some, nil): return false
            default: return p > q
            }
        }
        return x.pre.count > y.pre.count
    }

    static func newer(_ a: String, than b: String) -> Bool {
        func split(_ s: String) -> (nums: [Int], pre: [Int]?) {
            let l = clean(s)
            if let tag = AppFeeds.prereleaseTag(l), let r = l.range(of: tag) {
                let rank = ["dev": 0, "nightly": 0, "alpha": 1, "preview": 2, "beta": 2, "rc": 3][tag] ?? 0
                return (nums(String(l[..<r.lowerBound])), [rank] + nums(String(l[r.upperBound...])))
            }
            return (nums(l), nil)
        }
        /// 去掉不影響新舊的部分：「+45」「 (1234)」這種建置編號、「-macos-14」「-arm64」這種平台名稱；
        /// 「1.0b2」「1.0a1」寫成 beta、alpha（「3.5a」後面沒有數字，是修訂版，不算測試版）
        func clean(_ s: String) -> String {
            var l = s.lowercased()
            for (p, r) in [(#"(?<=[0-9a-z])\+.*$"#, ""), (#"(?<=[0-9a-z])\s*\(.*$"#, ""), (#"(?<=[0-9])-b-[0-9]+$"#, ""),
                           (#"[-_](arm64|aarch64|x86_64|x64|macos|mac|osx|darwin|universal)(?![a-z]).*$"#, ""),
                           (#"(?<=[0-9])b(?=[0-9])"#, "-beta."), (#"(?<=[0-9])a(?=[0-9])"#, "-alpha.")] {
                l = l.replacingOccurrences(of: p, with: r, options: .regularExpression)
            }
            return l
        }
        func nums(_ s: String) -> [Int] { s.split(whereSeparator: { !$0.isASCII || !$0.isNumber }).map { Int($0.prefix(15)) ?? 0 } }
        func cmp(_ x: [Int], _ y: [Int]) -> Int {
            for i in 0..<max(x.count, y.count) {
                let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
                if p != q { return p > q ? 1 : -1 }
            }
            return 0
        }
        let x = split(a), y = split(b)
        guard !x.nums.isEmpty, !y.nums.isEmpty else { return false }
        let c = cmp(x.nums, y.nums)
        // 「4.7.8.261202124」和「4.7.8」、「6.1.0-20117」和「6.1.0」：後面多出來的大數字是建置編號，不算新版
        func onlyBuild(_ long: [Int], _ short: [Int]) -> Bool {
            short.count >= 2 && long.count > short.count && Array(long.prefix(short.count)) == short && long[short.count] >= 10_000
        }
        if c != 0, !onlyBuild(x.nums, y.nums), !onlyBuild(y.nums, x.nums) { return c > 0 }
        switch (x.pre, y.pre) {
        case (nil, .some): return true
        case (.some(let p), .some(let q)): return cmp(p, q) > 0
        default: return false
        }
    }
}

/// Setapp（MacPaw 的訂閱制 App 商店）
enum Setapp {
    /// Setapp 的 App 放在 /Applications/Setapp 或 ~/Applications/Setapp，
    /// bundle ID 通常以 -setapp 結尾；Setapp 本身是 com.setapp.DesktopClient
    static func owns(path: String, bundleID: String) -> Bool {
        path.contains("/Applications/Setapp/") || bundleID.hasSuffix("-setapp")
            || bundleID.hasPrefix("com.setapp.")
    }

    static func open() {
        for p in ["/Applications/Setapp.app", Shell.home + "/Applications/Setapp.app"]
        where FileManager.default.fileExists(atPath: p) {
            NSWorkspace.shared.open(URL(fileURLWithPath: p)); return
        }
        NSWorkspace.shared.open(URL(string: "https://setapp.com")!)
    }
}
