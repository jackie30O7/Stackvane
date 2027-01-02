import AppKit
import Combine
import SwiftUI

/// Automatic tests, compiled only by Tests/run.sh (never into the released app).
/// They use fake command line tools (Tests/fake-bin) and a temporary home folder, so nothing on the Mac is changed.
/// 自動測試，只有 Tests/run.sh 會編進去。用假的指令和暫時的家目錄，不會動到電腦上的東西。
enum SelfTest {
    private static var failures = 0

    private static func check(_ name: String, _ ok: Bool, _ got: Any = "") {
        print(ok ? "  ok    \(name)" : "  FAIL  \(name)  → \(got)")
        if !ok { failures += 1 }
    }

    static func run(_ suite: String) -> Never {
        MainActor.assumeIsolated {
            switch suite {
            case "logic": defaults(); versions(); tags(); sparkle(); gems(); diagnose(); yaml(); contrast(); semver(); history(); notesAndExport(); catalog()
            case "tools": tools()
            case "shell": shell()
            case "runner": runner()
            case "offline": offline()
            case "quit": quit()
            case "password": password()
            case "fuzz": fuzz()
            case "bare": bare()
            case "replace": replace()
            case "recheck": recheck()
            case "settings": settings()
            case "uninstall": uninstall()
            case "cli": search(); appStore(); homebrewSetup(); cli()
            case "web": web(); choices(); caskDownload(); clocks()
            default: check("unknown suite \(suite)", false)
            }
        }
        print(failures == 0 ? "\(suite): passed" : "\(suite): \(failures) FAILED")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: logic

    @MainActor private static func defaults() {
        check("notifications are off by default", !Notifier.enabled)
        check("automatic updates are off by default", !AutoUpdate.enabled)
    }

    private static func versions() {
        let newer = [("1.10.0", "1.9.9"), ("1.2.0", "1.2.0-beta.3"), ("1.0-rc", "1.0-beta"), ("1.0", "1.0b2"), ("1.0b2", "1.0a9"),
                     ("8.2.1", "8.2 (1234)"), ("2.0.0+1", "1.9.9+900"), ("3.0.0-beta.4", "3.0.0-beta.3"), ("1.5.0-arm64", "1.4.0"), ("2024.2", "2024.1.9"), ("6.1.1-20200", "6.1.0-20117"), ("4.7.9.261202124", "4.7.8"), ("7.1.2-27", "7.1.2-26"), ("1.2.3.1", "1.2.3")]
        for (a, b) in newer {
            check("\(a) is newer than \(b)", Version.newer(a, than: b))
            check("\(b) is not newer than \(a)", !Version.newer(b, than: a))
        }
        let same = [("3.7", "3.7.0"), ("1.2.3+45", "1.2.3"), ("1.4.0-macos-14", "1.4.0"), ("2.1-arch", "2.1"), ("4.7.8.261202124", "4.7.8"), ("6.1.0-20117", "6.1.0"), ("3.2.4-b-136", "3.2.4"), ("8.2 (1234)", "8.2"),
                    ("1.0-darwin-arm64", "1.0"), ("v1.2", "1.2"), ("—", "1.0")]
        for (a, b) in same { check("\(a) and \(b) count as the same", !Version.newer(a, than: b) && !Version.newer(b, than: a)) }
    }

    private static func tags() {
        for (raw, want) in [("v1.2.3", "1.2.3"), ("release-2.0", "2.0"), ("MyApp-1.4.0-beta.2", "1.4.0-beta.2"), ("INKSCAPE_1_4_2", "1.4.2"),
                            ("v1.2.3b1", "1.2.3b1"), ("v1.9.2p2", "1.9.2p2"), ("1.2.3rc1", "1.2.3rc1"), ("v1.2.3.r45", "1.2.3.r45"),
                            ("x264-1.2.3", "1.2.3"), ("MP4-Tool-2.0", "2.0"), ("k9s-v0.32", "0.32"), ("release1.2.3", "1.2.3"),
                            ("v2024-05-01", "2024-05-01"), ("21.0.1+12", "21.0.1+12"), ("3.5a", "3.5a"), ("build-512", "512"),
                            ("1.4.0-macos-14", "1.4.0-macos-14")] {
            check("tag \(raw)", CodeRepo.cleanTag(raw) == want, CodeRepo.cleanTag(raw))
        }
        let t = Date()
        _ = CodeRepo.cleanTag(String(repeating: "1-a", count: 5000) + "!")
        check("odd tags don't freeze", Date().timeIntervalSince(t) < 1)
        check("ssh remote", CodeRepo.parse(remote: "git@gitlab.com:a/b/c.git")?.path == "a/b/c")
        check("no path tricks", CodeRepo.parse(remote: "https://github.com/../x") == nil)
    }

    private static func sparkle() {
        func item(_ v: String, _ extra: String = "") -> String { "<item><sparkle:shortVersionString>\(v)</sparkle:shortVersionString>\(extra)</item>" }
        let noon = Calendar.current.date(bySettingHour: 12, minute: 5, second: 0, of: Date())!
        check("last check today: the time", Age.stamp(noon, now: noon.addingTimeInterval(60)).contains(":"), Age.stamp(noon, now: noon))
        check("last check on another day: the date", !Age.stamp(noon, now: noon.addingTimeInterval(86_400)).contains(":"), Age.stamp(noon, now: noon.addingTimeInterval(86_400)))
        check("highest version", AppFeeds.sparkle(item("1.2") + item("1.10") + item("1.9"), installed: "1.0") == "1.10")
        check("needs a newer macOS", AppFeeds.sparkle(item("2.0", "<sparkle:minimumSystemVersion>99.0</sparkle:minimumSystemVersion>") + item("1.5", "<sparkle:minimumSystemVersion>11.0</sparkle:minimumSystemVersion>"), installed: "1.0") == "1.5")
        check("other systems", AppFeeds.sparkle(item("3.0", #"<enclosure sparkle:os="windows" />"#) + item("1.5", #"<enclosure sparkle:os="macos" />"#), installed: "1.0") == "1.5")
        check("commented out", AppFeeds.sparkle("<!-- \(item("9.0")) -->\n" + item("1.5"), installed: "1.0") == "1.5")
        check("comment markers", AppFeeds.withoutComments("a<!-- x -->b<!--y--><c><!-- open") == "ab<c><!-- open" && AppFeeds.withoutComments("<!-- a <!-- b -->c") == "c",
              AppFeeds.withoutComments("a<!-- x -->b<!--y--><c><!-- open"))
        check("no betas for stable users", AppFeeds.sparkle(item("2.0-beta.1") + item("1.5"), installed: "1.0") == "1.5")
        check("betas for beta users", AppFeeds.sparkle(item("2.0-beta.2") + item("1.5"), installed: "2.0-beta.1") == "2.0-beta.2")
        check("no 2.0b3 for stable users", AppFeeds.sparkle(item("2.0b3") + item("1.5"), installed: "1.0") == "1.5")
        check("2.0b3 for beta users", AppFeeds.sparkle(item("2.0b3") + item("1.5"), installed: "2.0b1") == "2.0b3")
        func only(_ v: String) -> String { "<item><enclosure sparkle:version=\"\(v)\" /></item>" }
        for (v, short, build, newer) in [("10639", "4.1.1", "10639", false), ("10700", "4.1.1", "10639", true), ("4.33.5.0172", "4.33.5", "4.33.5.0172", false),
                                         ("1.5.4", "1.5.3", "1.5.3", true), ("2.73.0", "2.73", "2.73.0", false)] {
            let got = AppFeeds.sparkle(only(v), installed: short, build: build)
            check("build number only: \(v) for \(short) (\(build))", got.map { Version.newer($0, than: short) } == newer, got ?? "nil")
        }
        check("negative index in a recipe", RecipeEngine.jsonPath(["a"], "-1") == nil && RecipeEngine.jsonPath(["a"], "0") == "a")
        check("unreachable host is a failure", CodeRepo(kind: .unknown, host: "127.0.0.1:1", path: "a/b").latest() == .failed)
        check("beta channel", AppFeeds.sparkle(item("2.0", "<sparkle:channel>beta</sparkle:channel>") + item("1.5"), installed: "1.0") == "1.5")
    }

    private static func gems() {
        check("gem name and version", MoreManagers.splitNameVersion("net-http-0.4.1").map { "\($0.0)|\($0.1)" } == "net-http|0.4.1")
    }

    private static func semver() {
        let newer = [("5.0.0", "5.0.0-next.1"), ("1.10.0", "1.9.9"), ("2.0.0-rc.1", "2.0.0-beta.11"), ("1.0.0-beta.11", "1.0.0-beta.2"),
                     ("0.16.1", "0.16.1-0.20250101000000-abcdefabcdef"), ("0.0.0-20250101000000-aaaaaaaaaaaa", "0.0.0-20240101000000-bbbbbbbbbbbb"),
                     ("2.0.0+incompatible", "1.9.0"), ("1.0.0-alpha.1", "1.0.0-alpha")]
        for (a, b) in newer {
            check("semver: \(a) is newer than \(b)", Version.semverNewer(a, than: b) && !Version.semverNewer(b, than: a))
        }
        check("semver: same version", !Version.semverNewer("1.2.3+45", than: "1.2.3") && !Version.semverNewer("1.2.3", than: "(devel)"))
        let two = Inventory.uniqued([Item(name: "A", source: .brewCask, key: "a", version: "1"), Item(name: "A", source: .brewCask, key: "a", version: "1")])
        check("two copies of one app have their own ids", two.map(\.id) == ["brewCask:a", "brewCask:a#1"], two.map(\.id))
    }

    /// 更新紀錄檔壞掉時：不能直接被空白的蓋掉
    @MainActor private static func history() {
        let dir = NSHomeDirectory() + "/Library/Application Support/Stackvane"
        try? "[{\"broken".write(toFile: dir + "/history.json", atomically: true, encoding: .utf8)
        UpdateHistory.shared.add(.init(date: Date(), name: "x", source: "y", from: "1", to: "2", ok: true))
        check("an unreadable history file is kept", (try? String(contentsOfFile: dir + "/history-damaged.json", encoding: .utf8)) == "[{\"broken")
        check("history works again", UpdateHistory.shared.entries.count == 1)
    }

    @MainActor private static func diagnose() {
        check("network failure", Runner.Failure.diagnose(["curl: (6) Could not resolve host: x"]) == .network)
        check("App Store error code is explained", Runner.Failure.diagnose(["Error Domain=ISErrorDomain Code=4 \"x\" UserInfo={NSLocalizedDescription=x}"]) == .appStore
              && Runner.Failure.diagnose(["Error: No downloads initiated for ADAM ID 1"]) == .appStore)
        let ws = [(1, 1, 0, 400.0), (2, 1, 0, 400), (3, 1, 25, 400), (4, 2, 0, 400), (5, 3, 0, 400), (6, 1, 0, 20)].map { PromptWatcher.Window(id: $0.0, pid: pid_t($0.1), layer: $0.2, width: $0.3, height: 200) }
        check("only new prompts from system helpers are raised", PromptWatcher.prompts(ws, seen: [1]) { [1: ("/System/Library/X/agent", false), 2: ("/System/Library/CoreServices/Finder", true), 3: ("/Applications/A.app/A", false)][$0] }.map(\.id) == [2])
        check("disk full", Runner.Failure.diagnose(["No space left on device"]) == .disk)
        check("App Management", Runner.Failure.diagnose(["mv: Operation not permitted"]) == .appManagement)
        check("a developer tool's permission error is not App Management",
              Runner.Failure.diagnose(["npm error EPERM: operation not permitted"], app: false) == .other("npm error EPERM: operation not permitted"))
        check("progress with two decimals", Runner.parse("12.34%").map { abs($0.0 - 0.174) < 0.001 } == true, Runner.parse("12.34%") as Any)
        check("download progress", Runner.parse("######  50.0%").map { abs($0.0 - 0.4) < 0.001 } == true)
    }

    private static func yaml() {
        let y = MiniYAML.parse("a: 1 # note\nlist:\n  - x: 'it''s'\n    y: 2\n  - x: b\n") as? [String: Any]
        let l = y?["list"] as? [[String: Any]]
        let r = CommunityRecipe(["id": "x", "check": ["type": "html", "url": "u"], "arch": ["arm64": "A", "x86_64": "I"]])
        #if arch(arm64)
        check("recipe for this chip", r?.arch == "A", r?.arch ?? "")
        #else
        check("recipe for this chip", r?.arch == "I", r?.arch ?? "")
        #endif
        check("YAML", y?["a"] as? String == "1" && l?.count == 2 && l?.first?["x"] as? String == "it's", y ?? [:])
    }

    // MARK: tools (fake brew, cargo, npm, gem)

    private static func tools() {
        let b = UpdateCheck.brew().0
        check("brew update found", b["brewFormula:jq"] == "2.0", b)
        check("pinned formula skipped", b["brewFormula:pinned-one"] == nil, b)
        check("pinned cask skipped", b["brewCask:pinned-app"] == nil, b)
        let fm = FileManager.default
        // Homebrew 一時讀不到：沿用上次的清單，套件不會消失
        let good = BrewInfo.load()?.casks.map(\.token) ?? []
        fm.createFile(atPath: NSHomeDirectory() + "/brew-info-broken", contents: nil)
        check("Homebrew list kept when it can't be read", !good.isEmpty && BrewInfo.load()?.casks.map(\.token) == good)
        try? fm.removeItem(atPath: NSHomeDirectory() + "/brew-info-broken")
        // App 換成新版後，不用重開 Stackvane 就要讀到新的版本
        let app = NSHomeDirectory() + "/Demo.app"
        func install(_ v: String) {
            try? fm.createDirectory(atPath: app + "/Contents", withIntermediateDirectories: true)
            (["CFBundleShortVersionString": v, "CFBundleIdentifier": "test.demo"] as NSDictionary).write(toFile: app + "/Contents/Info.plist", atomically: true)
        }
        install("1.0")
        let v1 = Inventory.appItem(app, brew: nil)?.version
        install("2.0")
        let v2 = Inventory.appItem(app, brew: nil)?.version
        check("an app's new version is read after it is updated", v1 == "1.0" && v2 == "2.0", [v1, v2])
        // 用 Homebrew 裝的 Stackvane：更新自己時不能交給 Homebrew（它會先關掉 Stackvane）
        let own = NSHomeDirectory() + "/Own.app"
        try? FileManager.default.createDirectory(atPath: own + "/Contents", withIntermediateDirectories: true)
        for (id, viaBrew) in [("local.stackvane", false), ("com.example.other", true)] {
            NSDictionary(dictionary: ["CFBundleIdentifier": id, "CFBundleShortVersionString": "1.0"]).write(toFile: own + "/Contents/Info.plist", atomically: true)
            var b = BrewInfo(); b.caskByPath[own] = .init(token: "own", name: "Own", desc: "", version: "1.0")
            let it = Inventory.appItem(own, brew: b)
            check("installed with Homebrew: \(id)", it?.source == .brewCask && (it?.update?.program == "brew") == viaBrew && (it.flatMap(BrewRemoval.item) != nil) == viaBrew && (it?.repo == nil) == viaBrew, it?.update?.program ?? "nil")
        }
        try? FileManager.default.removeItem(atPath: own)
        check("a folder that is gone is not an app", Inventory.appItem(app + "x", brew: nil) == nil)
        check("cask build number hidden", b["brewCask:alfred"] == "6.0.6", b)
        let c = Inventory.cargo()
        let git = c.first { $0.key == "from-git" }, reg = c.first { $0.key == "ripgrep" }
        check("cargo programs from Git can't be replaced", git != nil && git?.update == nil, c)
        let cu = UpdateCheck.cargo(c).0
        check("cargo checks crates.io only for its own", cu == ["cargo:ripgrep": "14.1.1"] && reg?.update != nil, cu)
        let n = UpdateCheck.npm()
        check("npm failure is reported", n.0.isEmpty && n.1 != nil, n)
        let g = MoreManagers.gems()
        check("gem platform suffix", g.first { $0.key == "nokogiri" }?.version == "1.16.0", g.map { "\($0.key) \($0.version)" })
        var old = Item(name: "nokogiri", source: .gem, key: "nokogiri", version: "1.16.0"); old.latest = "1.17.0"
        check("failed gem check keeps the known update", MoreManagers.gemOutdated([old]).0 == ["gem:nokogiri": "1.17.0"])
        let ru = UpdateCheck.rustup()
        check("rustup: updates available is not a failure", ru.0 == ["rustup:stable-aarch64-apple-darwin": "1.101.0"] && ru.1 == nil, ru)
        let nx = Dictionary(MoreManagers.nix().map { ($0.key, $0.version) }, uniquingKeysWith: { a, _ in a })
        check("nix versions", nx == ["glibc": "2.39-52", "curl": "8.5.0", "tool": "2024-01-05"], nx)
        check("a failed gem check is reported", MoreManagers.gemOutdated([]).1 != nil)
        // 從第三方 tap 裝的：brew outdated 給的是「me/tap/toolx」
        let f = BrewInfo.load()?.formulaItems.first
        check("tap formula update matches the installed one", f.map { b[$0.id] == "3.0" && $0.update?.args.last == "me/tap/toolx" } == true, f?.id ?? "")
        // 測試版比「最新正式版」新的時候不要建議降級
        let npmFile = NSHomeDirectory() + "/npm-version"
        try? "5.0.0-beta.1".write(toFile: npmFile, atomically: true, encoding: .utf8)
        check("npm: no downgrade from a pre-release", UpdateCheck.npm().0.isEmpty, UpdateCheck.npm().0)
        try? FileManager.default.removeItem(atPath: npmFile)
        let go = Inventory.goBinaries(), gu = UpdateCheck.goModules(go).0
        check("go: two programs from one module have their own ids", go.count == 3 && Set(go.map(\.id)).count == 3, go.map(\.id))
        check("go: only the older one has an update", go.filter { gu[$0.id] != nil }.map(\.name) == ["two"], gu)
        check("VS Code's own command is found", Shell.searchPath.contains("/Applications/Visual Studio Code.app/Contents/Resources/app/bin"))
        // 同一個執行緒連續執行很多指令：開著的檔案不能越積越多
        func openFiles() -> Int { (try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count) ?? 0 }
        let filesBefore = openFiles()
        for _ in 0..<40 { _ = Shell.run("/bin/echo", ["x"]); _ = Shell.stream("/bin/echo", ["x"], onStart: { _ in }, onLine: { _ in }) }
        check("commands don't leave files open", openFiles() - filesBefore < 60, openFiles() - filesBefore)
        check("only web addresses", Shell.run("curl", ["file:///etc/hosts"]).code == 3)
    }

    // MARK: shell

    private static func shell() {
        // 系統共用的佇列被占滿時，逾時也要準時
        let jam = DispatchSemaphore(value: 0)
        for _ in 0..<100 { DispatchQueue.global().async { _ = jam.wait(timeout: .now() + 30) } }
        let t0 = Date(), slow = Shell.run("/bin/sleep", ["20"], timeout: 1)
        for _ in 0..<100 { jam.signal() }
        check("a timeout fires while background work is busy", slow.timedOut && Date().timeIntervalSince(t0) < 10, Date().timeIntervalSince(t0))
        var t = Date()
        func secs() -> Double { defer { t = Date() }; return Date().timeIntervalSince(t) }
        let a = Shell.run("/bin/bash", ["-c", "sleep 12 & echo hi"], timeout: 60)
        let ta = secs()
        check("a leftover background process doesn't block", ta < 8 && a.out == "hi\n", ta)
        let b = Shell.run("/bin/bash", ["-c", "sleep 12; true"], timeout: 1)
        check("timeout", secs() < 8 && b.timedOut)
        // 裡外兩層都要同時進行，等待的時間不能加起來
        _ = secs()
        Shell.parallel(12, max: 12) { _ in Shell.parallel(8) { _ in Thread.sleep(forTimeInterval: 0.5) } }
        let nested = secs(); check("work inside a parallel check also runs in parallel", nested < 3, nested)
        // 保留給文件用的位址，永遠連不上
        _ = Shell.run("curl", ["-sSL", "-m", "20", "https://192.0.2.1/"], timeout: 30)
        let dead = secs(); check("a server that can't be reached is given up early", dead < 12, dead)
        // 伺服器接了連線卻不回應：時間到就放棄
        let deaf = Process(); deaf.executableURL = URL(fileURLWithPath: "/usr/bin/nc"); deaf.arguments = ["-l", "127.0.0.1", "18473"]
        let hold = Pipe(); deaf.standardInput = hold   // 沒有輸入的話 nc 會馬上結束
        try? deaf.run(); Thread.sleep(forTimeInterval: 0.5); _ = secs()
        let none = UpdateCheck.fetch(URLRequest(url: URL(string: "http://127.0.0.1:18473/")!), within: 2)
        let tn = secs(); deaf.terminate()
        check("a server that never answers is given up", none == nil && tn > 1.5 && tn < 6, tn)
        let c = Shell.run("/bin/bash", ["-c", "head -c 20000000 /dev/zero | tr '\\0' x; echo err >&2"], timeout: 60)
        let codes = (0..<20).map { _ in Shell.stream("/usr/bin/true", [], input: String(repeating: "x", count: 200_000), onStart: { _ in }, onLine: { _ in }) }
        check("a program that ignores its input is fine", codes.allSatisfy { $0 == 0 }, codes)
        check("large output is complete", c.out.utf8.count == 20_000_000 && c.err == "err\n", c.out.utf8.count)
    }

    // MARK: runner

    @MainActor private static func spin(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    @MainActor private static func wait(_ max: Double, _ done: () -> Bool) { let t = Date(); while !done(), Date().timeIntervalSince(t) < max { spin(0.1) } }

    @MainActor private static func runner() {
        // 取消過密碼之後又按解除安裝：要能再問一次
        var gone = Item(name: "G", source: .manual, key: "G", version: "1"); gone.action = .remove; gone.update = Command(program: "/usr/bin/true", args: [])
        Runner.shared.testDeclined = true
        Runner.shared.start([gone])
        check("uninstalling asks for the password again", !Runner.shared.testDeclined)
        wait(10) { !Runner.shared.running }
        Runner.shared.clear()
        // 計畫檔列出了使用者的檔案：做完或取消都要刪掉
        for cancel in [false, true] {
            guard let j = Uninstaller.job(for: gone, plan: .init(app: "/nope", bundleID: "x", brew: nil, leftovers: [])), let file = j.update?.args.last else { check("plan file", false); continue }
            var first = make("Slow", "3"); first.update = Command(program: "/bin/sleep", args: ["2"])
            var q = j; q.update = Command(program: "/usr/bin/true", args: ["--uninstall", file])
            let there = FileManager.default.fileExists(atPath: file)
            Runner.shared.start(cancel ? [first, q] : [q])
            if cancel { Runner.shared.cancel() }
            wait(10) { !Runner.shared.running }
            check("the plan file is deleted \(cancel ? "when cancelled" : "afterwards")", there && !FileManager.default.fileExists(atPath: file))
            Runner.shared.clear()
        }
        // 關掉解除安裝視窗後，不再留在記憶體裡量大小
        weak var closed: UninstallModel?
        autoreleasepool { let m = UninstallModel(item: gone, path: "/Applications/None.app"); closed = m; m.scan() }
        wait(10) { closed == nil }
        check("closing the uninstall window stops its work", closed == nil)
        func make(_ n: String, _ secs: String) -> Item {
            var i = Item(name: n, source: .brewCask, key: n, version: "1")
            i.latest = "2"; i.update = Command(program: "brew", args: ["upgrade", "x", secs]); return i
        }
        let r = Runner.shared
        r.start([make("A", "0")])
        wait(10) { r.job(for: "brewCask:A")?.status == .done }
        spin(0.5)
        check("clean-up is still running", r.running)
        r.start([make("B", "0")])
        wait(20) { !r.running }
        check("an update added during clean-up runs", !r.running && r.job(for: "brewCask:B")?.status == .done, r.jobs.map(\.status))
        r.clear()
        r.start([make("C", "4"), make("D", "0")])
        wait(5) { r.job(for: "brewCask:C")?.status == .running }
        spin(1)
        r.cancel()
        wait(20) { !r.running }
        check("finished just as Stop was pressed: done", r.job(for: "brewCask:C")?.status == .done, r.jobs.map(\.status))
        check("still queued when Stop was pressed: cancelled", r.job(for: "brewCask:D")?.status == .cancelled)
        check("cancelled items don't count as updated", r.updatedCount == 1 && r.cancelledCount == 1 && r.failedCount == 0
              && r.summary == L("Finished: %@ updated, %@ failed", 1, 0) + " · \(L("Cancelled")) 1", r.summary)
        // 做完的結果過時了，就要讓更新按鈕回來
        var newer = make("C", "0"); newer.latest = "3"
        check("an updated item shows its result", r.shownJob(for: make("C", "0"))?.status == .done)
        check("a newer version afterwards can be updated", r.shownJob(for: newer) == nil)
        check("a cancelled item can be updated again", r.job(for: "brewCask:D")?.status == .cancelled && r.shownJob(for: make("D", "0")) == nil)
        // 程序才剛要啟動就按停止：也要真的停下來
        var stopped = false
        let watch = r.$jobs.sink { jobs in
            guard !stopped, jobs.contains(where: { $0.id == "brewCask:E" && $0.status == .running }) else { return }
            stopped = true
            DispatchQueue.main.async { r.cancel() }
        }
        r.start([make("E", "8")])
        wait(5) { stopped }
        watch.cancel()
        let t = Date()
        wait(12) { r.job(for: "brewCask:E")?.status.finished == true }
        check("Stop right as it starts: stops", Date().timeIntervalSince(t) < 4, Date().timeIntervalSince(t))
        wait(20) { !r.running }
        // 密碼視窗按了取消，之後自己又加了要密碼的項目：要再問一次，不能直接失敗
        func sudo(_ n: String) -> Item { var i = make(n, "0"); i.update = Command(program: "brew", args: ["list"], sudo: true); return i }
        _ = NSApplication.shared
        var asked = 0
        let press = Timer(timeInterval: 0.3, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard let v = NSApp.modalWindow?.contentView else { return }
                func buttons(_ v: NSView) -> [NSButton] { v.subviews.flatMap { ($0 as? NSButton).map { [$0] } ?? buttons($0) } }
                guard let b = buttons(v).first(where: { $0.title == L("Cancel") }) else { NSApp.abortModal(); return }
                asked += 1
                b.performClick(nil)
            }
        }
        RunLoop.main.add(press, forMode: .common)
        r.start([sudo("F"), sudo("G"), make("H", "5")])
        wait(10) { r.job(for: "brewCask:H")?.status == .running }
        check("password cancelled: asked once for the round", asked == 1, asked)
        r.start([sudo("I")])
        wait(12) { r.job(for: "brewCask:I")?.status.finished == true }
        check("added after cancelling: asked again", asked == 2, asked)
        wait(20) { !r.running }
        // 要密碼的項目：「請稍後再試」不是密碼錯，下一個不用再問；按停止要用管理員權限才停得下來
        func root(_ n: String, _ args: [String]) -> Item { var i = make(n, "0"); i.update = Command(program: "brew", args: args, sudo: true); return i }
        asked = 0
        r.start([root("J", ["upgrade", "busy"]), root("K", ["upgrade", "x", "90"])])
        r.testPassword("pw")
        wait(10) { r.job(for: "brewCask:K")?.status == .running || asked > 0 }
        check("\"try again later\" isn't a wrong password", asked == 0 && r.job(for: "brewCask:J")?.status != .done, asked)
        spin(1)
        // 系統共用的佇列被背景工作占滿時（例如正在下載食譜），停止也要馬上有反應
        let jam = DispatchSemaphore(value: 0), jammed = 100
        for _ in 0..<jammed { DispatchQueue.global().async { _ = jam.wait(timeout: .now() + 60) } }
        spin(0.5)
        r.cancel()
        let t2 = Date()
        wait(45) { r.job(for: "brewCask:K")?.status.finished == true }   // 平常 2 秒；沒停成的話要 90 秒才會結束。CI 的機器有時會停頓十幾秒
        let sudoLog = (try? String(contentsOfFile: NSHomeDirectory() + "/sudo.log", encoding: .utf8)) ?? ""
        for _ in 0..<jammed { jam.signal() }
        check("Stop reaches an update that runs as administrator", sudoLog.contains("pw /bin/kill -TERM") && Date().timeIntervalSince(t2) < 45, "\(Date().timeIntervalSince(t2)) \(sudoLog)")
        wait(20) { !r.running }
        installAndRemove(r)
        check("which line starts replacing an app", Runner.startsReplacing("==> Upgrading 1password") && !Runner.startsReplacing("==> Upgrading 1 outdated package:")
              && !Runner.startsReplacing("==> Fetching downloads for: alfred") && !Runner.startsReplacing("==> Downloading https://x.y/z"))
        check("sudo's own words mean a wrong password", Runner.isWrongPassword("Sorry, try again.") && Runner.isWrongPassword("sudo: 1 incorrect password attempt") && !Runner.isWrongPassword("Please try again later"))
        // Homebrew 已經把舊的 App 移走、正在裝新的：這時停掉不會還原，App 會不見，所以讓它裝完
        var inst = make("L", "0"); inst.update = Command(program: "brew", args: ["upgrade", "install", "3"])
        r.start([inst, make("M", "0")])
        wait(5) { r.job(for: "brewCask:L")?.lines.isEmpty == false }
        spin(0.5)
        r.cancel()
        wait(20) { !r.running }
        check("Stop while an app is being replaced: finishes that app first", r.job(for: "brewCask:L")?.status == .done
              && r.job(for: "brewCask:M")?.status == .cancelled && !FileManager.default.fileExists(atPath: NSHomeDirectory() + "/app-lost"), r.jobs.map(\.status))
        press.invalidate()
        // 自製 App 也一樣：開始換掉之後按停止，要讓它換完
        var own = Item(name: "N", source: .selfMade, key: "N", version: "1"); own.latest = "2"
        own.update = Command(program: "/bin/bash", args: ["-c", "trap 'exit 143' TERM; echo Installing…; sleep 2 & wait $!"])
        r.start([own])
        wait(5) { r.job(for: own.id)?.lines.isEmpty == false }
        r.cancel()
        wait(20) { !r.running }
        check("Stop while a self-made app is being replaced: finishes it", r.job(for: own.id)?.status == .done, r.jobs.map(\.status))
    }

    /// 對照資料過期：只下載一次，之後一天內不再下載；內容沒變或存不進去時不要求重新檢查
    private static func caskDownload() {
        let fm = FileManager.default, web = NSHomeDirectory() + "/web"
        func page(_ version: String) {
            let list = (0...1001).map { ["token": "demo\($0)", "version": version, "artifacts": [["app": ["Demo\($0).app"]]]] as [String: Any] }
            try? JSONSerialization.data(withJSONObject: list).write(to: URL(fileURLWithPath: web + "/https___formulae.brew.sh_api_cask.json"))
        }
        func age() { try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -90_000)], ofItemAtPath: CaskIndex.indexURL.path) }
        func downloads() -> Int {
            ((try? String(contentsOfFile: web + "/requests.log", encoding: .utf8)) ?? "").components(separatedBy: "api/cask.json").count - 1
        }
        // App 開著時資料剛好滿一天（在背景執行緒檢查，跟 App 一樣）
        func inBackground() -> Bool { DispatchQueue.global().sync { var r = false; let t = Thread { r = CaskIndex.refreshIfNeeded(); done.signal() }; t.start(); done.wait(); return r } }
        let done = DispatchSemaphore(value: 0)
        page("0.9")
        try? fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -86_398)], ofItemAtPath: CaskIndex.indexURL.path)
        let before = downloads()
        check("cask data just under a day old is kept", !inBackground())
        Thread.sleep(forTimeInterval: 3)
        check("cask data is downloaded once it is a day old", inBackground())
        for _ in 0..<3 { _ = inBackground() }
        check("data that turns a day old is downloaded only once", downloads() == before + 1, downloads() - before)
        page("1.0"); age()
        let start = downloads()
        check("old cask data is downloaded", CaskIndex.refreshIfNeeded())
        check("fresh cask data is not downloaded again", !CaskIndex.refreshIfNeeded() && downloads() == start + 1, downloads() - start)
        age()
        check("unchanged cask data needs no new check", !CaskIndex.refreshIfNeeded() && downloads() == start + 2, downloads() - start)
        page("2.0"); age()
        let folder = CaskIndex.indexURL.deletingLastPathComponent().path
        try? fm.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
        check("cask data that can't be saved needs no new check", !CaskIndex.refreshIfNeeded())
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder)
        check("new cask data is used", CaskIndex.refreshIfNeeded())
    }

    /// 開久了才會出現的情況：結果放太久、重新開機、時鐘被往回調
    private static func clocks() {
        let now = Date(), boot = now.addingTimeInterval(-86_400)
        func reuse(_ names: [String], _ minutes: Double, boot b: Date? = nil) -> Bool {
            MacOSUpdateCache.reusable(names, checkedAt: now.addingTimeInterval(-minutes * 60), boot: b ?? boot)
        }
        check("no macOS updates: the result is kept for 3 hours", reuse([], 170) && !reuse([], 190))
        check("a macOS update is checked again soon, it may be installed by now", reuse(["macOS 27.1"], 5) && !reuse(["macOS 27.1"], 30))
        check("a result from before the restart is not used", !reuse([], 60, boot: now.addingTimeInterval(-600)))
        check("a result from the future is not used", !reuse([], -120))
        check("the restart time is known", MacOSUpdateCache.bootTime.map { $0 < now && $0 > Date(timeIntervalSince1970: 1_600_000_000) } ?? false)
        check("due after the interval", Age.due(now.addingTimeInterval(-3601), 3600) && !Age.due(now.addingTimeInterval(-3000), 3600))
        check("due when the clock was set back", Age.due(now.addingTimeInterval(86_400 * 3), 3600))
        check("a few seconds of clock drift is fine", !Age.due(now.addingTimeInterval(5), 3600))
    }

    // MARK: recheck

    /// 檢查到一半時項目剛好更新完：舊的檢查結果不能蓋到新版本上，也要再檢查一次
    /// 在設定換語言、隱藏正在看的來源；權限精靈改過的開關，設定要跟著變
    @MainActor private static func settings() {
        _ = NSApplication.shared
        let d = UserDefaults.standard, s = Store.shared
        d.set("en", forKey: "language"); Localization.apply()
        let app = AppDelegate()
        func system() -> String { s.items.first { $0.source == .macOS }?.detail ?? "" }
        s.refresh(checkUpdates: false)
        wait(30) { !s.loading && !s.items.isEmpty }
        let english = system()
        check("list notes start in English", english.hasPrefix("System updates"), english)
        d.set("zh-Hant", forKey: "language")
        app.prefsChanged()
        wait(30) { !s.loading }
        check("changing the language changes the notes in the list", system() != english && system() == L("System updates are installed in System Settings › General › Software Update"), system())
        check("the menu uses the new language", NSApp.mainMenu?.items.dropFirst().first?.submenu?.title == L("Edit") && L("Edit") != "Edit")
        // 正在讀清單時換語言：讀完後也要是新的語言
        s.refresh(checkUpdates: false)
        d.set("ja", forKey: "language")
        app.prefsChanged()
        var n = 0
        wait(40) { n = s.loading ? 0 : n + 1; return n > 10 }
        check("changing the language while the list loads", system() == L("System updates are installed in System Settings › General › Software Update"), system())
        app.viewState.filter = .source(.npm)
        d.set("npm", forKey: "hiddenSources")
        app.prefsChanged()
        check("hiding the source being viewed goes back to all", app.viewState.filter == .all && !app.viewState.items().isEmpty)
        app.viewState.filter = .source(.macOS)
        app.prefsChanged()
        check("other sources stay selected", app.viewState.filter == .source(.macOS))
        picking(app.viewState)
        // 在權限精靈按了「允許」：設定裡的通知開關也要是開的
        let m = SettingsModel()
        check("notifications start off", !m.notify)
        d.set(true, forKey: "notifyNewUpdates")
        m.reload()
        check("a switch turned on in the permissions window shows as on in Settings", m.notify)
    }

    @MainActor private static func picking(_ v: ViewState) {
        let s = Store.shared
        func item(_ n: String, _ latest: String?, _ can: Bool = true) -> Item {
            var i = Item(name: n, source: .brewFormula, key: n, version: "1.0"); i.latest = latest
            if can { i.update = Command(program: "brew", args: ["upgrade", n]) }
            return i
        }
        s.setItemsForTesting([item("a", "2.0"), item("b", "2.0"), item("c", nil), item("d", "2.0", false), item("e", "2.0")])
        // 點欄位標題排序
        for o in [SortOrder.name, .source, .version, .vendor, .updatesFirst] {
            if v.sort == o { v.sort = .vendor }
            v.sortBy(o); let up = v.items(), upOK = v.sort == o && !v.descending
            v.sortBy(o); let down = v.items()
            check("clicking \(o) sorts up, then down", upOK && v.descending && up.count == down.count && Set(up.map(\.id)) == Set(down.map(\.id)))
            if o == .name { check("names are reversed", up.map(\.sortName) == down.map(\.sortName).reversed() && up.map(\.sortName) == up.map(\.sortName).sorted()) }
        }
        v.sortBy(.name); check("another column starts ascending", v.sort == .name && !v.descending)
        v.filter = .all; v.sort = .name; v.selected = nil
        let ids = ["a", "b", "c", "d", "e"].map { "brewFormula:" + $0 }
        v.click(ids[0]); check("one click selects one", v.picks == [ids[0]] && v.pickedUpdates.isEmpty)
        v.click(ids[1], command: true); check("⌘-click adds", v.picks == Set(ids[0...1]) && v.pickedUpdates.map(\.name) == ["a", "b"])
        v.click(ids[1], command: true); check("⌘-click again removes", v.picks == [ids[0]] && v.pickedUpdates.isEmpty && v.selected == ids[0], v.picks)
        v.click(ids[0], command: true); check("⌘-click on the last one clears", v.picks.isEmpty && v.selected == nil)
        v.click(ids[3]); v.click(ids[0], shift: true)
        check("⇧-click selects a range, only updatable ones are updated", v.picks == Set(ids[0...3]) && v.pickedUpdates.map(\.name) == ["a", "b"], v.picks)
        v.click(ids[4], shift: true); check("⇧-click again measures from the first row", v.picks == Set(ids[3...4]), v.picks)
        v.move(-1); check("arrow keys go back to one", v.picks.count == 1)
        v.click(ids[0]); v.click(ids[1], command: true); v.search = "a"; check("searching clears the selection", v.picks.isEmpty); v.search = ""

        func shown(_ n: String) -> Item { s.visibleItems.first { $0.name == n }! }
        Skips.skipAll(shown("a"))
        check("never show updates: hidden and not counted", !shown("a").hasUpdate && shown("a").neverUpdates && !s.updatable.contains { $0.name == "a" })
        s.setItemsForTesting(s.items.map { var i = $0; if i.name == "a" { i.latest = "3.0" }; return i })
        check("never show updates: newer versions stay hidden too", !shown("a").hasUpdate && shown("a").skippedVersion == "3.0")
        Skips.skip(shown("b"))
        s.setItemsForTesting(s.items.map { var i = $0; if i.name == "b" { i.latest = "3.0" }; return i })
        check("skipping one version still shows the next", shown("b").latest == "3.0" && !shown("b").neverUpdates)
        Skips.unskip(ids[0]); check("stop skipping brings updates back", shown("a").latest == "3.0")
    }

    @MainActor private static func recheck() {
        let file = NSHomeDirectory() + "/npm-version"
        try? "1.0".write(toFile: file, atomically: true, encoding: .utf8)
        let s = Store.shared
        func demo() -> Item? { s.items.first { $0.id == "npm:demo" } }
        // 先把對照資料同步完：測試途中才下載好的話，App 會正常地多查一次，看起來像停不下來
        _ = Inventory.syncData()
        s.refresh(checkUpdates: true)
        wait(30) { s.checking }
        spin(0.5)
        try? "2.0".write(toFile: file, atomically: true, encoding: .utf8)
        s.refresh(checkUpdates: true)
        wait(30) { demo()?.version == "2.0" }
        check("the old check is still running", s.checking)
        var wrong = false, idle = 0
        wait(50) {
            if demo()?.version == "2.0", demo()?.hasUpdate == true { wrong = true }
            idle = s.checking || s.loading ? 0 : idle + 1
            return idle > 10
        }
        check("a finished update is never offered again", !wrong && demo()?.hasUpdate == false, demo()?.latest ?? "")
        // 重新讀清單的途中，檢查剛好有了結果：讀完後結果不能不見（不然會誤亮綠燈）
        s.refresh(checkUpdates: false)
        check("the list is being read", s.loading)
        s.setItemsForTesting(s.items.map { var i = $0; if i.id == "npm:demo" { i.latest = "9.0" }; return i })
        wait(30) { !s.loading }
        check("a result that arrives while the list is read is kept", demo()?.latest == "9.0", demo()?.latest ?? "nil")
        let first = s.lastChecked
        // 讀取清單時又要求檢查：不能不見
        s.refresh(checkUpdates: false)
        s.refresh(checkUpdates: true)
        wait(40) { s.lastChecked != first }
        check("a check asked for while the list loads still happens", s.lastChecked != first)
        func settle() { var n = 0; wait(50) { n = s.checking || s.loading ? 0 : n + 1; return n > 10 } }
        settle()
        // 檢查途中項目換了版本（例如自己在終端機更新）：這次的結果不適用，要再查一次，不能當成已是最新
        s.checkForUpdates()
        s.setItemsForTesting(s.items.map { var i = $0; if i.id == "npm:demo" { i.version = "1.5"; i.latest = nil }; return i })
        let before = s.lastChecked
        wait(40) { s.lastChecked != before }
        let once = s.lastChecked
        wait(60) { s.lastChecked != once }
        check("an item that changed during the check is checked again", s.lastChecked != once)
        settle()
        // 檢查到一半斷網：連上後要自己補查（拿掉 npm-version 後，假的 npm 會說連不上）
        try? FileManager.default.removeItem(atPath: file)
        s.checkForUpdates()
        s.networkChanged(false)
        wait(40) { !s.checking }
        check("network lost during a check: waits for it", s.failedSources.contains(.npm) && s.waitingForNetwork, s.failedSources)
        let lost = s.lastChecked
        s.networkChanged(true)
        wait(30) { s.lastChecked != lost }
        check("network back: checks again by itself", s.lastChecked != lost)
        settle()
        // 檢查途中斷了一下又連上：也要補查，而且只補一次
        s.checkForUpdates()
        s.networkChanged(false); s.networkChanged(true)
        let blip = s.lastChecked
        wait(40) { s.lastChecked != blip }
        let after = s.lastChecked
        wait(60) { s.lastChecked != after }
        check("network dropped briefly during a check: checks again", s.lastChecked != after)
        settle()
        let settled = s.lastChecked
        spin(3)
        check("and then stops", s.lastChecked == settled && !s.checking && !s.loading)
        // 兩個項目 id 相同、版本不同：不能因此重查不停
        s.setItemsForTesting(s.items + ["1", "2"].map { Item(name: "Twin", source: .npm, key: "twin", version: $0) })
        s.checkForUpdates()
        wait(40) { !s.checking }
        check("two entries with the same id don't cause another check", !s.checking && !s.loading)
    }

    // MARK: uninstall

    @MainActor private static func uninstall() {
        typealias U = Uninstaller
        let fm = FileManager.default, top = NSHomeDirectory() + "/un"
        var p = U.Places(); p.home = top + "/home"; p.root = top + "/root"; p.temp = [top + "/tmp"]
        func put(_ path: String, _ text: String = "x") {
            try? fm.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            fm.createFile(atPath: path, contents: Data(text.utf8))
        }
        func app(_ name: String, _ id: String, exe: String = "run", nested: [(String, String)] = []) -> String {
            let a = top + "/root/Applications/\(name).app"
            func info(_ dir: String, _ d: [String: String]) {
                try? fm.createDirectory(atPath: dir + "/Contents", withIntermediateDirectories: true)
                NSDictionary(dictionary: d).write(toFile: dir + "/Contents/Info.plist", atomically: true)
            }
            info(a, ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": exe])
            for (sub, nid) in nested { info(a + "/Contents/" + sub, ["CFBundleIdentifier": nid]) }
            return a
        }
        let L = p.library, S = p.systemLibrary
        let photo = app("Photon", "com.acme.photon", exe: "PhotonX", nested: [("Library/LoginItems/Agent.app", "com.acme.agent"), ("Frameworks/Updater.app", "org.sparkle-project.Sparkle.Updater"),
                                                                               ("Frameworks/Kit.app", "net.other.kit"), ("XPCServices/Sound.xpc", "PHOTON.SoundService"), ("XPCServices/Net.xpc", "vendor.net.service")])
        let pro = app("Photon Pro", "com.acme.photon.pro", nested: [("XPCServices/Net.xpc", "vendor.net.service")]), other = app("Electron", "io.else.app")
        let own = ["\(L)/Application Support/com.acme.photon/a", "\(L)/Application Support/Photon/data", "\(L)/Application Support/Acme/Photon/x", "\(L)/Preferences/com.acme.photon.plist",
                   "\(L)/Preferences/ByHost/com.acme.photon.AAAA.plist", "\(L)/Preferences/com.acme.agent.plist", "\(L)/Saved Application State/com.acme.photon.savedState/s",
                   "\(L)/Containers/com.acme.photon/Data/d", "\(L)/Group Containers/ABCDE12345.com.acme.photon/g", "\(L)/HTTPStorages/com.acme.photon.binarycookies",
                   "\(L)/Logs/DiagnosticReports/PhotonX-2026-01-02.ips", "\(S)/PrivilegedHelperTools/com.acme.photon.helper", "\(S)/Logs/DiagnosticReports/PhotonX_2026-01-02-1200_mac.diag", "\(p.temp[0])/com.acme.photon/c",
                   "\(p.temp[0])/com.apple.WebKit.GPU+com.acme.photon/c", "\(L)/Caches/Zapped One/z", "\(p.home)/.photonrc", "\(L)/Containers/PHOTON.SoundService/d"]
        let keep = ["\(L)/Preferences/com.acme.photonic.plist", "\(L)/Preferences/com.acme.photon.pro.plist", "\(L)/Application Support/Photon Pro/x", "\(L)/Preferences/net.other.kit.plist",
                    "\(L)/Preferences/org.sparkle-project.Sparkle.Updater.plist", "\(L)/Preferences/com.apple.photon.plist", "\(p.home)/Documents/Photon/paper.txt", "\(L)/Keychains/com.acme.photon",
                    "\(L)/Mobile Documents/com.acme.photon/x", "\(L)/Logs/DiagnosticReports/PhotonXY-2026.ips", "\(p.home)/.ssh/id", "\(L)/Containers/vendor.net.service/d", "\(L)/Containers/PHOTON.SoundService2/d", "\(L)/Preferences/PHOTON.SoundService.plist"]
        for f in own + keep { put(f) }
        put("\(L)/LaunchAgents/odd-name.plist", "")
        NSDictionary(dictionary: ["Label": "odd", "ProgramArguments": [photo + "/Contents/MacOS/PhotonX"]]).write(toFile: "\(L)/LaunchAgents/odd-name.plist", atomically: true)
        put("\(p.home)/.config/photon/c"); put("\(L)/Application Support/Shared Stuff/s")
        try? fm.createSymbolicLink(atPath: "\(L)/Application Support/Link", withDestinationPath: "\(p.home)/Documents")

        let t = U.trace(photo)!
        check("uninstall: ids of the app and its login item only", t.ids == ["com.acme.photon", "com.acme.agent"], t.ids)
        check("uninstall: generic names are not used", U.trace(other)!.names == ["run"], U.trace(other)!.names)
        let zap = ["~/Library/Caches/Zapped*", "~/.photonrc", "~/Documents/Photon", "~/Library", "~/Library/Preferences", "~/Library/Application Support/", "~/.ssh", "/", "~", "/Applications", "~/Library/Application Support/../../Documents/Photon",
                   "~/Library/Application Support/Link/Photon", "/Library/Preferences", "/System/Library/Fonts", "~/Library/Application Support/Photon Pro", "~/Library/Keychains/com.acme.photon"]
        let found = U.find(t, others: [U.trace(pro)!, U.trace(other)!], zap: zap, places: p)
        let mine = found.filter { $0.reason == .own }.map(\.path)
        for f in own { check("uninstall: finds \((f as NSString).lastPathComponent)", mine.contains { f == $0 || f.hasPrefix($0 + "/") }, f) }
        for f in keep { check("uninstall: leaves \((f as NSString).lastPathComponent)", !mine.contains { f == $0 || f.hasPrefix($0 + "/") || $0.hasPrefix(f + "/") }, f) }
        check("uninstall: finds a launch agent by what it runs", mine.contains("\(L)/LaunchAgents/odd-name.plist"))
        check("uninstall: the same name in .config is not selected", found.contains { $0.path == "\(p.home)/.config/photon" && $0.reason == .maybe })
        check("uninstall: another app's folder on the cleanup list is not selected", found.contains { $0.path.hasSuffix("/Photon Pro") && $0.reason == .shared })
        check("uninstall: nothing outside the allowed places", found.allSatisfy { U.allowed($0.path, p) && U.staysInside($0.path, p) })
        // 公司資料夾、共用資料夾、指令捷徑
        let gem = app("Globex Gem", "com.globex.gem"), ruby = app("Ruby Tool", "com.globex.ruby"), solo = app("Initech", "com.initech.suite"), sib = app("Printer", "com.initech.printer")
        for f in ["\(L)/Application Support/Globex/Gem/a", "\(L)/Application Support/Globex/Ruby Tool/a", "\(L)/Caches/Globex/Gem/a", "\(L)/Application Support/globex-gem/a", "\(L)/Application Support/Initech/Printer/a",
                  "\(L)/Logs/Initech/a", "\(p.root)/usr/local/bin/real"] { put(f) }
        try? fm.createDirectory(atPath: p.home + "/.local/bin", withIntermediateDirectories: true)
        try? fm.createSymbolicLink(atPath: p.root + "/usr/local/bin/gem-cli", withDestinationPath: gem + "/Contents/MacOS/run")
        try? fm.createSymbolicLink(atPath: p.home + "/.local/bin/other-cli", withDestinationPath: ruby + "/Contents/MacOS/run")
        NSDictionary(dictionary: ["Label": "x", "Program": "\(L)/Application Support/globex-gem/a"]).write(toFile: "\(L)/LaunchAgents/zz.plist", atomically: true)
        let g = U.find(U.trace(gem)!, others: [U.trace(ruby)!], zap: ["~/Library/Caches/*", "~/Library/Application Support/*/"], places: p)
        let gown = Set(g.filter { $0.reason == .own }.map(\.path))
        check("uninstall: company folders", gown == ["\(L)/Application Support/Globex/Gem", "\(L)/Caches/Globex", "\(L)/Application Support/globex-gem", "\(p.root)/usr/local/bin/gem-cli", "\(L)/LaunchAgents/zz.plist"], g)
        let i = U.find(U.trace(solo)!, others: [U.trace(sib)!], zap: [], places: p)
        check("uninstall: a company folder named like the app is not selected", i.count == 2 && i.allSatisfy { $0.reason == .shared }, i)
        var grouped = U.trace(other)!; grouped.groups = ["abcde12345.com.acme.photon"]
        check("uninstall: a shared folder another app declares is not selected", U.find(t, others: [grouped], zap: [], places: p).first { $0.path.hasSuffix("/ABCDE12345.com.acme.photon") }?.reason == .shared)
        for bad in ["\(L)/keychains/a", "\(L)/Application Support/com.apple.TCC/TCC.db", "\(L)/Application Support/Dock", "\(L)/Application Support/Dock/desktoppicture.db", "\(S)/Logs/DiagnosticReports", "\(L)/PREFERENCES", "\(L)/Preferences/ByHost/com.apple.a.plist", "\(S)/Application Support/com.apple.TCC/TCC.db",
                    "\(p.root)/usr/local/bin/real", "\(L)/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.FavoriteItems.sfl3"] {
            check("uninstall: never allowed \(bad.dropFirst(top.count))", !U.allowed(bad, p))
        }
        // 還裝著同名的命令列工具：同名的資料夾不預先勾選，用識別碼認的不受影響
        let cli = U.toolTrace([Item(name: "photon", source: .brewFormula, key: "me/tap/photon@2", version: "1")])
        let both = U.find(t, others: [cli], zap: ["~/Library/Application Support/Photon"], places: p)
        check("uninstall: a tool with the same name keeps its folder unselected", cli.names == ["photon"] && both.first { $0.path == "\(L)/Application Support/Photon" }?.reason == .shared
              && both.first { $0.path == "\(L)/Preferences/com.acme.photon.plist" }?.reason == .own, both.filter { $0.reason == .shared })
        // 電腦上還有另一份同樣的 App：全部都算共用
        check("uninstall: a second copy keeps everything unselected", U.find(t, others: [t], zap: [], places: p).allSatisfy { $0.reason != .own || $0.path.hasSuffix("odd-name.plist") })
        check("uninstall: cleanup list from Homebrew", U.zapPaths(json: #"{"casks":[{"artifacts":[{"app":["A.app"]},{"zap":[{"trash":["~/a","~/b"],"rmdir":"~/c"},{"delete":"~/d"}]}]}]}"#) == ["~/a", "~/b", "~/d"])

        // 執行
        var calls: [String] = [], brewCode: Int32 = 0, stuck = Set<String>(), quits = true
        var tools = U.Tools()
        tools.places = p
        tools.quit = { _ in quits }
        tools.trash = { f in
            if stuck.contains(f) { return (nil, "Operation not permitted") }
            try? fm.createDirectory(atPath: p.home + "/.Trash", withIntermediateDirectories: true)
            let to = p.home + "/.Trash/" + UUID().uuidString
            do { try fm.moveItem(atPath: f, toPath: to); return (to, nil) } catch { return (nil, "\(error)") }
        }
        tools.run = { prog, args in
            calls.append(([(prog as NSString).lastPathComponent] + args).joined(separator: " "))
            if prog == "brew", brewCode == 0 { try? fm.removeItem(atPath: photo) }
            if args.dropFirst().first == "/bin/mv" { try? fm.moveItem(atPath: args[args.count - 2], toPath: args[args.count - 1]) }
            return prog == "brew" ? brewCode : 0
        }
        var saved: [U.Removal] = []
        tools.save = { saved.append($0); return U.save($0, in: top + "/records") }
        var plan = U.Plan(app: photo, bundleID: "com.acme.photon", brew: ["uninstall", "--cask", "photon"], leftovers: mine)
        quits = false
        check("uninstall: an app that stays open is left alone", U.perform(plan, tools) == 1 && calls.isEmpty && mine.allSatisfy(U.exists))
        quits = true; brewCode = 1
        check("uninstall: when Homebrew fails, the other files are kept", U.perform(plan, tools) == 1 && fm.fileExists(atPath: photo) && mine.allSatisfy(U.exists))
        check("uninstall: when Homebrew fails, background items keep running", !calls.contains { $0.contains("bootout") }, calls)
        brewCode = 0
        let helper = "\(S)/PrivilegedHelperTools/com.acme.photon.helper", box = "\(L)/Containers/com.acme.photon"
        stuck = [helper, box]
        plan.leftovers.append("\(p.home)/Documents/Photon")     // 就算計畫裡有，也不碰
        check("uninstall: reports files it could not move", U.perform(plan, tools) == 1 && U.exists(box) && !fm.fileExists(atPath: photo))
        check("uninstall: system files are moved as administrator", !U.exists(helper) && calls.contains { $0.hasPrefix("sudo -A /bin/mv") })
        check("uninstall: files in the home folder never use administrator rights", !calls.contains { $0.contains("/bin/mv") && $0.contains(box) })
        check("uninstall: launch agents are stopped", calls.contains { $0.hasPrefix("launchctl bootout gui/") && $0.hasSuffix("odd-name.plist") })
        check("uninstall: documents are never touched", keep.allSatisfy(U.exists))
        stuck = []; plan.brew = nil; plan.leftovers = [box]
        check("uninstall: trying again finishes the rest", U.perform(plan, tools) == 0 && !U.exists(box))
        putBackAndKeep(p, tools, photo, solo, { saved }, put)
        check("uninstall: refuses system apps", U.perform(.init(app: "/System/Applications/Mail.app", bundleID: "", brew: nil, leftovers: []), tools) == 1)

        // 檔案很多時：計畫寫進檔案，找和整理都不能變慢
        for i in 0..<3000 { fm.createFile(atPath: "\(L)/Preferences/com.acme.photon.t\(i).plist", contents: nil) }
        // 量這個執行緒真正用掉的 CPU 時間：CI 的機器很忙時，等待排隊的時間不算
        let t0 = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID), many = U.find(t, others: [], zap: [], places: p)
        let spent = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - t0) / 1e9
        check("uninstall: thousands of files are found quickly", many.count > 3000 && spent < 5, "\(many.count) \(spent)")
        let big = U.Plan(app: photo, bundleID: "com.acme.photon", brew: nil, leftovers: many.map(\.path))
        var it = Item(name: "Photon", source: .manual, key: "k", version: "1"); it.path = photo
        let cmd = U.job(for: it, plan: big)?.update
        check("uninstall: the plan is passed as a file", (cmd?.args.joined().count ?? 9999) < 400 && cmd.flatMap { fm.contents(atPath: $0.args[1]) }.flatMap { try? JSONDecoder().decode(U.Plan.self, from: $0) } == big)
        if let f = cmd?.args.last { try? fm.removeItem(atPath: f) }

        // 哪些項目可以解除安裝
        func item(_ s: Source, _ path: String?, _ c: Command? = nil, key: String = "k") -> Item { var i = Item(name: "n", source: s, key: key, version: "1"); i.path = path; i.update = c; return i }
        check("uninstall: apps", U.canUninstall(item(.manual, "/Applications/A.app")) && U.canUninstall(item(.appStore, "/Applications/A.app")) && !U.canUninstall(item(.apple, "/System/Applications/Mail.app"))
              && !U.canUninstall(item(.setapp, "/Applications/Setapp/A.app")) && !U.canUninstall(item(.manual, Bundle.main.bundlePath)) && !U.canUninstall(item(.macOS, nil)))
        for (c, want) in [(Command(program: "npm", args: ["install", "-g", "@a/b@latest"]), "npm uninstall -g @a/b"), (Command(program: "uv", args: ["tool", "upgrade", "ruff"]), "uv tool uninstall ruff"),
                          (Command(program: "pipx", args: ["upgrade", "x"]), "pipx uninstall x"), (Command(program: "cargo", args: ["install", "x"]), "cargo uninstall x"),
                          (Command(program: "code", args: ["--install-extension", "a.b", "--force"]), "code --uninstall-extension a.b")] {
            let r = BrewRemoval.item(item(.npm, nil, c))?.update
            check("uninstall: \(want)", ([r?.program ?? ""] + (r?.args ?? [])).joined(separator: " ") == want, r as Any)
        }
        check("uninstall: npm itself can't be removed", BrewRemoval.item(item(.npm, nil, Command(program: "npm", args: ["install", "-g", "npm@latest"]), key: "npm")) == nil)
        check("uninstall: failure messages", Runner.Failure.diagnose(["x: Operation not permitted", "leftovers-kept: 2"]) == .leftovers
              && Runner.Failure.diagnose(["sudo: no password was provided", "leftovers-kept: 1"]) == .password && Runner.Failure.diagnose(["error: A is still running; nothing was removed"]) == .stillRunning)
    }

    /// 放回去、不預先勾選重要資料、Homebrew 下載檔、判斷理由
    @MainActor private static func putBackAndKeep(_ p: Uninstaller.Places, _ tools: Uninstaller.Tools, _ photo: String, _ solo: String, _ saved: () -> [Uninstaller.Removal], _ put: (String, String) -> Void) {
        typealias U = Uninstaller
        let fm = FileManager.default, L = p.library, S = p.systemLibrary, dir = (p.home as NSString).deletingLastPathComponent + "/records"
        // 第一次移除：App 由 Homebrew 移走，系統檔案沒移成功；其他的都有記下來
        let first = saved().first!
        check("put back: Homebrew's app isn't in the record", first.byHomebrew && !first.moves.contains { $0.from == photo })
        let helper = first.moves.first { $0.from.hasSuffix("/com.acme.photon.helper") }
        check("put back: remembers who owned a system file", helper?.owner != nil && first.moves.filter { $0.from.hasPrefix(p.home) }.allSatisfy { $0.owner == nil }, helper as Any)
        put("\(L)/Preferences/com.acme.photon.plist", "new")       // 原位已經有新的檔案
        check("put back: reports what stayed in the Trash", U.putBack(first.id, tools, in: dir) == 1)
        check("put back: never overwrites", (try? String(contentsOfFile: "\(L)/Preferences/com.acme.photon.plist", encoding: .utf8)) == "new")
        check("put back: the rest is back", first.moves.filter { !$0.from.hasSuffix("/Preferences/com.acme.photon.plist") }.allSatisfy { U.exists($0.from) && !U.exists($0.to) }, first.moves.filter { !U.exists($0.from) })
        check("put back: only the rest is remembered", U.removal(first.id, in: dir)?.moves.map(\.from) == ["\(L)/Preferences/com.acme.photon.plist"], U.removal(first.id, in: dir) as Any)
        try? fm.removeItem(atPath: "\(L)/Preferences/com.acme.photon.plist")
        check("put back: trying again finishes, then forgets", U.putBack(first.id, tools, in: dir) == 0 && U.removal(first.id, in: dir) == nil && U.putBack(first.id, tools, in: dir) == 1)
        // App 自己也放回去
        let r0 = U.perform(.init(app: solo, bundleID: "com.initech.suite", brew: nil, leftovers: []), tools), gone = !U.exists(solo), last = saved().last!
        check("put back: the app itself", r0 == 0 && gone && U.putBack(last.id, tools, in: dir) == 0 && U.exists(solo + "/Contents/Info.plist"))
        // 被改過的紀錄：不能拿來把東西放到別的地方
        put("\(p.home)/.Trash/evil", "x")
        for to in ["\(p.home)/Documents/evil", "\(p.home)/.ssh/evil", "\(L)/Preferences/../../Documents/evil", "/etc/evil"] {
            let bad = U.Removal(name: "x", app: solo, byHomebrew: false, moves: [.init(from: to, to: "\(p.home)/.Trash/evil")])
            check("put back: refuses \((to as NSString).lastPathComponent) in \(((to as NSString).deletingLastPathComponent as NSString).lastPathComponent)", U.save(bad, in: dir) && U.putBack(bad.id, tools, in: dir) == 1 && U.exists("\(p.home)/.Trash/evil") && !U.exists(to))
        }
        let outside = U.Removal(name: "x", app: solo, byHomebrew: false, moves: [.init(from: "\(L)/Caches/taken", to: "\(p.home)/Documents/Photon/paper.txt")])
        check("put back: only from the Trash", U.save(outside, in: dir) && U.putBack(outside.id, tools, in: dir) == 1 && U.exists("\(p.home)/Documents/Photon/paper.txt"))
        check("put back: record names can't be paths", U.removal("../../x", in: dir) == nil)

        // 重要資料
        for f in ["Application Support/Signal/db", "Application Support/Thing/Backups/b", "Application Support/Machines/vm/disk.qcow2", "Containers/a.b.notes/Data/Documents/n.txt", "Containers/a.b.empty/Data/Documents/.DS_Store",
                  "Containers/a.b.empty/Data/tmp", "Group Containers/group.com.docker/x", "Caches/Firefox/c", "Application Support/Plain/config.json", "Preferences/signal/x"] { put("\(L)/" + f, "x") }
        for f in ["Application Support/Signal", "Application Support/Thing", "Application Support/Machines", "Containers/a.b.notes", "Group Containers/group.com.docker"] { check("keep: \(f)", Keepsakes.check("\(L)/" + f, p) == .found) }
        for f in ["Containers/a.b.empty", "Caches/Firefox", "Application Support/Plain", "Preferences/signal"] { check("keep: not \(f)", Keepsakes.check("\(L)/" + f, p) == .none) }
        check("keep: other apps' folders aren't read without permission", Keepsakes.check("\(L)/Containers/a.b.notes", p, canRead: false) == .noAccess && Keepsakes.check("\(L)/Group Containers/group.com.docker", p, canRead: false) == .found)
        // 看不完、看不到時不能當成沒有重要資料
        for i in 0..<30 { put("\(L)/Application Support/Crowded/f\(i)", "x") }
        check("keep: too many files to check is not “nothing found”", Keepsakes.check("\(L)/Application Support/Crowded", p, limit: 29) == .tooMany && Keepsakes.check("\(L)/Application Support/Crowded", p, limit: 30) == .none)
        put("\(L)/Application Support/Locked/in/x", "x")
        chmod("\(L)/Application Support/Locked/in", 0)
        check("keep: a folder that can't be read is not “nothing found”", Keepsakes.check("\(L)/Application Support/Locked", p) == .noAccess)
        chmod("\(L)/Application Support/Locked/in", 0o755)
        check("keep: unchecked folders are not selected and say why", [Keepsakes.Verdict.noAccess, .tooMany].allSatisfy { let l = U.Leftover(path: "a", reason: .own, data: $0); return !l.preselected && !l.keep && l.unchecked != nil })
        check("keep: listed but not selected", !U.Leftover(path: "a", reason: .own, data: .found).preselected && U.Leftover(path: "a", reason: .own).preselected)

        // 中斷的解除安裝：重新打開後接著做
        let pf = dir + "/pending.json", now = Date()
        func pending(_ path: String, confirmed: Bool = true) -> PendingUninstall {
            .init(path: path, name: "x", source: "manual", key: path, version: "1", bundleID: "a.b", leftovers: ["/left"], confirmed: confirmed)
        }
        let there: (String) -> Bool = { _ in true }, onlyLeft: (String) -> Bool = { $0 == "/left" }
        check("resume: app gone, files left: finish it", pending("/a.app").next(exists: onlyLeft) == .carryOn)
        check("resume: app still there: ask again", pending("/a.app").next(exists: there) == .review)
        check("resume: never without confirmation", pending("/a.app", confirmed: false).next(exists: onlyLeft) == .drop)
        check("resume: nothing left", pending("/a.app").next(exists: { _ in false }) == .drop)
        check("resume: installed again in the meantime", { var q = pending("/a.app"); q.removed = true; return q.next(exists: there) == .drop }())
        check("resume: too old", pending("/a.app").next(now: now.addingTimeInterval(8 * 86_400), exists: onlyLeft) == .drop)
        put("\(L)/Caches/stuck/x", "x")
        var q = pending("/gone.app"); q.leftovers = ["\(L)/Caches/stuck", "\(L)/Caches/moved"]
        q.save(in: pf); pending("/other.app").save(in: pf)
        PendingUninstall.finished("/gone.app", .failed(permission: false, password: false), record: "r1", access: false, in: pf)
        let kept = PendingUninstall.all(in: pf).first { $0.path == "/gone.app" }
        check("resume: remembers what is left and the record", kept?.removed == true && kept?.record == "r1" && kept?.leftovers == ["\(L)/Caches/stuck"], kept as Any)
        PendingUninstall.finished("/gone.app", .failed(permission: false, password: false), record: nil, access: true, in: pf)
        check("resume: doesn't retry forever when access was on", PendingUninstall.all(in: pf).map(\.path) == ["/other.app"])
        PendingUninstall.finished("/other.app", .done, record: nil, access: true, in: pf)
        check("resume: forgotten when done", PendingUninstall.all(in: pf).isEmpty && !U.exists(pf))
        // 接續的部分記在同一份紀錄：可以一起放回去
        put("\(L)/Caches/first/x", "x")
        var t2 = tools; t2.load = { U.removal($0, in: dir) }
        let a1 = U.perform(.init(app: "/gone.app", bundleID: "", brew: nil, leftovers: ["\(L)/Caches/first"]), t2), rec = saved().first { $0.app == "/gone.app" }
        let a2 = U.perform(.init(app: "/gone.app", bundleID: "", brew: nil, leftovers: ["\(L)/Caches/stuck"], record: rec?.id), t2)
        check("resume: one record for both parts", a1 == 0 && a2 == 0 && U.removal(rec?.id ?? "", in: dir)?.moves.count == 2)
        check("resume: both parts can be put back", U.putBack(rec?.id ?? "", tools, in: dir) == 0 && U.exists("\(L)/Caches/first/x") && U.exists("\(L)/Caches/stuck/x"))

        // Homebrew 的下載檔
        let c = "\(L)/Caches/Homebrew", h = String(repeating: "a", count: 64), h2 = String(repeating: "b", count: 64)
        for f in [h + "--Photon.dmg", h2 + "--Both.dmg", h + "--Other.dmg"] { put("\(c)/downloads/\(f)", "x") }
        try? fm.createDirectory(atPath: c + "/Cask", withIntermediateDirectories: true)
        for (n, to) in [("photon--1.dmg", h + "--Photon.dmg"), ("photon--0.dmg", h2 + "--Both.dmg"), ("photon-pro--1.dmg", h2 + "--Both.dmg")] { try? fm.createSymbolicLink(atPath: "\(c)/Cask/\(n)", withDestinationPath: "../downloads/" + to) }
        let d = U.downloads(token: "photon", p)
        check("downloads: this app's only, shared files stay", Set(d) == ["\(c)/Cask/photon--1.dmg", "\(c)/Cask/photon--0.dmg", "\(c)/downloads/\(h)--Photon.dmg"], d)
        // 放回來的 App 才找得到
        put("\(L)/Caches/com.apple.helpd/Generated/com.initech.suite.help*1.0/x", "x")
        put("\(L)/Application Support/CrashReporter/Initech Helper (GPU)_AAAA.plist", "x"); put("\(L)/Application Support/CrashReporter/Initech Helpers_AAAA.plist", "x")
        var t = U.trace(solo)!; t.executable = "Initech"
        let f = U.find(t, others: [], zap: ["~/Library/Caches/Zapped*"], downloads: d, places: p)
        func why(_ s: String) -> U.Leftover.Why? { f.first { $0.path.contains(s) }?.why }
        check("downloads: found and selected", f.filter { $0.why == .download }.count == 3 && f.filter { $0.why == .download }.allSatisfy(\.preselected) && f.first { $0.path.contains("/downloads/") }?.title == "Photon.dmg", f)
        check("reasons: help cache, helper crash reports", why("com.initech.suite.help") == .id && why("Initech Helper (GPU)_") == .crash && why("Initech Helpers_") == nil, f)
        check("downloads: nothing else in Homebrew's folder is allowed", !U.allowed("\(c)/downloads", p) && !U.allowed("\(c)/api", p) && !U.allowed("\(c)/downloads/x", p) && !U.allowed("\(c)/api/a--b", p) && !U.allowed(c, p))
        _ = S
    }

    // MARK: install and remove

    @MainActor private static func installAndRemove(_ r: Runner) {
        func log() -> String { (try? String(contentsOfFile: NSHomeDirectory() + "/brew-changes", encoding: .utf8)) ?? "" }
        let official = BrewPackage(name: "tool", isApp: false, title: "tool", desc: "", version: "1.2")
        let tapped = BrewPackage(name: "app", isApp: true, title: "App", desc: "", version: "", tap: "me/tap")
        let broken = BrewPackage(name: "broken", isApp: true, title: "Broken", desc: "", version: "1")
        r.start([official.installItem, tapped.installItem, broken.installItem])
        wait(20) { !r.running }
        check("install: official by name, taps by full name", log().contains("install --formula tool ") && log().contains("install --cask me/tap/app "), log())
        check("install: finished and labelled as installed", r.job(for: "brewFormula:tool")?.status == .done && r.job(for: "brewFormula:tool")?.doneText == L("Installed"))
        if case .failed(let why)? = r.job(for: "brewCask:broken")?.status { check("install: failure shows Homebrew's reason", why.contains("already an App"), why) } else { check("install: failure is reported", false) }
        check("install: summary doesn't say updated", r.summary.contains(L("Finished: %@ done, %@ failed", 2, 1)), r.summary)
        check("install: written to the history", UpdateHistory.shared.entries.contains { $0.name == "tool" && $0.action == "install" && $0.change.hasSuffix("1.2") })
        func installed(_ n: String, _ s: Source) -> Item {
            var i = Item(name: n, source: s, key: n, version: "1.0"); i.latest = "2.0"
            i.update = Command(program: "brew", args: s == .brewCask ? ["upgrade", "--cask", "--greedy", n] : ["upgrade", "--formula", "me/tap/" + n]); return i
        }
        let one = BrewRemoval.item(installed("lonely", .brewFormula))!, two = BrewRemoval.item(installed("gone", .brewCask))!
        r.start([one, two])
        wait(20) { !r.running }
        check("remove: only this item, data kept", log().contains("uninstall --formula me/tap/lonely autoremove=1") && log().contains("uninstall --cask gone autoremove=1") && !log().contains("zap"), log())
        let auto = (try? String(contentsOfFile: NSHomeDirectory() + "/brew-auto", encoding: .utf8)) ?? ""
        check("only installing lets Homebrew refresh an old catalog", auto.contains("install []\n") && auto.contains("uninstall [1]") && !auto.contains("uninstall []"), auto)
        check("remove: labelled as removed", r.jobs.allSatisfy { $0.status == .done && $0.doneText == L("Removed") })
        check("remove: other sources can't be removed", BrewRemoval.item(Item(name: "x", source: .npm, key: "x", version: "1")) == nil)
        check("remove: lists what still uses it", BrewRemoval.users(of: installed("simdjson", .brewFormula)) == ["node", "some-app"] && BrewRemoval.users(of: installed("lonely", .brewFormula)) == [])
    }

    private static func pkg(_ name: String, app: Bool = true, _ desc: String, _ n: Int? = nil) -> BrewPackage {
        BrewPackage(name: name, isApp: app, title: name, desc: desc, version: "1.0", homepage: nil, installs: n)
    }

    private static func search() {
        let list = [pkg("zeta-note", "Tiny notes", 5), pkg("bignote", "Popular note app", 90_000), pkg("clip", "Video and audio player", 100),
                    pkg("vidtool", app: false, "Convert video", 50), pkg("visual-studio-code", "Open-source code editor", 9), pkg("mail", "Available mail client", 1), pkg("helper", "Tools using ai", 1)]
        func names(_ q: String, _ k: BrewCatalog.Kind = .all) -> [String] { BrewCatalog.search(list, .text(q), kind: k).map(\.name) }
        check("search: words in any order", names("player video") == ["clip"] && names("video player") == ["clip"], names("player video"))
        check("search: every word has to match", names("video banana").isEmpty)
        check("search: popular first", names("note") == ["bignote", "zeta-note"], names("note"))
        check("search: exact name beats popular", BrewCatalog.search([pkg("note-x", "", 90_000), pkg("note", "", nil)], .text("note")).first?.name == "note")
        check("search: Chinese words", names("筆記") == names("note") && names("笔记软件") == names("note") && names("影片播放器") == ["clip"], names("影片播放器"))
        check("search: unknown Chinese finds nothing", names("鱷魚").isEmpty && names("影片鱷魚").isEmpty)
        check("search: apps or tools only", names("video", .apps) == ["clip"] && names("video", .tools) == ["vidtool"])
        check("search: nicknames and separators", names("vscode") == ["visual-studio-code"] && names("visual studio").count == 1 && names("visual_studio-code").count == 1)
        check("search: short words match only the start", names("ai") == ["helper"], names("ai"))
        check("search: blank", names("  ").isEmpty && names("a").isEmpty)
        let c = BrewCatalog.counts(["formulae": ["node": [["formula": "node", "count": "604,279"], ["formula": "node --HEAD", "count": "3"]], "bad": []]])
        check("search: install counts", c == ["node": 604_279], c)
        check("search: odd counts are ignored", BrewCatalog.counts(nil).isEmpty && BrewCatalog.counts([1, 2]).isEmpty)
    }

    private static let storeLines = """
    {"adamID":11,"name":"Paper：Notes","price":0,"formattedPrice":"Free","sellerName":"Me","version":"2","appStorePageURL":"https://apps.apple.com/us/app/id11","bundleID":"me.paper","icon100URL":"https://is1-ssl.mzstatic.com/a.png","kind":"mac-software","minimumOSVersion":"14.0"}
    {"adamID":12,"name":"Paid","price":9.9,"formattedPrice":"$9.90","appStorePageURL":"https://apps.apple.com/us/app/id12","bundleID":"me.paid","icon100URL":"https://evil.example/a.png"}
    {"adamID":13,"name":"Phone only","price":0,"appStorePageURL":"https://apps.apple.com/us/app/id13","supportedDevices":["iPhone5s-iPhone5s"]}
    {"adamID":14,"name":"No price","appStorePageURL":"https://apps.apple.com/us/app/id14"}
    {"adamID":15,"name":"Bad page","price":0,"appStorePageURL":"file:///etc/passwd"}
    not json
    """

    private static func appStore() {
        let l = AppStoreSearch.parse(storeLines)
        check("app store: only Mac apps with a known price and page", l.map(\.id) == [11, 12], l.map(\.id))
        check("app store: icons only from Apple", l[0].icon != nil && l[1].icon == nil)
        check("app store: free apps install with mas", l[0].installItem?.update?.args == ["get", "11"] && l[0].installItem?.update?.sudo == true && l[0].installItem?.id == "appStore:11")
        check("app store: paid apps are never installed", l[1].installItem == nil && l[1].storeURL?.scheme == "macappstore")
        let rows = AppStoreSearch.mix([pkg("a", ""), pkg("paper", ""), pkg("b", "")], l).map(\.id)
        check("app store: same app side by side, nothing lost", rows.count == 5 && rows.firstIndex(of: "appStore:11") == rows.firstIndex(of: "|brewCask:paper").map { $0 + 1 }, rows)
        let home = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"]!
        check("app store: a failed search is not “nothing found”", AppStoreSearch.find("paper") == .failed)
        try? storeLines.write(toFile: home + "/appstore.jsonl", atomically: true, encoding: .utf8)
        check("app store: search", AppStoreSearch.find("--paper") == .apps(l) && AppStoreSearch.find("nothing") == .apps([]))
        let log = (try? String(contentsOfFile: home + "/mas.log", encoding: .utf8)) ?? ""
        check("app store: text can't become an option", log.contains("search --json --price -- --paper"), log)
        check("app store: off by default", MainActor.assumeIsolated { !InstallModel().withStore })
    }

    private static func homebrewSetup() {
        let sha = String(repeating: "a", count: 64)
        func json(_ url: String, _ digest: String) -> String { #"{"tag_name":"7.0","assets":[{"name":"Homebrew.pkg","size":10,"digest":"\#(digest)","browser_download_url":"\#(url)"}]}"# }
        let good = "https://github.com/Homebrew/brew/releases/download/7.0/Homebrew.pkg"
        check("homebrew: official package", HomebrewSetup.package(json(good, "sha256:" + sha)) == .init(url: good, size: 10, sha256: sha, version: "7.0"))
        check("homebrew: other addresses or no checksum are refused", HomebrewSetup.package(json("https://github.com/evil/brew/releases/download/7.0/Homebrew.pkg", "sha256:" + sha)) == nil
            && HomebrewSetup.package(json(good, "")) == nil && HomebrewSetup.package("[]") == nil)
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("svtest-\(getpid()).pkg")
        try? Data("abc".utf8).write(to: f)
        defer { try? FileManager.default.removeItem(at: f) }
        let abc = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        check("homebrew: checksum", HomebrewSetup.sha256(f) == abc, HomebrewSetup.sha256(f) ?? "")
        check("homebrew: a wrong checksum is refused", !HomebrewSetup.verified(f, .init(url: good, size: 3, sha256: sha, version: "7.0")))
        check("homebrew: an unsigned package is refused", !HomebrewSetup.verified(f, .init(url: good, size: 3, sha256: abc, version: "7.0")))
    }

    private static func cli() {
        let home = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"]!, fm = FileManager.default
        try? fm.createDirectory(atPath: home + "/web", withIntermediateDirectories: true)     // 不連網路
        func log(_ f: String) -> String { (try? String(contentsOfFile: home + "/" + f, encoding: .utf8)) ?? "" }
        let o = CLI.parse(["install", "-y", "a", "--", "--json"])
        check("cli: options", o.command == "install" && o.names == ["a", "--json"] && o.yes && !o.json && CLI.parse(["--wat"]).bad == "--wat" && CLI.parse([]).command == "help" && CLI.parse(["-v"]).command == "version")
        check("cli: wide characters line up", CLI.width("筆記a") == 5 && CLI.table([["筆記", "x"], ["abcd", "y"]]) == "筆記  x\nabcd  y")
        check("cli: control characters are removed", CLI.clean("a\u{1B}[31mb\u{202E}") == "a [31mb ")
        try? JSONEncoder().encode([pkg("tool", app: false, "A tool"), pkg("both", app: false, ""), pkg("both", "")]).write(to: Updater.folder.appendingPathComponent("brew-catalog-2.json"))
        check("cli: unknown command and option", CLI.run(["frob"]) == 1 && CLI.run(["list", "--wat"]) == 1)
        check("cli: search", CLI.run(["search", "tool"]) == 0 && CLI.run(["search", "zzzz"]) == 1)
        check("cli: nothing is installed without an answer", CLI.run(["install", "tool"]) == 1 && log("brew-changes").isEmpty)
        check("cli: same name twice needs an ID", CLI.run(["install", "both", "--yes"]) == 1 && log("brew-changes").isEmpty)
        check("cli: install", CLI.run(["install", "tool", "--yes"]) == 0 && log("brew-changes").contains("install --formula tool"), log("brew-changes"))
        check("cli: installing uses a current catalog", log("brew-auto").contains("install []"), log("brew-auto"))
        check("cli: free App Store app", CLI.run(["install", "appStore:11", "--yes"]) == 0 && log("mas.log").contains("get 11"), log("mas.log"))
        check("cli: paid App Store app is refused", CLI.run(["install", "appStore:12", "--yes"]) == 1 && !log("mas.log").contains("get 12"))
        check("cli: packages in use stay", CLI.run(["uninstall", "toolx", "--yes"]) == 1 && !log("brew-changes").contains("uninstall"), log("brew-changes"))
        check("cli: update one item", CLI.run(["update", "toolx", "--yes"]) == 0 && CLI.run(["update"]) == 1 && CLI.run(["update", "no-such-thing"]) == 1)
        // 捷徑：只換掉自己的
        let d = home + "/bin", a = "/x/Stackvane.app/Contents/Resources/stackvane"
        try? fm.createDirectory(atPath: d, withIntermediateDirectories: true)
        check("cli: link", CLI.link(true, folder: d, script: a) && CLI.link(true, folder: d, script: "/y/S.app/Contents/Resources/stackvane")
            && (try? fm.destinationOfSymbolicLink(atPath: d + "/stackvane")) == "/y/S.app/Contents/Resources/stackvane")
        check("cli: unlink", CLI.link(false, folder: d) && !Uninstaller.exists(d + "/stackvane"))
        fm.createFile(atPath: d + "/stackvane", contents: Data("mine".utf8))
        check("cli: someone else's command is left alone", !CLI.link(true, folder: d, script: a) && !CLI.link(false, folder: d) && fm.contents(atPath: d + "/stackvane") == Data("mine".utf8))
    }

    private static func catalog() {
        typealias Q = BrewCatalog.Query
        check("query: GitHub addresses", Q("https://github.com/cli/cli/releases") == .repo("cli/cli") && Q("github.com/cli/cli") == .repo("cli/cli") && Q("cli/cli") == .repo("cli/cli"))
        check("query: tap item and plain text", Q("me/tap/tool") == .tapItem(tap: "me/tap", name: "tool") && Q(" jq ") == .text("jq"))
        check("query: full repository name, official library", Q("me/homebrew-tap/tool") == .tapItem(tap: "me/tap", name: "tool") && Q("homebrew/core/wget") == .text("wget") && Q("Homebrew/homebrew-cask/iina") == .text("iina"))
        check("query: nothing that could become an option or a path", Q("-x/--y") == .text("-x/--y") && Q("a/../b") == .text("a/../b") && !BrewPackage.validName("--force") && !BrewPackage.validName("a b"))
        let f: [[String: Any]] = [
            ["name": "gh", "desc": "GitHub command-line tool", "homepage": "https://cli.github.com/", "versions": ["stable": "2.0"], "urls": ["stable": ["url": "https://github.com/cli/cli/archive/v2.tar.gz"]]],
            ["name": "old", "deprecated": true], ["name": "--bad"]]
        let c: [[String: Any]] = [["token": "studio", "name": ["Studio"], "desc": "Editor", "version": "1.0,55", "url": "https://github.com/Me/Studio/x.dmg", "artifacts": [["pkg": ["a.pkg"]]]],
                                  ["token": "studio@beta", "name": ["Studio Beta"], "version": "2.0", "url": "https://github.com/me/studio/y.dmg"]]
        let list = f.compactMap(BrewCatalog.formula) + c.compactMap(BrewCatalog.cask)
        check("catalog: leaves out deprecated and odd names", list.map(\.name) == ["gh", "studio", "studio@beta"], list.map(\.name))
        check("catalog: finds a project under another name", BrewCatalog.search(list, .repo("cli/cli")).map(\.name) == ["gh"])
        check("catalog: stable first, version without build number", BrewCatalog.search(list, .repo("me/STUDIO")).first.map { $0.name == "studio" && $0.version == "1.0" && $0.mayAskPassword } == true)
        check("catalog: text search", BrewCatalog.search(list, .text("studio")).first?.name == "studio" && BrewCatalog.search(list, .text("command-line")).map(\.name) == ["gh"])
        // tap 的檔案：只認 Homebrew 會用的位置
        let p = TapFinder.packages(paths: ["Formula/a.rb", "Formula/b/bee.rb", "root.rb", "Casks/app.rb", "lib/x.rb", "Formula/-x.rb", "README.md"], tap: "me/tap")
        check("tap: formula and cask folders", p.map(\.fullName) == ["me/tap/a", "me/tap/bee", "me/tap/app"] && p.last?.isApp == true, p.map(\.fullName))
        check("tap: files at the top when there is no folder", TapFinder.packages(paths: ["root.rb", "lib/x.rb"], tap: "me/tap").map(\.name) == ["root"])
        let o: [String: Any] = ["items": [["full_name": "Me/homebrew-tap"], ["full_name": "Me/homebrew-old", "archived": true], ["full_name": "other/homebrew-tap"], ["full_name": "me/homebrewer"]]]
        check("tap: only the author's own", TapFinder.taps(o, owner: "me") == ["me/tap"])
        let rb = "cask \"app\" do\n  version \"1.5,7\"\n  url \"https://github.com/me/app/releases/download/v#{version}/a.dmg\",\n      verified: \"github.com/me/app/\"\n  name \"My App\"\n  desc \"Does things\"\n  homepage \"javascript:alert(1)\"\n  pkg \"a.pkg\"\nend\nsystem \"touch /tmp/x\"\n"
        let d = TapFinder.describe(p[2], ruby: rb)
        check("tap: reads the definition as text", d.title == "My App" && d.desc == "Does things" && d.version == "1.5" && d.repos == ["me/app"] && d.homepage == nil && d.mayAskPassword, d)
    }

    // MARK: release notes, export

    private static func notesAndExport() {
        func page(_ change: (inout Item) -> Void, _ source: Source = .brewCask) -> String? {
            var i = Item(name: "X", source: source, key: "pub.ext", version: "1.0"); i.latest = "2.0,99"; change(&i)
            return ReleaseNotes.page(for: i)?.absoluteString
        }
        let gh = "https://github.com/a/b/releases/latest"
        check("notes: from the download address", page { $0.downloadURL = "https://github.com/a/b/releases/download/v2/x.dmg"; $0.homepage = "https://b.app" } == gh)
        check("notes: from the homepage", page { $0.homepage = "https://github.com/a/b#readme" } == gh)
        check("notes: recipe page with a version", page { $0.notesPage = "https://b.app/notes/{version}/" } == "https://b.app/notes/2.0/")
        check("notes: recipe page with a tag uses the release list", page { $0.notesPage = "https://github.com/a/b/releases/tag/{tag}" } == gh)
        check("notes: unknown tag elsewhere is not guessed", page { $0.notesPage = "https://b.app/{tag}" } == nil)
        check("notes: GitLab subgroup", page { $0.downloadURL = "https://gitlab.com/a/b/c/-/archive/x.tgz" } == "https://gitlab.com/a/b/c/-/releases")
        check("notes: VS Code extension", page({ _ in }, .vscode) == "https://marketplace.visualstudio.com/items/pub.ext/changelog")
        check("notes: nothing known, nothing shown", page { $0.homepage = "https://b.app" } == nil && page { $0.homepage = "https://github.com/a" } == nil)
        check("notes: well-known app", page { $0.key = "firefox" } == "https://www.firefox.com/en-US/firefox/2.0/releasenotes/" && page({ $0.key = "firefox" }, .npm) == nil)
        check("notes: only web addresses", page { $0.notesPage = "file:///etc/hosts" } == nil)
        check("export: quoting", ListExport.field("a,\"b\"") == "\"a,\"\"b\"\"\"" && ListExport.field("a\nb") == "\"a\nb\"" && ListExport.field("a\r\nb") == "\"a\r\nb\"")
        check("export: formulas are kept as text", ListExport.field("=HYPERLINK(1)") == "'=HYPERLINK(1)" && ListExport.field("@scope/name") == "@scope/name")
        let csv = ListExport.csv([Item(name: "測試", source: .npm, key: "@a/b", version: "1")])
        check("export: header, one row, readable by Excel", csv.unicodeScalars.first?.value == 0xFEFF && csv.components(separatedBy: "\r\n").count == 3 && csv.contains("測試,"), csv)
    }

    // MARK: password

    private static func password() {
        // 每一種情況都用另一個連線模擬 sudo 的小程式
        func connect(_ line: String, thenClose: Bool) -> String? {
            let s = socket(AF_UNIX, SOCK_STREAM, 0)
            var a = sockaddr_un(); a.sun_family = sa_family_t(AF_UNIX)
            withUnsafeMutableBytes(of: &a.sun_path) { b in for (i, x) in AskpassServer.path.utf8.enumerated() { b[i] = x } }
            let ok = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
            guard ok == 0 else { close(s); return nil }
            _ = line.withCString { write(s, $0, strlen($0)) }
            if thenClose { close(s); return "" }
            var buf = [UInt8](repeating: 0, count: 99)
            let n = read(s, &buf, 99); close(s)
            return n > 0 ? String(decoding: buf[0..<n], as: UTF8.self) : ""
        }
        let server = AskpassServer.shared
        try? FileManager.default.createDirectory(at: Updater.folder, withIntermediateDirectories: true)
        server.start { _ in Thread.sleep(forTimeInterval: 0.5); return "secret" }
        guard !server.token.isEmpty else { check("local connection opens", false, AskpassServer.path); return }
        check("right code gets the answer", connect("\(server.token) 1\n", thenClose: false) == "secret\n")
        check("wrong code gets nothing", connect("nope 1\n", thenClose: false) == "")
        _ = connect("\(server.token) 1\n", thenClose: true)
        Thread.sleep(forTimeInterval: 1)
        check("installer gone before the answer: still running", connect("\(server.token) 1\n", thenClose: false) == "secret\n")
        // 上一輪還在處理時就換了下一輪：新的一輪不能被舊的搶走（會變成像是按了取消）
        let old = server.token
        DispatchQueue.global().async { _ = connect("\(old) 1\n", thenClose: false) }
        Thread.sleep(forTimeInterval: 0.2)
        server.start { _ in "second" }
        Thread.sleep(forTimeInterval: 0.6)
        let replies = (0..<6).map { _ in connect("\(server.token) 1\n", thenClose: false) ?? "nil" }
        check("a new round always gets its own answer", replies.allSatisfy { $0 == "second\n" }, replies)
        server.stop()
        check("closed after the round", connect("x 1\n", thenClose: false) == nil)
        check("only programs Stackvane started get an answer", AskpassServer.descends(getpid(), from: getpid()) && AskpassServer.descends(getpid(), from: getppid()) && !AskpassServer.descends(getppid(), from: getpid()) && !AskpassServer.descends(1, from: getpid()))
        // 記住密碼
        MainActor.assumeIsolated {
            let v = PasswordVault.shared
            check("password: not saved by default", !v.saved && v.password() == nil)
            check("password: a wrong one is not saved", !v.save("wrong") && !v.saved)
            check("password: saved one is used without asking", v.save("right") && v.saved && Runner.shared.testSavedPassword() == "right")
            PasswordVault.testCorrect = "changed"
            check("password: forgotten after the login password changes", v.password() == nil && !v.saved)
            PasswordVault.testCorrect = "right"; v.save("right"); v.forget()
            check("password: Ask every time deletes it", PasswordVault.testSaved == nil && !v.saved)
        }
    }

    // MARK: fuzz

    /// 把正常的資料隨機弄壞：解析程式可以說「讀不懂」，但不能當掉或卡住
    private static func fuzz() {
        struct Rand: RandomNumberGenerator { var x: UInt64; mutating func next() -> UInt64 { x ^= x << 13; x ^= x >> 7; x ^= x << 17; return x } }
        var r = Rand(x: 20261222)
        let seeds = ["a: 1 # note\nlist:\n  - x: 'it''s'\n    y: 2\n  - x: b\nm: {a: 1, b: [2, 3]}\ns: |\n  text\n",
                     "<item><title>1.2</title><sparkle:shortVersionString>1.2.3</sparkle:shortVersionString><enclosure url=\"u\" sparkle:version=\"45\" /></item>",
                     "https://github.com/a/b.git", "git@host.example:a/b/c.git", "release-v1.2.3-beta.4+56 (789)", "nokogiri-1.16.0-arm64-darwin",
                     "{\"a\":[{\"b\":\"1.2\"}],\"c\":null}", "######  50.0%", "curl: (6) Could not resolve host: x",
                     "rg v14.0.0 (https://x.y/z#abc):\n    rg\n"]
        let odd = ["", "\0", "\n", "\t", "-", ":", "[", "]", "{", "}", "'", "\"", "|", "#", "é", "👩‍👩‍👧", "\u{202e}", "99999999999999999999999", "\r\n", " ", "<item", "<!--", "$(id)", "%@", "\\"]
        var slowest = 0.0, worst = ""
        for i in 0..<6000 {
            var t = Array(seeds[i % seeds.count])
            for _ in 0..<Int.random(in: 1...6, using: &r) {
                let at = t.isEmpty ? 0 : Int.random(in: 0..<t.count, using: &r)
                switch Int.random(in: 0..<4, using: &r) {
                case 0: if !t.isEmpty { t.remove(at: at) }
                case 1: t.insert(contentsOf: odd.randomElement(using: &r)!, at: at)
                case 2: t.insert(contentsOf: String(repeating: odd.randomElement(using: &r)!, count: 40), at: at)
                default: t = Array(t[..<at])
                }
            }
            let x = String(t)
            func once() -> Double {
            let began = Date()
            _ = MiniYAML.parse(x)
            _ = AppFeeds.sparkle(x, installed: "1.0")
            _ = CodeRepo.parse(remote: x)
            _ = CodeRepo.cleanTag(x)
            _ = Version.newer(x, than: "1.2.3"); _ = Version.newer("1.2.3", than: x)
            _ = MoreManagers.splitNameVersion(x)
            for p in ["a.0.b", "a[0].b", "", ".", x] { _ = RecipeEngine.jsonPath(Inventory.json(seeds[6]), p) }
            _ = RecipeEngine.groups(x, in: seeds[1])
            MainActor.assumeIsolated { _ = Runner.parse(x); _ = Runner.Failure.diagnose([x]) }
            if let m = MiniYAML.parse(x) as? [String: Any] { _ = CommunityRecipe(m) }
            return Date().timeIntervalSince(began)
            }
            var d = once()
            // 共用的 CI 機器偶爾會停頓：超時就重測同一筆，真的慢的每次都會慢
            for _ in 0..<3 where d >= 0.5 { d = min(d, once()) }
            if d > slowest { slowest = d; worst = x }
        }
        check("6000 broken inputs: no crash", true)
        check("6000 broken inputs: none slow", slowest < 0.5, "\(slowest) s: \(worst.debugDescription.prefix(200))")
        let t = Date()
        _ = AppFeeds.sparkle(String(repeating: "<!--", count: 50_000), installed: "1.0")
        check("thousands of unclosed comments are fast", Date().timeIntervalSince(t) < 5, Date().timeIntervalSince(t))
        for (a, b) in [("1.2", "1.10"), ("1.0-beta", "1.0"), ("x", "1.0")] { check("only one of \(a), \(b) is newer", !(Version.newer(a, than: b) && Version.newer(b, than: a))) }
    }

    // MARK: replace

    /// 用更新腳本真的換掉一個假的自製 App：只能結束要換的那一份，別的同名程式要繼續執行
    private static func replace() {
        let base = NSTemporaryDirectory() + "sv測試-\(getpid())"
        defer { try? FileManager.default.removeItem(atPath: base) }
        func sh(_ s: String) -> Shell.Result { Shell.run("/bin/bash", ["-c", s, "x", base], timeout: 60) }
        let r = sh(#"""
        set -e
        mkdir -p "$1/src" "$1/a" "$1/b"; cd "$1/src"
        cat > build.sh <<'X'
        V=${V:-2.0}; A=SvTestApp.app; mkdir -p $A/Contents/MacOS
        printf 'int sleep(int); int main(){sleep(60);}' > m.c; clang -w -o $A/Contents/MacOS/SvTestApp m.c
        printf '<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.svtest</string><key>CFBundleExecutable</key><string>SvTestApp</string><key>LSUIElement</key><true/><key>CFBundleShortVersionString</key><string>%s</string></dict></plist>' $V > $A/Contents/Info.plist
        codesign --force -s - $A 2>/dev/null
        X
        V=1.0 bash build.sh; cp -R SvTestApp.app "$1/a/"; mv SvTestApp.app "$1/b/"; rm -f m.c
        git init -q; git add build.sh; git -c user.name=t -c user.email=t@example.com commit -q -m t
        "$1/a/SvTestApp.app/Contents/MacOS/SvTestApp" >/dev/null 2>&1 & echo $!
        "$1/b/SvTestApp.app/Contents/MacOS/SvTestApp" >/dev/null 2>&1 & echo $!
        """#)
        let pids = r.out.split(separator: "\n").compactMap { Int32($0) }
        guard pids.count == 2 else { check("fake apps start", false, r); return }
        let u = Shell.run("/bin/bash", ["-c", Inventory.selfMadeUpdateScript, "stackvane-update", base + "/a/SvTestApp.app", base + "/src"], timeout: 90)
        let v = sh(#"/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$1/a/SvTestApp.app/Contents/Info.plist""#).out
        check("app replaced", u.ok && v == "2.0\n", u.out + u.err)
        check("the old copy was quit", kill(pids[0], 0) != 0)
        check("another copy with the same name keeps running", kill(pids[1], 0) == 0)
        _ = sh(#"ps -axo pid=,comm= | grep '/SvTestApp$' | awk '{print $1}' | xargs kill 2>/dev/null; /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$1/a/SvTestApp.app"; true"#)
        // 複製到一半失敗（例如磁碟滿了）：舊的留著，不留下半份新的
        _ = sh(#"cd "$1/src"; printf 'V=3.0\n%s\ntouch $A/Contents/locked; chmod 000 $A/Contents/locked\n' "$(sed 's/^V=[^;]*;//' build.sh)" > n; mv n build.sh; git -c user.name=t -c user.email=t@example.com commit -qam t"#)
        let f = Shell.run("/bin/bash", ["-c", Inventory.selfMadeUpdateScript, "stackvane-update", base + "/b/SvTestApp.app", base + "/src"], timeout: 90)
        let left = (try? FileManager.default.contentsOfDirectory(atPath: base + "/b")) ?? []
        check("a failed copy leaves nothing behind", !f.ok && f.out.contains("Installing") && left == ["SvTestApp.app"], "\(left) \(f.out) \(f.err)")
        check("installed copies are not temporary", !InstallPlace.isTemporary("/Applications/Stackvane.app"))
        check("translocated copies are temporary", InstallPlace.isTemporary("/private/var/folders/x/AppTranslocation/1/d/Stackvane.app"))
    }

    /// 每種風格的文字都要看得清楚（WCAG 建議小字至少 4.5:1；強調色跟著使用者的系統設定，原生不檢查）
    private static func contrast() {
        func rgb(_ c: Color) -> [Double] {
            let n = NSColor(c).usingColorSpace(.sRGB) ?? .black
            return [n.redComponent, n.greenComponent, n.blueComponent, n.alphaComponent].map { Double($0) }
        }
        func lum(_ c: [Double]) -> Double {
            let f = c.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * f[0] + 0.7152 * f[1] + 0.0722 * f[2]
        }
        func ratio(_ a: [Double], _ b: [Double]) -> Double { (max(lum(a), lum(b)) + 0.05) / (min(lum(a), lum(b)) + 0.05) }
        func over(_ t: [Double], _ b: [Double]) -> [Double] { (0..<3).map { t[$0] * t[3] + b[$0] * (1 - t[3]) } + [1] }
        for style in UIStyle.allCases {
            let p = style.palette
            for name in p.mode == .system ? [NSAppearance.Name.aqua, .darkAqua] : [p.mode == .dark ? .darkAqua : .aqua] {
                NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                    let base = over(rgb(p.panel), rgb(p.bg))
                    var bad: [String] = []
                    for (n, c) in [("text", p.text), ("dim", p.dim), ("accent", p.accent), ("green", p.green), ("red", p.red),
                                   ("orange", p.orange), ("purple", p.purple), ("blue", p.blue)] {
                        if style == .native && (n == "accent" || name == .darkAqua && n != "text" && n != "dim") { continue }
                        let r = ratio(over(rgb(c), base), base)
                        if r < 4.4 { bad.append("\(n) \(r)") }
                    }
                    let fill = ratio(rgb(p.onAccent), rgb(p.greenFill ?? p.green))
                    if fill < 4.4 { bad.append("green button \(fill)") }
                    check("readable colors: \(style.rawValue) \(name == .aqua ? "light" : "dark")", bad.isEmpty, bad)
                }
            }
        }
    }

    // MARK: web (fake curl, pipx, mise, port, conda)

    @MainActor private static func web() {
        let home = NSHomeDirectory(), fm = FileManager.default
        try? fm.createDirectory(atPath: home + "/web", withIntermediateDirectories: true)
        UserDefaults.standard.set(true, forKey: "githubAnonymousOnly")
        func page(_ url: String, _ body: String) {
            let name = String(url.unicodeScalars.map { $0.isASCII && ($0.properties.isAlphabetic || $0.properties.numericType != nil || $0 == ".") ? Character($0) : "_" })
            try? body.write(toFile: home + "/web/" + name, atomically: true, encoding: .utf8)
        }
        // cask 對照
        func cask(_ t: String, _ v: String, _ app: [Any], _ quit: String? = nil) -> [String: Any] {
            ["token": t, "version": v, "artifacts": [["app": app]] + (quit.map { [["uninstall": [["quit": $0]]]] } ?? [])]
        }
        let index = CaskIndex.build([
            cask("chime", "2.2.5", ["Chime.app"]), cask("chime@alpha", "3.0.0", ["Chime.app"], "com.x.chime"),
            cask("old@7", "7.9", ["Old.app"], "com.x.old7"), cask("old", "8.1", ["Old.app"]),
            cask("reader", "1.0", ["Thorium.app"], "com.reader"), cask("browser", "130.0,5", ["Thorium.app", ["target": "Thorium Browser.app"]]),
            cask("rolling", "latest", ["Rolling.app"])])
        try? JSONEncoder().encode(index).write(to: CaskIndex.indexURL)
        func hit(_ app: String, _ id: String?) -> String? { CaskIndex.lookup(appPath: "/Applications/\(app).app", bundleID: id)?.token }
        check("a stable app isn't matched to an alpha cask", hit("Chime", "com.x.chime") == "chime", hit("Chime", "com.x.chime") ?? "nil")
        check("an old paid version keeps its own cask", hit("Old", "com.x.old7") == "old@7", hit("Old", "com.x.old7") ?? "nil")
        check("a renamed cask is found by its new name only", hit("Thorium Browser", "org.b") == "browser" && hit("Thorium", "org.other") == nil,
              [hit("Thorium Browser", "org.b"), hit("Thorium", "org.other")])
        check("cask version without the build number", CaskIndex.version(token: "browser") == "130.0" && CaskIndex.version(token: "rolling") == nil)
        let b = BrewInfo.load()
        check("a renamed cask doesn't claim another app", b?.caskByPath["/Applications/Studio.app"]?.token == "studio" && b?.caskByPath["/Applications/Studio Beta.app"]?.token == "studio@beta",
              b?.caskByPath.mapValues(\.token) ?? [:])
        // 修復相依套件：只看命令列套件，App 不能算「壞掉」
        let fine = Runner.repairDependents(of: ["simdjson"])
        check("nothing is repaired when all is well", fine.count == 1 && fine[0].hasPrefix("✔") && !fm.fileExists(atPath: home + "/reinstalled"), fine)
        fm.createFile(atPath: home + "/node-broken", contents: nil)
        let fixed = Runner.repairDependents(of: ["simdjson"])
        check("a broken package is reinstalled", fixed.last?.hasPrefix("✔") == true && (try? String(contentsOfFile: home + "/reinstalled", encoding: .utf8)) == "reinstall --formula node\n", fixed)
        // 程式碼託管平台與更新來源
        page("https://api.github.com/repos/a/b/releases/latest", #"{"tag_name":"v2.1.0"}"#)
        page("https://gitee.com/api/v5/repos/a/b/releases/latest", "null")
        page("https://gitlab.com/api/v4/projects/a%2Fb/releases/permalink/latest", #"{"tag_name":"app-3.0"}"#)
        page("https://git.example/api/v1/repos/a/b/releases/latest", #"{"tag_name":"4.0"}"#)
        func latest(_ u: String) -> CodeRepo.Latest? { CodeRepo.parse(remote: u)?.latest() }
        check("GitHub release", latest("https://github.com/a/b.git") == .version("2.1.0"))
        // 關掉 GitHub 管道後，「檢查 Stackvane 的更新」不能沒查就說已是最新
        var own = Item(name: "Own", source: .selfMade, key: "own", version: "1.0")
        own.repo = CodeRepo.parse(remote: "https://github.com/a/b.git")
        Channel.disabled = [.github]
        check("a channel that is off is skipped", UpdateCheck.codeHosts([own]).0.isEmpty)
        check("asking for Stackvane's own update always looks", UpdateCheck.codeHosts([own], evenIfOff: true).0[own.id] == "2.1.0")
        Channel.disabled = []
        check("no GitHub release", latest("https://github.com/a/none") == .noRelease)
        check("Gitee without a release", latest("https://gitee.com/a/b") == .noRelease)
        check("GitLab release", latest("https://gitlab.com/a/b") == .version("3.0"))
        check("self-hosted Gitea", latest("https://git.example/a/b") == .version("4.0"))
        page("https://e.example/up/latest-mac.yml", "version: 5.1.0\nfiles:\n  - url: x.zip\n")
        page("https://j.example/v.json", #"{"mac":[{"v":"6.2"}]}"#)
        check("Electron feed", AppFeeds.latest(.electron("https://e.example/up"), installed: "1") == "5.1.0")
        // 公司的版本頁：列出所有版本的要選最高的；只給建置編號的要跟建置編號比
        page("https://v.example/list", "v1.6 v9.20 v9.3")
        page("https://v.example/build", "name 2.99 build 607")
        func vendor(_ path: String, _ pattern: String, highest: Bool? = nil, build: Bool? = nil, display: String? = nil) -> AppFeeds.Feed {
            .vendor(.init(bundleID: "t", url: "https://v.example/" + path, mode: "responseBody", pattern: pattern, highest: highest, build: build, display: display))
        }
        check("vendor list: highest version", AppFeeds.latest(vendor("list", "v([0-9.]+)", highest: true), installed: "9.3") == "9.20")
        func update(_ f: AppFeeds.Feed, _ v: String, _ b: String?) -> String? { AppFeeds.update(f, installed: v, build: b).flatMap { $0.newer ? $0.version : nil } }
        let b1 = vendor("build", "build ([0-9]+)", build: true), b2 = vendor("build", "build ([0-9]+)", build: true, display: "name ([0-9.]+)")
        check("vendor build: same build is not an update", update(b1, "2.98", "607") == nil && update(b1, "2.98", nil) == nil)
        check("vendor build: a newer build is", update(b1, "2.98", "600") == "607" && update(b2, "2.98", "600") == "2.99", [update(b1, "2.98", "600"), update(b2, "2.98", "600")])
        check("vendor build: same version, new build", update(b2, "2.99", "600") == "2.99 (607)", update(b2, "2.99", "600") ?? "nil")
        page("https://v.example/os", "v5.0 needs 99.0")
        check("vendor: a version this macOS can't run is not offered",
              update(.vendor(.init(bundleID: "t", url: "https://v.example/os", mode: "responseBody", pattern: "v([0-9.]+)", minSystem: "needs ([0-9.]+)")), "4.0", nil) == nil)
        let raw = Bundle.main.url(forResource: "vendor-recipes", withExtension: "json") ?? URL(fileURLWithPath: "Resources/vendor-recipes.json")
        let marks = (try? String(contentsOf: raw, encoding: .utf8)) ?? ""
        check("vendor recipes keep their selection rules", marks.components(separatedBy: "\"highest\": true").count > 9 && marks.components(separatedBy: "\"build\": true").count > 14)
        check("JSON feed", AppFeeds.latest(.json(url: "https://j.example/v.json", key: "mac.0.v"), installed: "1") == "6.2")
        check("a missing feed is not an update", AppFeeds.latest(.electron("https://gone.example"), installed: "1") == nil)
        func recipe(_ y: String) -> CommunityRecipe? { (MiniYAML.parse(y) as? [String: Any]).flatMap { CommunityRecipe($0) } }
        page("https://h.example/dl", "<a>App 1.9</a><a>App 1.10</a>")
        let html = recipe("id: x\ncheck:\n  type: html\n  url: https://h.example/dl\n  pattern: 'App ([0-9.]+)'\n  select: latest\n")
        check("recipe: highest version on a page", html.flatMap { RecipeEngine.latest($0, installed: "1") } == "1.10")
        page("https://api.github.com/repos/a/c/releases?per_page=30", #"[{"tag_name":"cli-9.0"},{"tag_name":"v8.0-rc","prerelease":true},{"tag_name":"v7.0"}]"#)
        let gh = recipe("id: y\ncheck:\n  type: github_releases\n  repo: a/c\n  tag_pattern: '^v'\nversion:\n  strip_prefix: v\n")
        check("recipe: the right GitHub tag", gh.flatMap { RecipeEngine.latest($0, installed: "1") } == "7.0")
        check("recipe that runs a command is refused", recipe("id: z\ncheck:\n  type: html\n  url: https://x\ninstalled_version:\n  command: rm\n") == nil)
        // 其他套件管理工具
        page("https://pypi.org/pypi/black/json", #"{"info":{"version":"24.10.0"}}"#)
        page("https://pypi.org/pypi/mine/json", #"{"message": "Not Found"}"#)   // PyPI 對不存在的套件的回答
        let px = MoreManagers.pipx(), pu = MoreManagers.pipxOutdated(px)
        page("https://pypi.org/pypi/black/json", "<html>503</html>")
        check("pipx: an error page is a failed check", MoreManagers.pipxOutdated(px).1 != nil)
        page("https://pypi.org/pypi/black/json", #"{"info":{"version":"24.10.0"}}"#)
        check("pipx", px.count == 2 && pu.0 == ["pipx:black": "24.10.0"] && pu.1 == nil, pu)
        let mi = MoreManagers.mise(), mu = MoreManagers.miseOutdated(mi)
        check("mise", mi.count == 2 && mu.0 == ["mise:node@22.1.0": "22.9.0"], mu)
        fm.createFile(atPath: home + "/mise-fails", contents: nil)
        check("a failed mise check is reported", MoreManagers.miseOutdated(mi).1 != nil)
        let po = Dictionary(MoreManagers.macPorts().map { ($0.key, $0.version) }, uniquingKeysWith: { a, _ in a })
        check("MacPorts", po == ["zlib": "1.3_0", "curl": "8.5.0_0"] && MoreManagers.portOutdated().0 == ["macports:zlib": "1.3.1_0"], po)
        check("conda lists what you asked for", Set(MoreManagers.conda().map(\.key)) == ["numpy", "python"], MoreManagers.conda().map(\.key))
    }

    /// 挑選與判斷：自動更新、付費警示、面板鍵盤、版本紀錄
    @MainActor private static func choices() {
        func item(_ key: String, _ s: Source, _ from: String, _ to: String, sudo: Bool = false) -> Item {
            var i = Item(name: key, source: s, key: key, version: from); i.latest = to
            i.update = Command(program: "/usr/bin/true", args: [], sudo: sudo); return i
        }
        let ups = [item("jq", .brewFormula, "1.7", "1.8"), item("node", .brewFormula, "22.0", "24.0"), item("firefox", .brewCask, "1.0", "1.1"),
                   item("zlib", .macports, "1.2", "1.3", sudo: true), item("alfred", .brewCask, "5.8", "6.0")]
        check("automatic updates: small developer updates only", AutoUpdate.candidates(ups, force: true).map(\.key) == ["jq"])
        check("automatic updates stay off", AutoUpdate.candidates(ups).isEmpty)
        check("paid major upgrades are flagged", ups.filter(Licenses.mayNeedNewLicense).map(\.key) == ["alfred"])
        check("a paid minor update is not", !Licenses.mayNeedNewLicense(item("alfred", .brewCask, "5.8", "5.9")))
        Store.shared.setItemsForTesting(ups)
        let p = PanelState.shared
        p.move(-1); let last = p.selected; p.move(1); check("↑ picks the last row and ↓ stops at the end", last == p.items.last?.id && p.selected == last)
        p.query = "jq"; check("a new search clears the selection", p.selected == nil && p.items.map(\.key) == ["jq"])
        p.query = ""; p.move(1); check("↓ picks the first row", p.selected == p.items.first?.id)
        let log = "# Changelog\nintro\n## 2.0\n- new\n\n---\n\n# 更新紀錄\n## 2.0\n- 新的\n"
        check("changelog in one language", DocWindow.changelogSection(log, chinese: true).hasPrefix("## 2.0\n- 新的") && !DocWindow.changelogSection(log, chinese: false).contains("新的"))
        let doc = DocWindow.render("# T\n- **b** `c` [l](https://x.y) * [open")
        check("help text", doc.string == "T\n•\tb c l * [open\n", doc.string)
    }

    // MARK: bare Mac

    /// 一台只有系統內建工具的 Mac：什麼都不該當掉或亂報
    private static func bare() {
        check("no Homebrew here", Shell.which("brew") == nil && Shell.which("npm") == nil, Shell.which("brew") ?? "")
        let items = Inventory.collect(sync: false)
        check("still lists apps", !items.isEmpty)
        check("nothing from missing tools", items.allSatisfy { ![.brewFormula, .brewCask, .npm, .cargo].contains($0.source) })
        check("no duplicate ids", Set(items.map(\.id)).count == items.count)
        let b = UpdateCheck.brew()
        check("no Homebrew is not an error", b.0.isEmpty && b.1 == nil, b)
        let n = UpdateCheck.npm()
        check("no npm is not an error", n.0.isEmpty && n.1 == nil, n)
        check("missing program", Shell.stream("no-such-program", [], onStart: { _ in }, onLine: { _ in }) == 127)
    }

    // MARK: quit

    /// 跳出真正的提醒視窗，再替使用者按按鈕
    @MainActor private static func quit() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let d = AppDelegate()
        check("nothing running: quits right away", d.applicationShouldTerminate(app) == .terminateNow)
        var i = Item(name: "Q", source: .brewCask, key: "Q", version: "1")
        i.latest = "2"; i.update = Command(program: "brew", args: ["upgrade", "x", "8"])
        Runner.shared.start([i])
        wait(5) { Runner.shared.running }
        for (button, want, name) in [(0, NSApplication.TerminateReply.terminateCancel, "first button keeps updating"), (1, .terminateNow, "second button quits")] {
            var shown = false
            let t = Timer(timeInterval: 0.5, repeats: true) { _ in
                MainActor.assumeIsolated {
                    guard let w = app.modalWindow, let v = w.contentView else { return }
                    func buttons(_ v: NSView) -> [NSButton] { v.subviews.flatMap { ($0 as? NSButton).map { [$0] } ?? buttons($0) } }
                    let titles = [L("Keep Updating"), L("Quit Anyway")]
                    guard let b = buttons(v).first(where: { $0.title == titles[button] }) else { app.abortModal(); return }
                    func texts(_ v: NSView) -> [String] { v.subviews.flatMap { [($0 as? NSTextField)?.stringValue ?? ""] + texts($0) } }
                    let t = texts(v)
                    shown = t.contains(L("Updates are still running")) && t.contains(L("Quitting now can leave an app half installed."))
                    if let p = ProcessInfo.processInfo.environment["STACKVANE_TEST_SNAPSHOT"], let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                        v.cacheDisplay(in: v.bounds, to: rep)
                        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: p))
                    }
                    b.performClick(nil)
                }
            }
            RunLoop.main.add(t, forMode: .common)
            let r = d.applicationShouldTerminate(app)
            t.invalidate()
            check("updates running: \(name)", shown && r == want, "\(shown) \(r.rawValue)")
        }
        Runner.shared.cancel()
        wait(15) { !Runner.shared.running }
    }

    // MARK: offline

    @MainActor private static func offline() {
        let s = Store.shared
        spin(1)
        s.networkChanged(false)
        s.checkForUpdates()
        check("offline: waits, no green light", s.waitingForNetwork && !s.checking && !s.confirmedUpToDate)
        check("before the first check nothing is called up to date", !s.wasChecked(.brewFormula))
        check("offline: says so", s.statusText == L("Offline: will check when reconnected"), s.statusText)
        if let p = ProcessInfo.processInfo.environment["STACKVANE_TEST_SNAPSHOT"] {
            wait(10) { !s.loading }
            let v = NSHostingView(rootView: MenuPanel(close: {}))
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: v.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
            w.contentView = v; spin(0.5)
            if let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: p + ".offline.png"))
            }
        }
        s.networkChanged(true)
        wait(50) { s.lastChecked != nil }
        check("back online: checks by itself", s.lastChecked != nil && !s.waitingForNetwork)
        check("a failed source is not called up to date", s.failedSources.contains(.npm) && !s.confirmedUpToDate, s.failedSources)
        wait(60) { !s.checkingMacOS }
        s.finishMacOS([])
        check("macOS checked", s.wasChecked(.macOS))
        s.finishMacOS(nil)
        check("a failed macOS check is not called up to date", !s.wasChecked(.macOS) && s.incomplete && !s.confirmedUpToDate)
        check("only checked sources may say up to date", !s.wasChecked(.npm) && s.wasChecked(.brewFormula), s.failedSources)
    }
}
