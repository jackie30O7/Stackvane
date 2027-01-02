import Foundation

/// 終端機指令「stackvane」。用的是跟視窗一樣的清單、搜尋和更新方式；
/// 安裝、更新和解除安裝前都會先列出要做什麼並詢問。
enum CLI {
    struct Options: Equatable {
        var command = "help"
        var names: [String] = []
        var yes = false, json = false, all = false, store = false
        var bad: String?
    }

    static func parse(_ args: [String]) -> Options {
        var o = Options()
        var words: [String] = [], literal = false
        for a in args {
            if literal || !a.hasPrefix("-") { words.append(a); continue }
            switch a {
            case "--": literal = true
            case "-y", "--yes": o.yes = true
            case "--json": o.json = true
            case "-a", "--all": o.all = true
            case "--app-store": o.store = true
            case "-h", "--help": words.insert("help", at: 0)
            case "-v", "--version": words.insert("version", at: 0)
            default: o.bad = o.bad ?? a
            }
        }
        if let c = words.first { o.command = ["ls": "list", "outdated": "updates", "upgrade": "update", "remove": "uninstall"][c] ?? c; o.names = Array(words.dropFirst()) }
        return o
    }

    static func run(_ args: [String]) -> Int32 {
        MainActor.assumeIsolated { Localization.apply() }
        setvbuf(stdout, nil, _IOLBF, 0)      // 接到別的程式時，輸出順序也要正確
        let o = parse(args)
        if let b = o.bad { return fail(L("Unknown option: %@", b)) }
        switch o.command {
        case "help": help(); return 0
        case "version": print("Stackvane \(About.version)"); return 0
        case "list": show(Inventory.collect(sync: false).filter { !$0.isDependency }, o); return 0
        case "updates": return updates(o)
        case "search": return search(o)
        case "install": return install(o)
        case "update": return update(o)
        case "uninstall": return uninstall(o)
        default: return fail(L("Unknown command: %@", o.command) + " (stackvane help)")
        }
    }

    // MARK: 輸出

    private static func fail(_ s: String) -> Int32 { FileHandle.standardError.write(Data((s + "\n").utf8)); return 1 }

    private static func help() {
        let rows = [("list", L("List installed items")), ("updates", L("List available updates")), ("search <…>", L("Search Homebrew; add --app-store to search the App Store too")),
                    ("install <…>", L("Install by name, or by the ID that search shows")), ("update <…> | --all", L("Update the named items, or everything")),
                    ("uninstall <…>", L("Move an app and its files to the Trash, or remove a package")), ("version", L("Version"))]
        print("Stackvane \(About.version)\n\nstackvane <command>\n" + table(rows.map { ["  " + $0.0, $0.1] })
              + "\n\n" + table([["  -y, --yes", L("Don't ask for confirmation")], ["  --json", "list, updates, search"]]))
    }

    /// 中文等全形字在終端機佔兩格
    static func width(_ s: String) -> Int {
        s.reduce(0) { n, c in
            let v = c.unicodeScalars.first!.value
            return n + ((0x1100...0x115F).contains(v) || (0x2E80...0xA4CF).contains(v) || (0xAC00...0xD7A3).contains(v) || (0xF900...0xFAFF).contains(v) || (0xFE30...0xFE6F).contains(v)
                || (0xFF00...0xFF60).contains(v) || (0x1F300...0x1FAFF).contains(v) || (0x20000...0x3FFFD).contains(v) ? 2 : 1)
        }
    }

    static func table(_ rows: [[String]]) -> String {
        // 名稱和說明是別人寫的：拿掉控制字元，不讓它影響終端機
        let rows = rows.map { $0.map(clean) }
        let n = rows.map(\.count).max() ?? 0
        let w = (0..<n).map { i in min(rows.map { i < $0.count ? width($0[i]) : 0 }.max() ?? 0, 44) }
        return rows.map { r in
            r.enumerated().map { i, s in i == r.count - 1 ? s : s + String(repeating: " ", count: max(0, w[i] - width(s))) }.joined(separator: "  ")
        }.joined(separator: "\n")
    }

