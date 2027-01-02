import AppKit
import CoreServices
import Security

/// 第一階段：只讀本機資料，列出所有已安裝的項目（不連網路）。
enum Inventory {
    /// 放自製 App 的資料夾（設定 › 來源 › 自製 App 資料夾），結尾有「/」；沒設定就是空字串
    static var selfMadeFolder: String {
        guard let p = UserDefaults.standard.string(forKey: "selfMadeFolder"), !p.isEmpty else { return "" }
        return p.hasSuffix("/") ? p : p + "/"
    }

    /// 一天最多下載一次的對照資料（Homebrew Cask 約 20 MB、OpenUpdater 食譜）。回傳有沒有換新。
    /// 第一次可能要半分鐘以上，所以 App 裡是先顯示清單、再在背景做這件事
    static func syncData() -> Bool {
        var cask = false, recipes = false
        Shell.parallel(2) { i in      // 可能要下載好幾分鐘，不能占住系統共用的佇列
            if i == 0 { cask = CaskIndex.refreshIfNeeded() } else { recipes = RecipeSync.syncIfNeeded() }
        }
        return cask || recipes
    }

    static func collect(sync: Bool = true) -> [Item] {
        if sync { _ = syncData() }
        let brew = BrewInfo.load()
        let jobs: [() -> [Item]] = [
            {
                let apps = apps(brew: brew)
                // 對不到 App 的 cask（字型、命令列工具，或 App 不在預設位置）也列出來
                let matched = Set(apps.filter { $0.source == .brewCask }.map(\.key))
                return apps + (brew?.casks.filter { !matched.contains($0.token) }.map(\.item) ?? [])
            },
            { brew?.formulaItems ?? [] },
            npm, pip, uvTools, cargo, goBinaries, rustup, vscode, macOS,
        ] + MoreManagers.inventoryJobs
        return uniqued(parallel(jobs))
    }

    /// 同一個項目有兩份時（例如 App 在兩個資料夾各放一份、一個 cask 裝了兩個 App），編號讓 id 不重複
    static func uniqued(_ items: [Item]) -> [Item] {
        var seen: [String: Int] = [:]
        return items.map { it in
            var x = it
            x.copy = seen[it.baseID, default: 0]
            seen[it.baseID] = x.copy + 1
            return x
        }
    }

    static func parallel(_ jobs: [() -> [Item]]) -> [Item] {
        var results = [[Item]](repeating: [], count: jobs.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: jobs.count) { i in
            let r = jobs[i]()
            lock.lock(); results[i] = r; lock.unlock()
        }
        return results.flatMap { $0 }
    }

    // MARK: - App（/Applications 等）

    static func apps(brew: BrewInfo?) -> [Item] {
        let fm = FileManager.default
        let roots = ["/Applications", Shell.home + "/Applications", "/System/Applications"]
        var bundles: [String] = []
        func walk(_ dir: String, depth: Int) {
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { return }
            for n in names where !n.hasPrefix(".") {
                let p = dir + "/" + n
                if n.hasSuffix(".app") { bundles.append(p) }
                else if depth > 0 {
                    var isDir: ObjCBool = false
                    // 有 .git 的是程式原始碼資料夾，裡面的 .app 是編譯產物，不算已安裝的 App
                    if fm.fileExists(atPath: p, isDirectory: &isDir), isDir.boolValue,
                       !fm.fileExists(atPath: p + "/.git") { walk(p, depth: depth - 1) }
                }
            }
        }
        for r in roots { walk(r, depth: 2) }

        var seen = Set<String>()
        let list = bundles.filter { seen.insert(URL(fileURLWithPath: $0).resolvingSymlinksInPath().path).inserted }
        var items = [Item?](repeating: nil, count: list.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: list.count) { i in
            let it = appItem(list[i], brew: brew)
            lock.lock(); items[i] = it; lock.unlock()
        }
        // 顯示名稱相同的 App（例如 Siri.app 和 Siri AI.app 都叫「Siri」）改用檔名，才分得出來
        var result = items.compactMap { $0 }
        let dupNames = Dictionary(grouping: result.indices, by: { result[$0].name }).filter { $0.value.count > 1 }
        for (_, idx) in dupNames {
            for i in idx {
                guard let p = result[i].path else { continue }
                let file = (p as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: "")
                if file != result[i].name { result[i].name = file }
            }
        }
        return result
    }

