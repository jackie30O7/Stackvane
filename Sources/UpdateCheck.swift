import Foundation

/// 第二階段：連網路檢查每個來源有沒有新版本。
/// 回傳「項目 id → 最新版本」，以及每個來源的檢查結果說明。
enum UpdateCheck {
    struct Outcome {
        var latest: [String: String] = [:]
        var notes: [Source: String] = [:]    // 檢查失敗時的說明
        /// 這次沒查成功的來源（沒網路、伺服器沒回應…）：沿用上次查到的更新，不要當成「已是最新」
        var failed: Set<Source> {
            var f = Set(notes.keys)
            if f.contains(.brewFormula) { f.insert(.brewCask) }   // 兩種 Homebrew 是一起查的
            if Shell.which("mas") == nil { f.remove(.appStore) }  // 沒裝 mas 不是「這次失敗」
            return f
        }
        var macOSUpdates: [String] = []      // softwareupdate 找到的系統更新名稱
    }

    static func run(items: [Item], includeMacOS: Bool = true) -> Outcome {
        let checks: [(Source, () -> ([String: String], String?))] = [
            (.brewFormula, brew),
            (.appStore, mas),
            (.npm, npm),
            (.uv, uv),
            (.cargo, { cargo(items) }),
            (.go, { goModules(items) }),
            (.rustup, rustup),
            (.vscode, { vscode(items) }),
            (.selfMade, { codeHosts(items) }),
            (.manual, { appFeeds(items) }),
        ] + MoreManagers.checks.map { c in (c.0, { c.1(items) }) }
        var out = Outcome()
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: checks.count + (includeMacOS ? 1 : 0)) { i in
            let t0 = Date()
            defer { timing(i == checks.count ? "macOS" : checks[i].0.rawValue, Date().timeIntervalSince(t0)) }
            if i == checks.count {
                let names = softwareUpdate() ?? []
                lock.lock(); out.macOSUpdates = names; lock.unlock()
                return
            }
            let (src, fn) = checks[i]
            let (found, note) = fn()
            lock.lock()
            out.latest.merge(found) { a, _ in a }
            if let note { out.notes[src] = note }
            lock.unlock()
        }
        for it in items where it.copy > 0 { out.latest[it.id] = out.latest[it.baseID] }   // 同一個項目的另一份
        return out
    }

    /// 上一次 softwareupdate 的結果（存在 UserDefaults）
    enum MacOSCacheKey { static let names = "macOSUpdatesCache", at = "macOSUpdatesCheckedAt" }

    /// 每個來源花了多久（寫進系統紀錄；設了 STACKVANE_TIMING 時也印出來）
    private static func timing(_ name: String, _ sec: TimeInterval) {
        let line = String(format: "check %@: %.1fs", name, sec)
        Log.info(line)
        if ProcessInfo.processInfo.environment["STACKVANE_TIMING"] != nil { FileHandle.standardError.write(Data((line + "\n").utf8)) }
    }

    // MARK: 從網頁下載的 App（各家自己的更新來源）

    /// 已安裝那一份的建置編號（CFBundleVersion）
    static func build(of path: String?) -> String? {
        path.flatMap { NSDictionary(contentsOfFile: $0 + "/Contents/Info.plist")?["CFBundleVersion"] as? String }
    }

    static func appFeeds(_ items: [Item]) -> ([String: String], String?) {
        let mine = items.filter { $0.source == .manual && $0.feed != nil }
        var m: [String: String] = [:]
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: mine.count) { i in
            let it = mine[i]
            let v: String
            if let new = AppFeeds.update(it.feed!, installed: it.version, build: build(of: it.path)) {
                guard new.newer else { return }
                v = new.version
            } else if let old = it.latest { v = old }   // 這次查不到：沿用上次的結果
            else { return }
            lock.lock(); m[it.id] = v; lock.unlock()
        }
        return (m, nil)
    }

    // MARK: 自製 App（GitHub、Gitee、Codeberg、GitLab… 的 Release）

    /// 自製 App 有兩個新版來源，取比較新的那個：
    /// 1. 本機原始碼資料夾裡已 commit 的 build.sh 版本（不用連網路，沒有 remote 也能用）
    /// 2. 程式碼託管平台上最新的 Release（origin 指向 GitHub、Gitee、Codeberg、GitLab… 時）
    /// 版本比已安裝的新才算有更新
    /// evenIfOff：使用者自己按了檢查，關掉的管道也查（不然會沒查就說「已是最新」）
    static func codeHosts(_ items: [Item], evenIfOff: Bool = false) -> ([String: String], String?) {
        let mine = items.filter { $0.source == .selfMade && ($0.sourceDir != nil || $0.repo != nil) }
        let off = evenIfOff ? [] : Channel.disabled
        guard !mine.isEmpty else { return ([:], nil) }
        var m: [String: String] = [:]
        func offer(_ v: String, for it: Item) {
            guard isNewer(v, than: it.version) else { return }
            if let cur = m[it.id], !isNewer(v, than: cur) { return }
            m[it.id] = v
        }
        for it in mine {
            if let dir = it.sourceDir, let v = Inventory.committedVersion(in: dir) { offer(v, for: it) }
        }
        let repos = Array(Set(mine.compactMap(\.repo))).filter { !off.contains(Channel.of($0)) }   // 關掉的管道不查
        var results: [CodeRepo: CodeRepo.Latest] = [:]
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: repos.count) { i in
            let r = repos[i].latest()
            lock.lock(); results[repos[i]] = r; lock.unlock()
        }
        var failed: [String] = []
        for (repo, r) in results {
            switch r {
            case .version(let v):
                for it in mine where it.repo == repo { offer(v, for: it) }
            case .noRelease: break          // 還沒發布過 Release，不算錯誤
            case .failed: failed.append(repo.label)
            }
        }
        return (m, failed.isEmpty ? nil : L("Couldn't check the code host for: %@", failed.sorted().joined(separator: ", ")))
    }

    // MARK: Homebrew（命令列 + App）

    static func brew() -> ([String: String], String?) {
        guard Shell.which("brew") != nil else { return ([:], nil) }
        let up = Shell.run("brew", ["update", "--quiet"], timeout: 300)
        let r = Shell.run("brew", ["outdated", "--json=v2", "--greedy-auto-updates"], timeout: 180)
        guard let obj = Inventory.json(r.out) as? [String: Any] else {
            return ([:], L("Homebrew check failed: %@", firstLine(r.err)))
        }
        var m: [String: String] = [:]
        for f in obj["formulae"] as? [[String: Any]] ?? [] {
            if f["pinned"] as? Bool == true { continue }   // 使用者用 brew pin 固定了版本
            // 第三方 tap 的名稱是「帳號/tap/套件」，清單裡只用最後一段
            if let n = (f["name"] as? String)?.split(separator: "/").last, let v = f["current_version"] as? String { m["brewFormula:" + n] = v }
        }
        for c in obj["casks"] as? [[String: Any]] ?? [] {
            if c["pinned"] as? Bool == true { continue }
            // 「6.0.6,3247」逗號後面是建置編號，只顯示前面
            if let n = c["name"] as? String, let v = c["current_version"] as? String {
                m["brewCask:" + n] = v.split(separator: ",").first.map(String.init) ?? v
            }
        }
        return (m, up.ok ? nil : L("brew update failed, so results may be out of date: %@", firstLine(up.err)))
    }

    // MARK: App Store

    static func mas() -> ([String: String], String?) {
        guard Shell.which("mas") != nil else { return ([:], L("mas is not installed, so the App Store can't be checked (brew install mas)")) }
        let r = Shell.run("mas", ["outdated"], timeout: 180)
        var m: [String: String] = [:]
        // 「1627217996  Brother Transfer Express  (1.2.4  -> 1.2.6)」，版本後面可能有多個空格
        let re = try! NSRegularExpression(pattern: #"^\s*(\d+)\s+.*\(\s*(\S+)\s+->\s+([^\s)]+)\s*\)\s*$"#)
        for line in r.out.split(separator: "\n").map(String.init) {
            let ns = line as NSString
            if let g = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                m["appStore:" + ns.substring(with: g.range(at: 1))] = ns.substring(with: g.range(at: 3))
            }
        }
        return (m, r.ok || !m.isEmpty ? nil : L("App Store check failed: %@", firstLine(r.err)))
    }

    // MARK: npm

    static func npm() -> ([String: String], String?) {
        guard Shell.which("npm") != nil else { return ([:], nil) }
        // 有過期套件時 npm outdated 會回傳 1，這是正常的
        let r = Shell.run("npm", ["outdated", "-g", "--json"], timeout: 120)
        guard let obj = Inventory.json(r.out.isEmpty ? "{}" : r.out) as? [String: Any] else {
            return ([:], L("npm check failed: %@", firstLine(r.err)))
        }
        // 連不上時 npm 會輸出 {"error": {"code": …, "summary": …}}
        if let e = obj["error"] as? [String: Any], e["latest"] == nil {
            return ([:], L("npm check failed: %@", firstLine(e["summary"] as? String ?? e["code"] as? String ?? r.err)))
        }
        var m: [String: String] = [:]
        for (name, v) in obj {
            if let d = v as? [String: Any], let latest = d["latest"] as? String,
               let current = d["current"] as? String, Version.semverNewer(latest, than: current) {   // 裝了測試版的不要降級
                m["npm:" + name] = latest
            }
        }
        return (m, nil)
    }

    // MARK: uv tool

    static func uv() -> ([String: String], String?) {
        guard Shell.which("uv") != nil else { return ([:], nil) }
        let r = Shell.run("uv", ["tool", "list", "--outdated"], timeout: 120)
        var m: [String: String] = [:]
        // 「ruff v0.6.0 [latest: 0.7.1]」
        let re = try! NSRegularExpression(pattern: #"^(\S+)\s+v\S+\s+\[latest:\s*v?([^\]\s]+)\]"#)
        for line in r.out.split(separator: "\n").map(String.init) {
            let ns = line as NSString
            if let g = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                m["uv:" + ns.substring(with: g.range(at: 1))] = ns.substring(with: g.range(at: 2))
            }
        }
        return (m, r.ok ? nil : L("uv check failed: %@", firstLine(r.err)))
    }

    // MARK: cargo（用 cargo search 查 crates.io 最新版）

    static func cargo(_ items: [Item]) -> ([String: String], String?) {
        let list = items.filter { $0.source == .cargo && $0.update != nil }
        var m: [String: String] = [:]
        var failure: String?
        for it in list {
            let r = Shell.run("cargo", ["search", it.key, "--limit", "1"], timeout: 60)
            if !r.ok { failure = firstLine(r.err); continue }
            // 「ripgrep = "14.1.1"    # ...」
            if let line = r.out.split(separator: "\n").first(where: { $0.hasPrefix(it.key + " = ") }),
               let q1 = line.firstIndex(of: "\""), let q2 = line[line.index(after: q1)...].firstIndex(of: "\"") {
                let v = String(line[line.index(after: q1)..<q2])
                // 測試版不推薦：cargo install 本來就只會裝正式版
                if Version.semverNewer(v, than: it.version), !v.contains("-") || it.version.contains("-") { m[it.id] = v }
            }
        }
        return (m, failure.map { L("Cargo check failed: %@", $0) })
    }

    // MARK: go（用 go list -m 查模組最新版）

    static func goModules(_ items: [Item]) -> ([String: String], String?) {
        var m: [String: String] = [:]
        var failed = false
        for it in items where it.source == .go && it.version.first?.isNumber == true {   // 自己在本機編譯的（devel）沒有版本可以比
            let r = Shell.run("go", ["list", "-m", "-json", (it.module ?? it.key) + "@latest"], timeout: 60,
                              extraEnv: ["GOFLAGS": "-mod=mod", "GO111MODULE": "on"])
            guard let d = Inventory.json(r.out) as? [String: Any], var v = d["Version"] as? String else { failed = true; continue }
            if v.hasPrefix("v") { v.removeFirst() }
            if Version.semverNewer(v, than: it.version) { m[it.id] = v }
        }
        return (m, failed ? L("The latest version of some Go programs could not be found") : nil)
    }

    // MARK: rustup

    static func rustup() -> ([String: String], String?) {
        guard Shell.which("rustup") != nil else { return ([:], nil) }
        let r = Shell.run("rustup", ["check"], timeout: 120)
        var m: [String: String] = [:]
        // 「stable-aarch64-apple-darwin - Update available : 1.100.1 (...) -> 1.101.0 (...)」
        for line in r.out.split(separator: "\n").map(String.init) where line.lowercased().contains("update available") {
            let tc = String(line.split(separator: " ").first ?? "")
            if let arrow = line.range(of: "-> ") {
                let v = line[arrow.upperBound...].split(separator: " ").first.map(String.init) ?? ""
                if !tc.isEmpty, !v.isEmpty { m["rustup:" + tc] = v }
            }
        }
        // 新版 rustup 有更新時結束碼是 100，不是失敗
        return (m, r.ok || (r.code == 100 && !r.timedOut) ? nil : L("rustup check failed: %@", firstLine(r.err)))
    }

    // MARK: VS Code（向擴充套件市集查最新正式版）

    static func vscode(_ items: [Item]) -> ([String: String], String?) {
        let exts = items.filter { $0.source == .vscode }
        guard !exts.isEmpty else { return ([:], nil) }
        let criteria = exts.map { ["filterType": 7, "value": $0.key] as [String: Any] }
        let body: [String: Any] = ["filters": [["criteria": criteria, "pageSize": 1000]], "flags": 0x1 | 0x10]
        var req = URLRequest(url: URL(string: "https://marketplace.visualstudio.com/_apis/public/gallery/extensionquery")!)
        req.httpMethod = "POST"
        req.setValue("application/json;api-version=3.0-preview.1", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)

        guard let data = fetch(req, within: 20), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = obj["results"] as? [[String: Any]] else { return ([:], L("Could not reach the VS Code Marketplace")) }

        #if arch(arm64)
        let platform = "darwin-arm64"
        #else
        let platform = "darwin-x64"
        #endif
        let installed = Dictionary(exts.map { ($0.key.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        var m: [String: String] = [:]
        for r in results {
            for e in r["extensions"] as? [[String: Any]] ?? [] {
                guard let pub = (e["publisher"] as? [String: Any])?["publisherName"] as? String,
                      let name = e["extensionName"] as? String,
                      let it = installed["\(pub).\(name)".lowercased()] else { continue }
                // 第一個「不是預先發行版、平台相符」的版本就是最新正式版
                for v in e["versions"] as? [[String: Any]] ?? [] {
                    let props = v["properties"] as? [[String: Any]] ?? []
                    let pre = props.contains { $0["key"] as? String == "Microsoft.VisualStudio.Code.PreRelease" && $0["value"] as? String == "true" }
                    let tp = v["targetPlatform"] as? String
                    guard !pre, tp == nil || tp == platform || tp == "universal", let ver = v["version"] as? String else { continue }
                    if ver != it.version, isNewer(ver, than: it.version) { m[it.id] = ver }
                    break
                }
            }
        }
        return (m, nil)
    }

    // MARK: macOS 系統更新

    /// nil = 沒查成功（例如沒網路），和「沒有更新」的空陣列不同
    static func softwareUpdate() -> [String]? {
        let r = Shell.run("/usr/sbin/softwareupdate", ["--list"], timeout: 300)
        // 「* Label: macOS Golden Gate 27.1-...」下一行「Title: macOS Golden Gate 27.1, Version: 27.1, ...」
        let names: [String] = (r.out + r.err).split(separator: "\n").compactMap { line in
            let s = line.trimmingCharacters(in: .whitespaces)
            guard s.hasPrefix("Title:") else { return nil }
            return s.dropFirst(6).split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
        }
        return names.isEmpty && !r.ok ? nil : names
    }

    // MARK: 小工具

    /// 送出網路要求並等結果，最多等 limit 秒：一個來源太慢時，不要讓所有結果都跟著等
    static func fetch(_ req: URLRequest, within limit: TimeInterval) -> Data? {
        final class Box: @unchecked Sendable { var data: Data? }
        let box = Box(), sem = DispatchSemaphore(value: 0)
        let task = URLSession.shared.dataTask(with: req) { d, _, _ in box.data = d; sem.signal() }
        task.resume()
        guard sem.wait(timeout: .now() + limit) == .success else { task.cancel(); return nil }
        return box.data
    }

    static func firstLine(_ s: String) -> String {
        s.split(separator: "\n").first.map(String.init) ?? "—"
    }

    /// 簡單比較數字版本：1.10.0 比 1.9.9 新。
    static func isNewer(_ a: String, than b: String) -> Bool { Version.newer(a, than: b) }
}

/// 用時鐘時間判斷「該再做一次了」
enum Age {
    /// 上次的時間在未來，代表時鐘被往回調過：當成該做了，不然要等到那個時間才會再做
    static func due(_ last: Date, _ interval: TimeInterval) -> Bool {
        let age = Date().timeIntervalSince(last)
        return age >= interval || age < -60
    }

    /// 「上次檢查」的短寫：今天的寫時間；不是今天的寫日期，不然昨天的「14:44」看起來像剛查過
    static func stamp(_ d: Date, now: Date = Date()) -> String {
        Calendar.current.isDate(d, inSameDayAs: now) ? clock.string(from: d) : day.string(from: d)
    }
    private static let clock: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
    private static let day: DateFormatter = { let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("Md"); return f }()
}

/// macOS 系統更新的檢查結果快取
enum MacOSUpdateCache {
    static func fresh() -> [String]? {
        let d = UserDefaults.standard
        guard let at = d.object(forKey: UpdateCheck.MacOSCacheKey.at) as? Date,
              let names = d.stringArray(forKey: UpdateCheck.MacOSCacheKey.names),
              reusable(names, checkedAt: at, boot: bootTime) else { return nil }
        return names
    }

    /// 上次沒有更新：3 小時內沿用。上次有更新：可能已經裝好了，只沿用 15 分鐘。
    /// 查完之後重新開機過（多半就是裝了 macOS 更新）一律重查
    static func reusable(_ names: [String], checkedAt at: Date, boot: Date?) -> Bool {
        if let boot, at < boot { return false }
        return !Age.due(at, names.isEmpty ? 3 * 3600 : 15 * 60)
    }

    /// 這次開機的時間
    static var bootTime: Date? {
        var t = timeval(), size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &t, &size, nil, 0) == 0, t.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(t.tv_sec))
    }

    static func save(_ names: [String]) {
        let d = UserDefaults.standard
        d.set(names, forKey: UpdateCheck.MacOSCacheKey.names)
        d.set(Date(), forKey: UpdateCheck.MacOSCacheKey.at)
    }
}