    static func clean(_ s: String) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.map { $0.properties.generalCategory == .control || $0.properties.generalCategory == .format ? " " : $0 }))
    }

    private static func json(_ rows: [[String: String]]) {
        if let d = try? JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) { print(String(decoding: d, as: UTF8.self)) }
    }

    private static func show(_ items: [Item], _ o: Options) {
        let l = items.sorted { ($0.source.title, $0.sortName) < ($1.source.title, $1.sortName) }
        if o.json { json(l.map { ["id": $0.id, "name": $0.name, "source": $0.source.rawValue, "version": $0.version].merging($0.latest.map { ["latest": $0] } ?? [:]) { a, _ in a } }); return }
        print(table(l.map { [$0.name, $0.version + ($0.latest.map { " → " + $0 } ?? ""), $0.source.title, $0.id] }))
    }

    /// 在終端機問一次；不是在終端機執行時一定要加 --yes
    private static func confirm(_ question: String, yes: Bool, always: Bool = false) -> Bool {
        print(question)
        if yes && !always { return true }
        guard isatty(0) == 1 else { _ = fail(always ? L("Software from a third-party tap has to be confirmed by a person in Terminal.") : L("No one can answer here. Add --yes to continue without asking.")); return false }
        print("[y/N] ", terminator: ""); fflush(stdout)
        return ["y", "yes"].contains((readLine() ?? "").trimmingCharacters(in: .whitespaces).lowercased())
    }

    // MARK: 執行

    /// 直接接上使用者的終端機：看得到進度，sudo 也在這裡問密碼（Stackvane 不經手）
    static func spawn(_ program: String, _ args: [String], install: Bool = false) -> Int32 {
        guard let exe = Shell.which(program) else { return fail(L("%@ not found", program)) }
        var env = Shell.environment
        env["NO_COLOR"] = ProcessInfo.processInfo.environment["NO_COLOR"]
        env["LANG"] = ProcessInfo.processInfo.environment["LANG"] ?? env["LANG"]
        env["HOMEBREW_NO_AUTOREMOVE"] = "1"
        if install { env["HOMEBREW_NO_AUTO_UPDATE"] = nil }      // 安裝要用新的目錄
        var argv: [UnsafeMutablePointer<CChar>?] = ([exe] + args).map { strdup($0) } + [nil]
        var envp: [UnsafeMutablePointer<CChar>?] = env.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { argv.forEach { free($0) }; envp.forEach { free($0) } }
        fflush(stdout)
        var pid: pid_t = 0
        guard posix_spawn(&pid, exe, nil, nil, &argv, &envp) == 0 else { return 126 }
        var st: Int32 = 0
        while waitpid(pid, &st, 0) == -1 && errno == EINTR {}
        return st & 0x7f == 0 ? (st >> 8) & 0xff : 128 + (st & 0x7f)
    }

    private static func run(_ it: Item) -> Bool {
        guard let c = it.update else { return false }
        print("\n" + clean(Runner.title(it)))
        let code = c.sudo ? spawn(Shell.sudo, ["--", Shell.which(c.program) ?? c.program] + c.args) : spawn(c.program, c.args, install: it.action == .install)
        print(code == 0 ? "✔ " + L("Done") : "✘ " + L("Failed"))
        return code == 0
    }

    // MARK: 找項目

    enum Match<T> { case one(T), many([T]), none }

    /// 先看完整的 ID，再看名稱或套件名稱（不分大小寫）
    static func find(_ name: String, _ items: [Item]) -> Match<Item> {
        if let i = items.first(where: { $0.id == name }) { return .one(i) }
        let l = items.filter { $0.name.lowercased() == name.lowercased() || $0.key.lowercased() == name.lowercased() }
        return l.count == 1 ? .one(l[0]) : l.isEmpty ? .none : .many(l)
    }

    private static func pick(_ name: String, _ items: [Item]) -> Item? {
        switch find(name, items) {
        case .one(let i): return i
        case .none: _ = fail(L("Nothing matches “%@”", name))
        case .many(let l): _ = fail(L("More than one item matches. Use one of these IDs:") + "\n" + l.map { "  " + $0.id }.joined(separator: "\n"))
        }
        return nil
    }

    // MARK: 指令

    private static func checked(macOS: Bool) -> [Item] {
        var items = Inventory.collect()
        let r = UpdateCheck.run(items: items, includeMacOS: macOS)
        for i in items.indices { items[i].latest = r.latest[items[i].id] }
        for (s, n) in r.notes { _ = fail("\(s.title): \(n)") }
        return MainActor.assumeIsolated { [items] in Skips.apply(items) }
    }

    private static func updates(_ o: Options) -> Int32 {
        let l = checked(macOS: true).filter(\.hasUpdate)
        if l.isEmpty && !o.json { print(L("Everything is up to date ✓")) } else { show(l, o) }
        return 0
    }

    private static func update(_ o: Options) -> Int32 {
        guard o.all != !o.names.isEmpty else { return fail("stackvane update <…> | --all") }
        let items = checked(macOS: false)
        var picked: [Item] = []
        if o.all { picked = items.filter { $0.hasUpdate && $0.update != nil } } else {
            for n in o.names {
                guard let i = pick(n, items) else { return 1 }
                if i.hasUpdate && i.update == nil { return fail("\(i.name): " + (i.cantUpdateReason ?? i.downloadPage ?? L("Stackvane has no update command for this"))) }
                if i.hasUpdate { picked.append(i) } else { print("\(i.name): " + L("Up to date")) }
            }
        }
        // 自己正在執行，換掉要由 App 來做
        if picked.contains(where: { $0.path == Bundle.main.bundlePath }) {
            print(L("Update Stackvane itself in Settings > Check for Updates."))
            picked.removeAll { $0.path == Bundle.main.bundlePath }
        }
        // 可能要重新買授權的：全部更新時略過，指定名稱才更新
        if o.all {
            for i in picked where Licenses.mayNeedNewLicense(i) { print(L("Skipped %@: the new major version may need a new license. Name it to update it anyway.", i.name)) }
            picked.removeAll(where: Licenses.mayNeedNewLicense)
        }
        guard !picked.isEmpty else { if o.all { print(L("Everything is up to date ✓")) }; return 0 }
        let lines = picked.map { ["  " + $0.name, "\($0.version) → \($0.latest ?? "")", $0.source.title + ($0.isMajorUpdate ? " ⚠️" : "")] }
        guard confirm(L("Update these %@ items?", picked.count) + "\n" + table(lines), yes: o.yes) else { return 1 }
        let failed = picked.filter { !run($0) }
        if !failed.isEmpty { return fail(L("Failed") + ": " + failed.map(\.name).joined(separator: ", ")) }
        return 0
    }

    private static func search(_ o: Options) -> Int32 {
        let text = o.names.joined(separator: " ")
        guard !text.isEmpty else { return fail("stackvane search <…>") }
        guard let list = BrewCatalog.load() else { return fail(L("The Homebrew catalog could not be loaded. Check your internet connection and try again.")) }
        var store: [StoreApp] = []
        if o.store {
            switch AppStoreSearch.find(text, limit: 15) {
            case .apps(let l): store = l
            case .noMas: _ = fail(L("Searching the App Store needs mas, a free command-line tool.") + " (stackvane install mas)")
            case .failed: _ = fail(L("Could not search the App Store. Try again later."))
            }
        }
        let rows = AppStoreSearch.mix(BrewCatalog.search(list, BrewCatalog.Query(text), limit: 25), store)
        guard !rows.isEmpty else { return fail(L("Nothing matches “%@”", text)) }
        if o.json {
            json(rows.map { switch $0 {
                case .brew(let p): ["id": p.itemID, "name": p.title, "version": p.version, "description": p.desc]
                case .store(let a): ["id": a.itemID, "name": a.name, "version": a.version, "price": a.priceText] } })
        } else {
            print(table(rows.map { switch $0 {
                case .brew(let p): [p.itemID, p.title, p.version, p.desc]
                case .store(let a): [a.itemID, a.name, a.version, "\(a.priceText) · \(a.seller)"] } }))
        }
        return 0
    }

    /// 可以輸入名稱、搜尋列出的 ID，或「擁有者/tap/名稱」
    static func packages(_ name: String, _ list: [BrewPackage]) -> [BrewPackage] {
        list.filter { $0.itemID == name || $0.name == name.lowercased() }
    }

    private static func install(_ o: Options) -> Int32 {
        guard !o.names.isEmpty else { return fail("stackvane install <…>") }
        var jobs: [(item: Item, note: String)] = []
        var ask = false
        for n in o.names {
            if n.hasPrefix(Source.appStore.rawValue + ":") {
                let id = String(n.dropFirst(Source.appStore.rawValue.count + 1))
                guard !id.isEmpty, id.allSatisfy({ $0.isASCII && $0.isNumber }), Shell.which("mas") != nil else { return fail(L("Nothing matches “%@”", n)) }
                guard let a = AppStoreSearch.parse(Shell.run("mas", ["lookup", "--json", id], timeout: 30).out).first else { return fail(L("Nothing matches “%@”", n)) }
                guard let it = a.installItem else { return fail("\(a.name) (\(a.priceText)): \(L("Open in App Store")) — \(a.page)") }
                jobs.append((it, "App Store · \(a.seller)")); continue
            }
            guard Shell.which("brew") != nil else { return fail(L("Homebrew is not installed. Get it from brew.sh first.")) }
            var found: [BrewPackage]
            if case .tapItem = BrewCatalog.Query(n) {
                guard case .items(let l) = TapFinder.find(BrewCatalog.Query(n)) else { return fail(L("Could not ask GitHub. Try again later.")) }
                found = l
            } else {
                guard let list = BrewCatalog.load() else { return fail(L("The Homebrew catalog could not be loaded. Check your internet connection and try again.")) }
                found = packages(n, list)
            }
            guard let p = found.first else { return fail(L("Nothing matches “%@”", n) + " (stackvane search \(n))") }
            guard found.count == 1 else { return fail(L("More than one item matches. Use one of these IDs:") + "\n" + found.map { "  " + $0.itemID }.joined(separator: "\n")) }
            var note = p.desc
            if let h = p.url.flatMap({ URL(string: $0)?.host }) { note += "\n    " + L("Downloads from: %@", h) }
            if p.tap != nil {
                ask = true       // 第三方的來源一定要使用者親自確認，--yes 也不能略過
                note += "\n    ⚠️ " + L("This comes from the author's own tap, not from Homebrew. Installing it runs code written by the author with your account's access. Only this item will be trusted, not the whole tap.")
                if let s = p.sourcePage { note += "\n    " + s }
            }
            jobs.append((p.installItem, note))
        }
        for j in jobs { print("\(clean(j.item.name)) \(clean(j.item.latest ?? ""))\n    " + j.note.split(separator: "\n").map { clean(String($0)) }.joined(separator: "\n")) }
        guard confirm(jobs.map { L("Install “%@”?", clean($0.item.name)) }.joined(separator: "\n"), yes: o.yes, always: ask) else { return 1 }
        return jobs.filter { !run($0.item) }.isEmpty ? 0 : 1
    }

    private static func uninstall(_ o: Options) -> Int32 {
        guard !o.names.isEmpty else { return fail("stackvane uninstall <…>") }
        let items = Inventory.collect(sync: false)
        for n in o.names {
            guard let it = pick(n, items) else { return 1 }
            if Uninstaller.canUninstall(it), let path = it.path {
                let token = it.source == .brewCask ? it.key : CaskIndex.lookup(appPath: path, bundleID: it.source == .manual ? it.detail : nil)?.token
                let found = Uninstaller.scan(path: path, installed: items, token: token)
                let mine = found.filter(\.preselected).map(\.path), kept = found.filter { $0.reason == .own && !$0.preselected }.map(\.path), others = found.filter { $0.reason != .own }.map(\.path)
                print(([path] + mine).map { "  " + clean($0) }.joined(separator: "\n"))
                if !kept.isEmpty { print(L("Left alone, because they may hold data that exists only on this Mac:") + "\n" + kept.map { "  " + clean($0) }.joined(separator: "\n")) }
                if !others.isEmpty { print(L("Left alone, because other apps may use them:") + "\n" + others.map { "  " + clean($0) }.joined(separator: "\n")) }
                guard confirm(L("Move “%@” and the files listed first to the Trash?", it.name), yes: o.yes) else { return 1 }
                var t = Uninstaller.Tools()
                t.run = { p, a in spawn(p, p == Shell.sudo ? a.filter { $0 != "-A" } : a) }      // sudo 直接在終端機問密碼
                let r = Uninstaller.perform(.init(app: path, bundleID: it.detail, brew: BrewRemoval.item(it)?.update?.args, leftovers: mine), t)
                if r != 0 { return r }
            } else if let job = BrewRemoval.item(it) {
                guard let users = BrewRemoval.users(of: it) else { return fail(L("Homebrew check failed: %@", it.name)) }
                guard users.isEmpty else { return fail(L("“%@” can't be removed because these still use it:", it.name) + "\n" + users.map { "  " + $0 }.joined(separator: "\n")) }
                guard confirm(L("Remove “%@”?", it.name), yes: o.yes) else { return 1 }
                if !run(job) { return 1 }
            } else { return fail("\(it.name): " + L("Stackvane can't uninstall this.")) }
        }
        return 0
    }

    // MARK: 讓終端機找得到

    /// 放在 Homebrew 的指令資料夾；只建立一個指向 App 裡面的捷徑
    static var linkFolder: String? { ["/opt/homebrew/bin", "/usr/local/bin"].first { FileManager.default.isWritableFile(atPath: $0) } }
    static var script: String { Bundle.main.bundlePath + "/Contents/Resources/stackvane" }
    static var isLinked: Bool { linkFolder.map { Uninstaller.linkTarget($0 + "/stackvane") == script } ?? false }

    /// 同名的別的指令不覆蓋；指向舊位置的 Stackvane 捷徑會換掉
    static func link(_ on: Bool, folder: String? = linkFolder, script: String = script) -> Bool {
        guard let folder else { return false }
        let p = folder + "/stackvane"
        if Uninstaller.exists(p) {
            guard Uninstaller.linkTarget(p)?.hasSuffix("/Contents/Resources/stackvane") == true, (try? FileManager.default.removeItem(atPath: p)) != nil else { return false }
        }
        return !on || (try? FileManager.default.createSymbolicLink(atPath: p, withDestinationPath: script)) != nil
    }
}