    /// 自製 App 的原始碼資料夾：「自製小工具/<App 名稱>」，要有 .git 和 build.sh。
    /// .git/config 裡的 origin 指向程式碼託管平台的話，也一併回傳（用來查 Release）；沒有也可以，
    /// Stackvane 會直接比對本機原始碼裡 build.sh 的 VERSION。
    static func sourceFolder(for appPath: String) -> (dir: String, repo: CodeRepo?)? {
        let fm = FileManager.default
        let name = ((appPath as NSString).lastPathComponent as NSString).deletingPathExtension
        let base = selfMadeFolder
        guard !base.isEmpty else { return nil }
        let dir = base + name
        guard fm.fileExists(atPath: dir + "/.git"), fm.fileExists(atPath: dir + "/build.sh") else { return nil }
        guard let cfg = try? String(contentsOfFile: dir + "/.git/config", encoding: .utf8) else { return (dir, nil) }
        var inOrigin = false
        for line in cfg.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if line.hasPrefix("[") { inOrigin = line == "[remote \"origin\"]"; continue }
            guard inOrigin, line.hasPrefix("url") else { continue }
            let url = line.split(separator: "=", maxSplits: 1).last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            if let repo = CodeRepo.parse(remote: url) { return (dir, repo) }
        }
        return (dir, nil)
    }

    /// 原始碼資料夾裡「已 commit」的版本：讀 HEAD 的 build.sh 裡 VERSION="…"。
    /// 只看 commit 過的內容，還在改、沒 commit 的東西不算新版。
    static func committedVersion(in dir: String) -> String? {
        let r = Shell.run("git", ["-C", dir, "show", "HEAD:build.sh"], timeout: 15)
        guard r.code == 0 else { return nil }
        for line in r.out.split(separator: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("VERSION=") else { continue }
            let v = t.dropFirst(8).trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
            if let f = v.first, f.isNumber { return v }
        }
        return nil
    }

    /// 更新自製 App：用原始碼資料夾裡「已 commit」的最新程式碼重新編譯 → 換掉已安裝的 App。
    /// - 有上游（origin）時先 git fetch；上游比本機新（本機沒有分岔）就用上游的版本。
    /// - 不會動原始碼資料夾的工作區和分支：用 git archive 匯出到暫存資料夾，在那裡跑專案自己的 build.sh。
    /// - 新編好的 App 必須跟已安裝的用同一張憑證簽名（例如本機的「Local Code Signing」），否則不換。
    /// - 更新 Stackvane 自己時（$3 = self）：編好後交給一個背景小程式，等 Stackvane 結束再換掉並重新打開。
    /// 參數：$1 = 已安裝的 App，$2 = 原始碼資料夾，$3 = self（只有 Stackvane 自己）
    static let stackvaneRepo = "https://github.com/jackie30O7/Stackvane"

    static let selfMadeUpdateScript = #"""
    set -e
    APP="$1"; SRC="$2"; SELF="${3:-}"
    export GIT_TERMINAL_PROMPT=0
    TMP=$(mktemp -d "${TMPDIR:-/tmp}/stackvane-build.XXXXXX")
    trap 'rm -rf "$TMP"' EXIT
    req() { codesign -d -r- "$1" 2>&1 | sed -n 's/^designated => //p'; }
    case "$SRC" in
    https://github.com/*.zip)
        # 沒有原始碼（從 .dmg 安裝的）：下載 GitHub Release 的 zip，簽章要跟已安裝的一模一樣才換
        echo "Downloading $SRC…"
        curl -fsSL --proto =https --proto-redir =https -o "$TMP/app.zip" -- "$SRC"
        mkdir "$TMP/x" && ditto -x -k "$TMP/app.zip" "$TMP/x"
        NEW="$TMP/x/$(basename "$APP")"
        [ -d "$NEW" ] || { echo "error: the download does not contain $(basename "$APP")"; exit 1; }
        codesign --verify --deep --strict "$NEW" || { echo "error: the download's signature is broken; not replacing the app"; exit 1; }
        OLDREQ=$(req "$APP"); NEWREQ=$(req "$NEW")
        if [ -z "$OLDREQ" ] || [ "$OLDREQ" != "$NEWREQ" ]; then
            echo "error: the download is not signed like the installed app; not replacing it"
            exit 1
        fi
        ;;
    *)
    cd "$SRC"
    REV=HEAD
    if git rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
        echo "Fetching the latest code…"
        if git fetch --quiet; then
            if git merge-base --is-ancestor HEAD '@{u}'; then REV='@{u}'; fi
        else
            echo "warning: couldn't fetch; building the local code"
        fi
    fi
    SHA=$(git rev-parse "$REV")
    echo "Exporting commit $(git rev-parse --short "$SHA")…"
    git archive "$SHA" | tar -x -C "$TMP"
    cd "$TMP"
    echo "Compiling…"
    bash build.sh
    NEW="$TMP/$(basename "$APP")"
    [ -d "$NEW" ] || { echo "error: build.sh did not produce $(basename "$APP")"; exit 1; }
    # 同一張憑證才換（跟 Hopsheet 內建更新程式的做法一樣），權限才不會掉
    OLDREQ=$(req "$APP"); NEWREQ=$(req "$NEW")
    if printf '%s' "$OLDREQ" | grep -q 'certificate leaf' && [ "$OLDREQ" != "$NEWREQ" ]; then
        echo "error: the new build is not signed with the same certificate as the installed app; not replacing it"
        exit 1
    fi
    ;;
    esac
    VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$NEW/Contents/Info.plist")
    LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    echo "Installing…"
    # 先把舊的移到旁邊，新的放好才刪；放不進去就把舊的移回來，App 不會憑空消失
    SWAP='
        rm -rf "$APP.stackvane-old"
        if mv "$APP" "$APP.stackvane-old"; then
            if mv "$APP.stackvane-new" "$APP"; then rm -rf "$APP.stackvane-old"; OK=1
            else mv "$APP.stackvane-old" "$APP"; OK=0; fi
        else OK=0; fi
        [ "$OK" = 1 ] || rm -rf "$APP.stackvane-new"'
    rm -rf "$APP.stackvane-new"
    # 複製到一半失敗（例如磁碟滿了）：不留下半份
    ditto "$NEW" "$APP.stackvane-new" || { rm -rf "$APP.stackvane-new"; echo "error: could not copy the new version; the old version was kept"; exit 1; }
    if [ "$SELF" = self ]; then
        PID=$PPID
        case "$(ps -p "$PID" -o comm= 2>/dev/null)" in */Stackvane) ;; *) PID="";; esac
        nohup /bin/bash -c '
            APP="$1"; PID="$2"
            sleep 2
            # Stackvane 可能還在做 Homebrew 收尾（修復相依套件、清理）：等它沒有在執行別的指令再關
            QUIET=0
            for i in $(seq 1 900); do
                [ -n "$PID" ] || break
                if pgrep -P "$PID" >/dev/null; then QUIET=0; else QUIET=$((QUIET + 1)); fi
                [ "$QUIET" -ge 2 ] && break
                sleep 1
            done
            if [ -n "$PID" ]; then
                kill "$PID" 2>/dev/null || true
                for i in $(seq 1 40); do kill -0 "$PID" 2>/dev/null || break; sleep 0.25; done
            fi
            eval "$4"
            "$3" -f "$APP" 2>/dev/null || true
            open "$APP"
        ' stackvane-swap "$APP" "$PID" "$LSREG" "$SWAP" >/dev/null 2>&1 </dev/null &
        echo "Done: $VER (Stackvane restarts in a moment)"
        exit 0
    fi
    EXE=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$APP.stackvane-new/Contents/Info.plist")
    WAS=0
    # 只結束要換掉的這一份：別的位置可能有同名的程式正在執行
    # 路徑可能經過捷徑（/var 其實是 /private/var），兩種寫法都比對
    RUN1="$APP/Contents/MacOS/$EXE"; RUN2="$(cd "$APP" && pwd -P)/Contents/MacOS/$EXE"
    running() { LC_ALL=en_US.UTF-8 ps -axo pid=,comm= | while read -r P C; do if [ "$C" = "$RUN1" ] || [ "$C" = "$RUN2" ]; then echo "$P"; fi; done; }
    PIDS=$(running)
    if [ -n "$PIDS" ]; then
        WAS=1
        echo "Quitting $EXE…"
        kill $PIDS 2>/dev/null || true
        for i in $(seq 1 20); do [ -n "$(running)" ] || break; sleep 0.5; done
    fi
    eval "$SWAP"
    "$LSREG" -f "$APP" 2>/dev/null || true
    if [ "$WAS" = 1 ]; then open "$APP"; fi
    if [ "$OK" != 1 ]; then echo "error: could not replace $APP; the old version was kept"; exit 1; fi
    echo "Done: $VER"
    """#

    static func appItem(_ path: String, brew: BrewInfo?) -> Item? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        // 不能用 Bundle(path:)：它會記住第一次讀到的內容，App 更新後還是回傳舊版本
        let info = CFBundleCopyInfoDictionaryInDirectory(URL(fileURLWithPath: path) as CFURL) as? [String: Any] ?? [:]
        let version = (info["CFBundleShortVersionString"] as? String) ?? (info["CFBundleVersion"] as? String) ?? "—"
        var name = FileManager.default.displayName(atPath: path)
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        let signer = Signing.signer(of: path)
        let copyright = Signing.cleanCopyright(info["NSHumanReadableCopyright"] as? String)
        let bundleID = info["CFBundleIdentifier"] as? String ?? ""

        var item = Item(name: name, source: .manual, key: path, version: version, path: path)
        item.detail = bundleID

        let realPath = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        if Setapp.owns(path: path, bundleID: bundleID) {
            // Setapp 的 App 由 Setapp 自己更新（預設每 30 分鐘檢查），Stackvane 不碰
            item.source = .setapp
            item.managedBy = L("Managed by Setapp, which updates it by itself")
            item.homepage = "https://setapp.com"
        } else if let cask = brew?.caskByPath[path] ?? brew?.caskByBundleID[bundleID] {
            item.source = .brewCask
            item.mayAskPassword = cask.needsPassword
            item.key = cask.token
            item.homepage = cask.homepage
            item.downloadURL = cask.url
            item.detail = cask.desc
            item.update = Command(program: "brew", args: ["upgrade", "--cask", "--greedy", cask.token])
            // Stackvane 自己：Homebrew 換 App 前會先關掉它，正在執行的更新就會中斷，所以用內建的更新方式
            if bundleID == "local.stackvane" { item.mayAskPassword = false; updateFromRelease(&item, path: path) }
        } else if FileManager.default.fileExists(atPath: path + "/Contents/_MASReceipt/receipt") {
            item.source = .appStore
            if let id = appStoreID(path) {
                item.key = String(id)
                item.homepage = "https://apps.apple.com/app/id\(id)"
                item.update = Command(program: "mas", args: ["upgrade", String(id)], sudo: true)
            }
        } else if realPath.hasPrefix("/System/") || (signer == .apple && bundleID.hasPrefix("com.apple.")) {
            item.source = .apple
        } else if (!selfMadeFolder.isEmpty && path.hasPrefix(selfMadeFolder)) || signer == .local {
            item.source = .selfMade
            if let s = sourceFolder(for: path) {
                item.sourceDir = s.dir
                item.repo = s.repo
                if let r = s.repo { item.homepage = r.web }
                // Stackvane 自己也可以：腳本編好後，等 Stackvane 結束再換掉並重新打開
                var args = ["-c", selfMadeUpdateScript, "stackvane-update", path, s.dir]
                if bundleID == "local.stackvane" { args.append("self") }
                item.update = Command(program: "/bin/bash", args: args)
            } else if bundleID == "local.stackvane" {
                updateFromRelease(&item, path: path)   // 從 .dmg 安裝、電腦上沒有原始碼
            }
        } else if FileManager.default.fileExists(atPath: path + "/Contents/Frameworks/Sparkle.framework") {
            item.detail = L("Updates itself (Sparkle)")
            item.updatesItself = true
        }

        switch signer {
        case .developer(let name): item.vendor = name
        case .apple: item.vendor = "Apple"
        case .local: item.vendor = L("Self-made (local signature)")
        case .appStore, .unsigned: item.vendor = copyright ?? (signer == .unsigned ? L("Unsigned") : "")
        }
        if item.source == .appStore, let c = copyright { item.vendor = c }
        if item.source == .brewCask || item.source == .manual { item.notesPage = RecipeSync.recipe(bundleID: bundleID)?.changelog }
        if item.source == .manual, let f = AppFeeds.feed(bundleID: bundleID, appPath: path, plist: info) {
            item.feed = f.0
            item.downloadPage = f.download ?? item.homepage
            // 食譜指定了已安裝版本的讀法（例如 Info.plist 的版本格式跟上游不同）
            if case .recipe(let r) = f.0, let v = r.installedVersion(plist: info) { item.version = v }
        }
        return item
    }

    /// Stackvane 自己：查 GitHub Release，下載 Stackvane.zip 來更新
    private static func updateFromRelease(_ item: inout Item, path: String) {
        guard let repo = CodeRepo.parse(remote: stackvaneRepo) else { return }
        item.repo = repo
        item.homepage = repo.web
        item.update = Command(program: "/bin/bash", args: ["-c", selfMadeUpdateScript, "stackvane-update", path,
                                                            stackvaneRepo + "/releases/latest/download/Stackvane.zip", "self"])
    }

    static func appStoreID(_ path: String) -> Int? {
        guard let md = MDItemCreate(nil, path as CFString),
              let v = MDItemCopyAttribute(md, "kMDItemAppStoreAdamID" as CFString) else { return nil }
        return (v as? NSNumber)?.intValue
    }

    // MARK: - npm 全域

    static func npm() -> [Item] {
        guard Shell.which("npm") != nil else { return [] }
        let r = Shell.run("npm", ["ls", "-g", "--depth=0", "--json"], timeout: 60)
        guard let obj = json(r.out) as? [String: Any],
              let deps = obj["dependencies"] as? [String: Any] else { return [] }
        let root = Shell.run("npm", ["root", "-g"], timeout: 30).out.trimmingCharacters(in: .whitespacesAndNewlines)
        return deps.compactMap { name, v in
            guard let d = v as? [String: Any], let ver = d["version"] as? String else { return nil }
            var it = Item(name: name, source: .npm, key: name, version: ver)
            if let pkg = json(try? String(contentsOfFile: root + "/" + name + "/package.json", encoding: .utf8)) as? [String: Any] {
                it.detail = pkg["description"] as? String ?? ""
                it.homepage = pkg["homepage"] as? String
                if let a = pkg["author"] as? String { it.vendor = a.replacingOccurrences(of: #"\s*[<(].*$"#, with: "", options: .regularExpression) }
                else if let a = pkg["author"] as? [String: Any] { it.vendor = a["name"] as? String ?? "" }
            }
            if it.vendor.isEmpty { it.vendor = "npm" }
            it.path = root + "/" + name
            it.update = Command(program: "npm", args: ["install", "-g", name + "@latest"])
            return it
        }
    }

    // MARK: - pip（Homebrew 的 Python）

    static func pip() -> [Item] {
        guard Shell.which("pip3") != nil else { return [] }
        let r = Shell.run("pip3", ["list", "--format=json", "--disable-pip-version-check"], timeout: 60)
        guard let arr = json(r.out) as? [[String: Any]] else { return [] }
        let brewPython = Shell.which("pip3")?.hasPrefix("/opt/homebrew") == true || Shell.which("pip3")?.hasPrefix("/usr/local") == true
        return arr.compactMap { d in
            guard let name = d["name"] as? String, let ver = d["version"] as? String else { return nil }
            var it = Item(name: name, source: .pip, key: name, version: ver, vendor: "PyPI")
            it.homepage = "https://pypi.org/project/\(name)/"
            if brewPython {
                // Homebrew 的 Python 不允許直接用 pip 改全域套件（PEP 668），跟著 Homebrew 更新
                it.managedBy = L("Managed by Homebrew's Python; updated together with Homebrew")
                it.detail = it.managedBy!
            }
            return it
        }
    }

    // MARK: - uv tool

    static func uvTools() -> [Item] {
        guard Shell.which("uv") != nil else { return [] }
        let r = Shell.run("uv", ["tool", "list"], timeout: 60)
        return r.out.split(separator: "\n").compactMap { line in
            guard !line.hasPrefix("-"), !line.hasPrefix(" ") else { return nil }
            let parts = line.split(separator: " ")
            guard parts.count >= 2, parts[1].hasPrefix("v") else { return nil }
            let name = String(parts[0])
            var it = Item(name: name, source: .uv, key: name, version: String(parts[1].dropFirst()), vendor: "PyPI")
            it.homepage = "https://pypi.org/project/\(name)/"
            it.update = Command(program: "uv", args: ["tool", "upgrade", name])
            return it
        }
    }

    // MARK: - cargo install

    static func cargo() -> [Item] {
        guard Shell.which("cargo") != nil else { return [] }
        let r = Shell.run("cargo", ["install", "--list"], timeout: 60)
        return r.out.split(separator: "\n").compactMap { line in
            guard !line.hasPrefix(" "), line.hasSuffix(":") else { return nil }
            let parts = line.dropLast().split(separator: " ")
            guard parts.count >= 2, parts[1].hasPrefix("v") else { return nil }
            let name = String(parts[0])
            var it = Item(name: name, source: .cargo, key: name, version: String(parts[1].dropFirst()), vendor: "crates.io")
            // 「name v1.0 (https://github.com/…)」：從 Git 或本機資料夾裝的，不能換成 crates.io 上的同名套件
            if parts.count > 2 { it.vendor = "Cargo"; it.detail = parts.dropFirst(2).joined(separator: " "); return it }
            it.homepage = "https://crates.io/crates/\(name)"
            it.update = Command(program: "cargo", args: ["install", name])
            return it
        }
    }

    // MARK: - go install

    static func goBinaries() -> [Item] {
        guard Shell.which("go") != nil else { return [] }
        var dir = Shell.run("go", ["env", "GOBIN"], timeout: 30).out.trimmingCharacters(in: .whitespacesAndNewlines)
        if dir.isEmpty {
            let gopath = Shell.run("go", ["env", "GOPATH"], timeout: 30).out.trimmingCharacters(in: .whitespacesAndNewlines)
            dir = (gopath.split(separator: ":").first.map(String.init) ?? Shell.home + "/go") + "/bin"
        }
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return [] }
        return Inventory.parallel(names.filter { !$0.hasPrefix(".") }.map { n in {
            let r = Shell.run("go", ["version", "-m", dir + "/" + n], timeout: 30)
            var pkg = "", module = "", ver = ""
            for line in r.out.split(separator: "\n") {
                let cols = line.trimmingCharacters(in: .whitespaces).split(separator: "\t").map(String.init)
                if cols.first == "path", cols.count >= 2 { pkg = cols[1] }
                if cols.first == "mod", cols.count >= 3 { module = cols[1]; ver = cols[2] }
            }
            guard !pkg.isEmpty else { return [] }
            var it = Item(name: n, source: .go, key: pkg, version: ver.hasPrefix("v") ? String(ver.dropFirst()) : ver)
            it.module = module.isEmpty ? pkg : module
            it.detail = pkg
            it.vendor = vendorFromModule(module.isEmpty ? pkg : module)
            it.homepage = "https://pkg.go.dev/" + pkg
            it.path = dir + "/" + n
            it.update = Command(program: "go", args: ["install", pkg + "@latest"])
            return [it]
        } })
    }

    static func vendorFromModule(_ m: String) -> String {
        let p = m.split(separator: "/").map(String.init)
        if p.first == "github.com", p.count >= 2 { return p[1] }
        if p.first == "golang.org" { return "The Go Authors" }
        return p.first ?? m
    }

    // MARK: - rustup

    static func rustup() -> [Item] {
        guard Shell.which("rustup") != nil else { return [] }
        let r = Shell.run("rustup", ["toolchain", "list"], timeout: 30)
        return r.out.split(separator: "\n").compactMap { line in
            guard let tc = line.split(separator: " ").first.map(String.init), !tc.isEmpty,
                  !line.lowercased().contains("no installed toolchains") else { return nil }
            let v = Shell.run("rustup", ["run", tc, "rustc", "--version"], timeout: 30).out
            let ver = v.split(separator: " ").dropFirst().first.map(String.init) ?? "—"
            var it = Item(name: tc, source: .rustup, key: tc, version: ver, vendor: "The Rust Project")
            it.detail = line.contains("default") ? L("Default toolchain") : ""
            it.homepage = "https://www.rust-lang.org/"
            it.update = Command(program: "rustup", args: ["update", tc])
            return it
        }
    }

    // MARK: - VS Code 擴充套件

    static func vscode() -> [Item] {
        let file = Shell.home + "/.vscode/extensions/extensions.json"
        guard let arr = json(try? String(contentsOfFile: file, encoding: .utf8)) as? [[String: Any]] else { return [] }
        return arr.compactMap { e in
            guard let ident = e["identifier"] as? [String: Any], let id = ident["id"] as? String,
                  let ver = e["version"] as? String else { return nil }
            let meta = e["metadata"] as? [String: Any] ?? [:]
            var it = Item(name: id, source: .vscode, key: id, version: ver)
            it.vendor = meta["publisherDisplayName"] as? String ?? String(id.split(separator: ".").first ?? "")
            it.homepage = "https://marketplace.visualstudio.com/items?itemName=\(id)"
            if let loc = (e["location"] as? [String: Any])?["path"] as? String {
                it.path = loc
                if let pkg = json(try? String(contentsOfFile: loc + "/package.json", encoding: .utf8)) as? [String: Any] {
                    if let dn = pkg["displayName"] as? String, !dn.hasPrefix("%") { it.name = dn }
                    if let d = pkg["description"] as? String, !d.hasPrefix("%") { it.detail = d }
                }
            }
            it.isDependency = false
            it.update = Command(program: "code", args: ["--install-extension", id, "--force"])
            return it
        }
    }

    // MARK: - macOS 本身

    static func macOS() -> [Item] {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let ver = "\(v.majorVersion).\(v.minorVersion)" + (v.patchVersion > 0 ? ".\(v.patchVersion)" : "")
        var it = Item(name: "macOS", source: .macOS, key: "macOS", version: ver, vendor: "Apple")
        it.detail = L("System updates are installed in System Settings › General › Software Update")
        return [it]
    }

    static func json(_ s: String?) -> Any? {
        guard let d = s?.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }
}

// MARK: - Homebrew

struct BrewInfo {
    struct Cask {
        var token, name, desc, version: String
        var homepage: String?
        var url: String?
        var needsPassword = false   // 用 pkg 安裝程式、或解除安裝要動到系統：Homebrew 會叫 sudo
        /// 沒有對到任何 App 時，用 cask 本身的資料列一項
        var item: Item {
            var it = Item(name: name, source: .brewCask, key: token, version: version)
            it.detail = desc; it.homepage = homepage; it.downloadURL = url; it.vendor = BrewInfo.host(homepage)
            it.update = Command(program: "brew", args: ["upgrade", "--cask", "--greedy", token])
            it.mayAskPassword = needsPassword
            return it
        }
    }
    var formulaItems: [Item] = []
    var casks: [Cask] = []
    var caskByPath: [String: Cask] = [:]
    var caskByBundleID: [String: Cask] = [:]

    private static let lock = NSLock()
    private static var last: BrewInfo?

    /// 讀不到時（例如 Homebrew 正忙）沿用上次的結果，套件和 App 才不會突然從清單消失或換了來源
    static func load() -> BrewInfo? {
        guard Shell.which("brew") != nil else { return nil }
        let fresh = read()
        lock.lock(); defer { lock.unlock() }
        if let fresh { last = fresh } else { Log.info("brew info failed, keeping the last list") }
        return last
    }

    private static func read() -> BrewInfo? {
        let r = Shell.run("brew", ["info", "--json=v2", "--installed"], timeout: 180)
        guard let obj = Inventory.json(r.out) as? [String: Any] else { return nil }
        var info = BrewInfo()

        for f in obj["formulae"] as? [[String: Any]] ?? [] {
            guard let name = f["name"] as? String,
                  let inst = (f["installed"] as? [[String: Any]])?.last else { continue }
            var it = Item(name: name, source: .brewFormula, key: name, version: inst["version"] as? String ?? "—")
            it.detail = f["desc"] as? String ?? ""
            it.homepage = f["homepage"] as? String
            it.downloadURL = ((f["urls"] as? [String: Any])?["stable"] as? [String: Any])?["url"] as? String
            it.vendor = host(it.homepage)
            it.isDependency = !(inst["installed_on_request"] as? Bool ?? true)
            it.update = Command(program: "brew", args: ["upgrade", "--formula", f["full_name"] as? String ?? name])   // 第三方 tap 的要用全名
            info.formulaItems.append(it)
        }

        for c in obj["casks"] as? [[String: Any]] ?? [] {
            guard let token = c["token"] as? String else { continue }
            var cask = Cask(token: token, name: (c["name"] as? [String])?.first ?? token,
                            desc: c["desc"] as? String ?? "", version: c["installed"] as? String ?? "—",
                            homepage: c["homepage"] as? String, url: c["url"] as? String)
            // 最新的 cask 定義可能已經換了 App 名稱（例如 Alfred 5 → Alfred 6），
            // 所以也讀安裝當時的紀錄 INSTALL_RECEIPT.json
            var artifacts = c["artifacts"] as? [[String: Any]] ?? []
            artifacts += receiptArtifacts(token)
            for a in artifacts {
                // 用安裝程式（pkg）裝的 App 沒有路徑紀錄，下面改用解除安裝資訊裡的 App 識別碼對照
                if a["pkg"] != nil { cask.needsPassword = true }
                for u in a["uninstall"] as? [[String: Any]] ?? [] {
                    if u["pkgutil"] != nil || u["launchctl"] != nil || u["kext"] != nil || u["early_script"] != nil { cask.needsPassword = true }
                }
            }
            for a in artifacts {
                for u in a["uninstall"] as? [[String: Any]] ?? [] {
                    if let q = u["quit"] as? String { info.caskByBundleID[q] = cask }
                    for q in u["quit"] as? [String] ?? [] { info.caskByBundleID[q] = cask }
                }
                if let target = a["target"] as? String, a["app"] != nil { info.caskByPath[target] = cask }
                if let list = a["app"] as? [Any] {
                    for s in CaskIndex.installedNames(list) where !s.hasPrefix("/") { info.caskByPath["/Applications/" + s] = cask }
                }
            }
            info.casks.append(cask)
        }
        return info
    }

    static func receiptArtifacts(_ token: String) -> [[String: Any]] {
        for prefix in ["/opt/homebrew", "/usr/local"] {
            let f = "\(prefix)/Caskroom/\(token)/.metadata/INSTALL_RECEIPT.json"
            if let d = Inventory.json(try? String(contentsOfFile: f, encoding: .utf8)) as? [String: Any] {
                return d["uninstall_artifacts"] as? [[String: Any]] ?? []
            }
        }
        return []
    }

    static func host(_ url: String?) -> String {
        guard let url, let h = URL(string: url)?.host else { return "" }
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }
}

// MARK: - 程式簽章 → 提供商

enum Signer: Equatable {
    case developer(String), apple, appStore, local, unsigned
}

enum Signing {
    static func signer(of path: String) -> Signer {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess,
              let code else { return .unsigned }
        var dict: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &dict) == errSecSuccess,
              let info = dict as? [String: Any],
              let certs = info[kSecCodeInfoCertificates as String] as? [SecCertificate],
              let leaf = certs.first,
              let summary = SecCertificateCopySubjectSummary(leaf) as String? else { return .unsigned }
        switch summary {
        case "Software Signing", "macOS Software Signing", "Apple Code Signing Certification Authority": return .apple
        case "Apple Mac OS Application Signing": return .appStore
        case "Local Code Signing": return .local
        default:
            // 「Developer ID Application: Docker Inc (9BNSXJN65R)」→「Docker Inc」
            var s = summary
            if let r = s.range(of: ": ") { s = String(s[r.upperBound...]) }
            s = s.replacingOccurrences(of: #"\s*\([A-Z0-9]{10}\)$"#, with: "", options: .regularExpression)
            return .developer(s)
        }
    }

    /// 開發者的 Team ID（Developer ID 簽章才有，例如 Docker 的 9BNSXJN65R）
    static func teamID(of path: String) -> String? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess,
              let code else { return nil }
        var dict: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &dict) == errSecSuccess,
              let info = dict as? [String: Any] else { return nil }
        return info[kSecCodeInfoTeamIdentifier as String] as? String
    }

    /// 「Copyright © 2003–2025 Apple Inc. All rights reserved.」→「Apple Inc.」
    static func cleanCopyright(_ s: String?) -> String? {
        guard var s, !s.isEmpty else { return nil }
        s = s.components(separatedBy: .newlines).first ?? s
        for pattern in [#"(?i)all rights reserved\.?"#, #"(?i)copyright"#, "©", #"(?i)\(c\)"#,
                        #"\d{4}\s*[-–~]\s*\d{4}"#, #"\d{4}"#] {
            s = s.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: " ,.;-–").union(.whitespaces))
        if s.hasSuffix("Inc") || s.hasSuffix("Ltd") || s.hasSuffix("Co") { s += "." }
        return s.isEmpty ? nil : s
    }
}
