import Foundation

/// 其他套件管理工具：RubyGems、pipx、mise、MacPorts、Nix、conda。
/// 每個都用工具自己的指令列出、檢查和更新；電腦上沒裝的會自動略過。
enum MoreManagers {
    static var inventoryJobs: [() -> [Item]] { [gems, pipx, mise, macPorts, nix, conda] }
    static var checks: [(Source, ([Item]) -> ([String: String], String?))] {
        [(.gem, gemOutdated), (.pipx, pipxOutdated), (.mise, miseOutdated),
         (.macports, { _ in portOutdated() })]
    }

    // MARK: RubyGems

    /// macOS 內建的 Ruby（/usr/bin/gem）的套件是系統的一部分，不列出也不更新；
    /// 只列使用者自己裝的（~/.gem），或 Homebrew、rbenv 等其他 Ruby 的套件
    static var systemRuby: Bool { Shell.which("gem") == "/usr/bin/gem" }

    static func gems() -> [Item] {
        guard Shell.which("gem") != nil else { return [] }
        var dirs: [String] = []
        if systemRuby {
            let base = Shell.home + "/.gem/ruby"
            for v in (try? FileManager.default.contentsOfDirectory(atPath: base)) ?? [] { dirs.append(base + "/" + v) }
        } else {
            dirs.append(Shell.run("gem", ["env", "gemdir"], timeout: 30).out.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        var latest: [String: String] = [:]
        for d in dirs {
            for f in (try? FileManager.default.contentsOfDirectory(atPath: d + "/specifications")) ?? [] where f.hasSuffix(".gemspec") {
                // 「nokogiri-1.16.0-arm64-darwin」：版本後面的平台名稱不算版本
                let base = String(f.dropLast(8)).replacingOccurrences(of: #"-(arm64|aarch64|x86_64|universal|java)(-.*)?$"#, with: "", options: .regularExpression)
                guard let (n, v) = splitNameVersion(base) else { continue }
                if latest[n].map({ Version.newer(v, than: $0) }) ?? true { latest[n] = v }
            }
        }
        return latest.map { n, v in
            var it = Item(name: n, source: .gem, key: n, version: v, vendor: "RubyGems")
            it.homepage = "https://rubygems.org/gems/\(n)"
            it.update = Command(program: "gem", args: ["update", n] + (systemRuby ? ["--user-install"] : []))
            return it
        }
    }

    /// 這次沒查成功：沿用上次查到的更新
    private static func keep(_ items: [Item], _ s: Source) -> [String: String] {
        Dictionary(items.filter { $0.source == s }.compactMap { i in i.latest.map { (i.id, $0) } }, uniquingKeysWith: { a, _ in a })
    }

    static func gemOutdated(_ items: [Item]) -> ([String: String], String?) {
        guard Shell.which("gem") != nil else { return ([:], nil) }
        let mine = Set(gems().map(\.key))
        guard !mine.isEmpty else { return ([:], nil) }
        let r = Shell.run("gem", ["outdated"], timeout: 180)
        if !r.ok { return (keep(items, .gem), L("RubyGems check failed: %@", UpdateCheck.firstLine(r.err))) }
        var m: [String: String] = [:]
        // 「rake (13.0.6 < 13.2.1)」
        for (n, _, new) in parse(r.out, #"^(\S+)\s+\((\S+)\s+<\s+([^)\s]+)\)"#) where mine.contains(n) { m["gem:" + n] = new }
        return (m, nil)
    }

    // MARK: pipx

    static func pipx() -> [Item] {
        guard Shell.which("pipx") != nil else { return [] }
        let r = Shell.run("pipx", ["list", "--json"], timeout: 60)
        guard let obj = Inventory.json(r.out) as? [String: Any], let venvs = obj["venvs"] as? [String: Any] else { return [] }
        return venvs.compactMap { name, v in
            guard let md = (v as? [String: Any])?["metadata"] as? [String: Any],
                  let main = md["main_package"] as? [String: Any],
                  let ver = main["package_version"] as? String else { return nil }
            let pkg = main["package"] as? String ?? name
            var it = Item(name: name, source: .pipx, key: name, version: ver, vendor: "PyPI")
            it.detail = pkg
            it.homepage = "https://pypi.org/project/\(pkg)/"
            it.update = Command(program: "pipx", args: ["upgrade", name])
            return it
        }
    }

    /// pipx 沒有「列出過期」的指令，所以直接問 PyPI 每個套件的最新版
    static func pipxOutdated(_ items: [Item]) -> ([String: String], String?) {
        let list = items.filter { $0.source == .pipx }
        var m: [String: String] = [:]
        var failure: String?
        let lock = NSLock()
        Shell.parallel(list.count) { i in
            let it = list[i], pkg = it.detail.isEmpty ? it.key : it.detail
            let r = Shell.run("curl", ["-sS", "-m", "20", "-A", "Stackvane", "https://pypi.org/pypi/\(pkg)/json"], timeout: 30)
            let obj = Inventory.json(r.out) as? [String: Any]
            guard let info = obj?["info"] as? [String: Any], let new = info["version"] as? String else {
                lock.lock()
                if let old = it.latest { m[it.id] = old }   // 這次連不上
                // PyPI 上沒有這個套件（例如從 Git 裝的）會回一份 JSON，不算失敗；連不上或回錯誤網頁才算
                if !r.ok { failure = UpdateCheck.firstLine(r.err) } else if obj == nil { failure = "pypi.org" }
                lock.unlock()
                return
            }
            guard Version.newer(new, than: it.version) else { return }
            let v = new
            lock.lock(); m[it.id] = v; lock.unlock()
        }
        return (m, failure.map { L("pipx check failed: %@", $0) })
    }

    // MARK: mise（各種語言的版本管理）

    static func mise() -> [Item] {
        guard Shell.which("mise") != nil else { return [] }
        let r = Shell.run("mise", ["ls", "--installed", "--json"], timeout: 60)
        guard let obj = Inventory.json(r.out) as? [String: Any] else { return [] }
        return obj.flatMap { tool, v -> [Item] in
            ((v as? [[String: Any]]) ?? []).compactMap { e in
                guard let ver = e["version"] as? String else { return nil }
                var it = Item(name: tool, source: .mise, key: tool + "@" + ver, version: ver, vendor: "mise")
                it.isDependency = !(e["active"] as? Bool ?? false)
                it.detail = (e["active"] as? Bool ?? false) ? L("In use") : L("Installed, not in use")
                it.update = Command(program: "mise", args: ["upgrade", tool])
                return it
            }
        }
    }

    static func miseOutdated(_ items: [Item]) -> ([String: String], String?) {
        guard Shell.which("mise") != nil else { return ([:], nil) }
        let r = Shell.run("mise", ["outdated", "--json"], timeout: 180)
        guard let obj = Inventory.json(r.out) as? [String: Any] else {
            return r.ok ? ([:], nil) : (keep(items, .mise), L("mise check failed: %@", UpdateCheck.firstLine(r.err)))
        }
        var m: [String: String] = [:]
        for (tool, v) in obj {
            guard let d = v as? [String: Any], let cur = d["current"] as? String, let new = d["latest"] as? String else { continue }
            m["mise:" + tool + "@" + cur] = new
        }
        return (m, r.ok ? nil : L("mise check failed: %@", UpdateCheck.firstLine(r.err)))
    }

    // MARK: MacPorts

    static func macPorts() -> [Item] {
        guard Shell.which("port") != nil else { return [] }
        let r = Shell.run("port", ["-q", "installed", "requested"], timeout: 120)
        // 「  zlib @1.3.1_0 (active)」；只列正在用的版本
        return parse(r.out, #"^\s*(\S+)\s+@(\S+?)(?:\+\S*)?\s+\(active\)"#).map { n, v, _ in
            var it = Item(name: n, source: .macports, key: n, version: v, vendor: "MacPorts")
            it.homepage = "https://ports.macports.org/port/\(n)/"
            it.update = Command(program: "port", args: ["upgrade", n], sudo: true)
            return it
        }
    }

    static func portOutdated() -> ([String: String], String?) {
        guard Shell.which("port") != nil else { return ([:], nil) }
        let r = Shell.run("port", ["-q", "outdated"], timeout: 180)
        var m: [String: String] = [:]
        // 「zlib  1.3_0 < 1.3.1_0」
        for (n, _, new) in parse(r.out, #"^(\S+)\s+(\S+)\s+<\s+(\S+)"#) { m["macports:" + n] = new }
        return (m, r.ok ? nil : L("MacPorts check failed: %@", UpdateCheck.firstLine(r.err)))
    }

    // MARK: Nix（nix profile）

    static func nix() -> [Item] {
        guard Shell.which("nix") != nil else { return [] }
        let r = Shell.run("nix", ["profile", "list", "--json"], timeout: 60)
        guard let obj = Inventory.json(r.out) as? [String: Any] else { return [] }
        var elems: [(String, [String: Any])] = []
        if let d = obj["elements"] as? [String: Any] {
            elems = d.compactMap { k, v in (v as? [String: Any]).map { (k, $0) } }
        } else if let a = obj["elements"] as? [[String: Any]] {     // 舊版 nix 是陣列
            elems = a.enumerated().map { i, e in
                (((e["attrPath"] as? String)?.split(separator: ".").last).map(String.init) ?? "\(i)", e)
            }
        }
        return elems.compactMap { name, e in
            guard let store = (e["storePaths"] as? [String])?.first else { return nil }
            let base = (store as NSString).lastPathComponent
            let nameVer = base.split(separator: "-", maxSplits: 1).last.map(String.init) ?? base
            let ver = nixVersion(nameVer) ?? "—"
            var it = Item(name: name, source: .nix, key: name, version: ver, vendor: "Nix")
            it.detail = e["originalUrl"] as? String ?? ""
            it.managedBy = L("Stackvane can't check Nix for new versions yet; run nix profile upgrade")
            return it
        }
    }

    // MARK: conda（base 環境裡你自己要求安裝的套件）

    static func conda() -> [Item] {
        guard let exe = ["conda", "mamba", "micromamba"].first(where: { Shell.which($0) != nil }) else { return [] }
        let hist = Shell.run(exe, ["env", "export", "-n", "base", "--from-history", "--json"], timeout: 120)
        let list = Shell.run(exe, ["list", "-n", "base", "--json"], timeout: 120)
        guard let h = Inventory.json(hist.out) as? [String: Any],
              let deps = h["dependencies"] as? [Any],     // 裡面可能夾著 {"pip": […]}
              let all = Inventory.json(list.out) as? [[String: Any]] else { return [] }
        // 「numpy>=1.26」「conda-forge::numpy[version='>=1.26']」→ numpy
        let wanted = Set(deps.compactMap { ($0 as? String)?.components(separatedBy: "::").last?
            .split(whereSeparator: { "=<>~![ ".contains($0) }).first.map(String.init) })
        return all.compactMap { p in
            guard let n = p["name"] as? String, wanted.contains(n), let v = p["version"] as? String else { return nil }
            var it = Item(name: n, source: .conda, key: n, version: v, vendor: p["channel"] as? String ?? "conda")
            it.homepage = "https://anaconda.org/conda-forge/\(n)"
            it.managedBy = L("Stackvane can't check conda for new versions yet; run conda update")
            return it
        }
    }

    // MARK: 小工具

    /// 「rake-13.2.1」→（rake, 13.2.1）：最後一個後面接數字的「-」
    static func splitNameVersion(_ s: String) -> (String, String)? {
        let chars = Array(s)
        for i in stride(from: chars.count - 2, through: 1, by: -1) where chars[i] == "-" && chars[i + 1].isNumber {
            return (String(chars[..<i]), String(chars[(i + 1)...]))
        }
        return nil
    }

    /// Nix 的規則：第一個後面不是英文字母的「-」之後就是版本（「glibc-2.39-52」是 2.39-52）；
    /// 結尾的「-bin」「-man」是輸出的種類，不算版本
    static func nixVersion(_ s: String) -> String? {
        guard let r = s.range(of: #"-(?=[^A-Za-z])"#, options: .regularExpression) else { return nil }
        let v = s[r.upperBound...].replacingOccurrences(of: #"-(bin|dev|man|lib|doc|info|out)$"#, with: "", options: .regularExpression)
        return v.isEmpty ? nil : v
    }

    /// 每一行套正規表示式，回傳前三個群組（不足的補空字串）
    static func parse(_ text: String, _ pattern: String) -> [(String, String, String)] {
        let re = try! NSRegularExpression(pattern: pattern)
        return text.split(separator: "\n").compactMap { l in
            let line = String(l), ns = line as NSString
            guard let g = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
            func at(_ i: Int) -> String { i < g.numberOfRanges && g.range(at: i).location != NSNotFound ? ns.substring(with: g.range(at: i)) : "" }
            return (at(1), at(2), at(3))
        }
    }
}
