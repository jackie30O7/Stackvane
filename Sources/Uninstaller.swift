import AppKit

/// 解除安裝 App：找出它留在電腦上的檔案，讓使用者確認後移到垃圾桶。
///
/// 找的依據（由準到不準）：
/// 1. App 的識別碼（含內附的小工具、延伸功能）、簽章裡宣告的共用資料夾、開機項目指向的程式
/// 2. Homebrew cask 的 zap 清單（社群整理過的殘留位置；不是用 Homebrew 裝的 App 也查得到）
/// 3. 名稱完全相同的資料夾
/// 只看檔名和 plist，不讀內容。其他已安裝的 App 也可能在用的，列出來但不預先勾選。
enum Uninstaller {
    /// 一個 App 會用哪些名字在電腦上留下檔案
    struct Trace: Equatable {
        var path: String
        var ids: [String]          // 小寫；第一個是 App 自己的
        var names: [String]        // 小寫
        var parts: [String] = []   // 小寫；內附元件的識別碼，跟 App 的不像（例如 LINE.AudioService）。只用來認它自己的沙盒資料夾
        var executable = ""
        var groups: [String] = []  // 小寫；簽章裡宣告的共用資料夾
        var team = ""              // 小寫

        /// 識別碼裡的公司名稱：com.google.chrome → google
        var vendor: String? { ids.first.flatMap { let c = $0.split(separator: "."); return c.count >= 3 && c[1].count >= 3 ? String(c[1]) : nil } }
        /// 公司資料夾裡會用的名稱：Google Chrome 在 Google 裡面叫 Chrome
        var productNames: [String] {
            var n = names
            if let v = vendor {
                n += names.filter { $0.hasPrefix(v + " ") }.map { String($0.dropFirst(v.count + 1)) }
                if let last = ids.first?.split(separator: ".").last { n.append(String(last)) }
            }
            return n.filter { $0.count >= 3 && !Uninstaller.commonNames.contains($0) }
        }
    }

    struct Leftover: Identifiable, Equatable {
        enum Reason { case own, maybe, shared }
        /// 為什麼認為它屬於這個 App
        enum Why: String, CaseIterable {
            case id, name, company, group, team, component, runs, link, crash, zap, download
            var text: String {
                switch self {
                case .id: L("Named with the app's identifier")
                case .name: L("Has the same name as the app")
                case .company: L("In the developer's folder, named after the app")
                case .group: L("Listed in the app's signature")
                case .team: L("From the same developer")
                case .component: L("Belongs to a component inside the app")
                case .runs: L("Starts a program inside the app")
                case .link: L("A shortcut into the app")
                case .crash: L("Crash report from the app")
                case .zap: L("On Homebrew's cleanup list for this app")
                case .download: L("Installer downloaded by Homebrew")
                }
            }
        }
        var path: String
        var reason: Reason
        var why = Why.id
        var data = Keepsakes.Verdict.none      // 有沒有拿不回來的資料
        var keep: Bool { data == .found }
        /// 沒辦法確認有沒有重要資料的原因
        var unchecked: String? {
            switch data {
            case .noAccess: L("Not checked for important data: Stackvane has no permission to look inside")
            case .tooMany: L("Not checked for important data: it has too many files")
            case .none, .found: nil
            }
        }
        var size: Int64?           // nil：沒有權限，或還沒算
        var id: String { path }
        /// 預先勾選：確定是它的，而且確定刪了不會少掉重要的資料
        var preselected: Bool { reason == .own && data == .none }
        /// 顯示用的名稱：Homebrew 下載檔前面有一長串代碼
        var title: String {
            let n = (path as NSString).lastPathComponent
            guard why == .download, let r = n.range(of: "--"), n[..<r.lowerBound].count == 64 else { return n }
            return String(n[r.upperBound...])
        }
    }

    /// 要找的地方。測試時換成暫時的資料夾
    struct Places {
        var home = Shell.home
        var root = ""              // 「/Library」前面加什麼
        var temp: [String] = [_CS_DARWIN_USER_CACHE_DIR, _CS_DARWIN_USER_TEMP_DIR].compactMap { name in
            var b = [CChar](repeating: 0, count: 1024)
            guard confstr(name, &b, b.count) > 0 else { return nil }
            let s = String(cString: b)
            return s.hasSuffix("/") ? String(s.dropLast()) : s
        }
        var library: String { home + "/Library" }
        var systemLibrary: String { root + "/Library" }
    }

    // MARK: 認識 App

    /// 這些名稱太普通，不能拿來認資料夾
    static let commonNames: Set<String> = ["app", "apps", "electron", "launcher", "helper", "updater", "update", "installer", "java", "python", "player",
                                           "browser", "client", "desktop", "agent", "data", "cache", "logs", "default", "user", "main", "apple", "google", "microsoft", "adobe",
                                           "mozilla", "homebrew", "crashreporter", "diagnosticreports", "stackvane"]

    static func trace(_ app: String) -> Trace? {
        // iPhone、iPad 的 App 包在 Wrapper 裡
        let wrapped = list(app + "/Wrapper").first { $0.hasSuffix(".app") }.flatMap { plist("\(app)/Wrapper/\($0)/Info.plist") }
        guard let info = plist(app + "/Contents/Info.plist") ?? wrapped else { return nil }
        let main = (info["CFBundleIdentifier"] as? String ?? "").lowercased()
        var ids = [main].filter { usable(id: $0) }, parts: [String] = []
        for sub in ["Contents/Library/LoginItems", "Contents/PlugIns", "Contents/XPCServices", "Contents/Helpers", "Contents/Frameworks",
                    "Contents/Extensions", "Contents/MacOS", "Contents/Resources", "Contents/Library/SystemExtensions"] {
            for f in list(app + "/" + sub) where ["app", "appex", "xpc", "systemextension"].contains((f as NSString).pathExtension) {
                guard let id = (plist("\(app)/\(sub)/\(f)/Contents/Info.plist")?["CFBundleIdentifier"] as? String)?.lowercased(), usable(id: id) else { continue }
                // 內附的共用元件（例如 Sparkle）別的 App 也有，只收明顯屬於這個 App 的
                if !main.isEmpty && matches(id, main) || sub.hasSuffix("LoginItems") || f.hasSuffix(".appex") { ids.append(id) }
                else { parts.append(id) }
            }
        }
        for k in (info["SMPrivilegedExecutables"] as? [String: Any] ?? [:]).keys where usable(id: k.lowercased()) { ids.append(k.lowercased()) }
        let exe = info["CFBundleExecutable"] as? String ?? ""
        let names = [((app as NSString).lastPathComponent as NSString).deletingPathExtension, info["CFBundleName"] as? String, info["CFBundleDisplayName"] as? String, exe]
            .compactMap { $0?.lowercased() }.filter { $0.count >= 3 && !commonNames.contains($0) && !$0.contains("/") }
        let s = signature(app)
        return Trace(path: app, ids: unique(ids), names: unique(names), parts: unique(parts), executable: exe, groups: s.groups.map { $0.lowercased() }, team: s.team.lowercased())
    }

    private static func usable(id: String) -> Bool {
        id.count >= 6 && id.contains(".") && !id.hasPrefix("com.apple.") && !id.hasPrefix("org.sparkle-project") && !id.contains("/")
    }

    private static func signature(_ app: String) -> (team: String, groups: [String]) {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: app) as CFURL, [], &code) == errSecSuccess, let code else { return ("", []) }
        var d: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &d) == errSecSuccess, let info = d as? [String: Any] else { return ("", []) }
        let ent = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        return (info[kSecCodeInfoTeamIdentifier as String] as? String ?? "", ent?["com.apple.security.application-groups"] as? [String] ?? [])
    }

    // MARK: 比對

    /// 檔名是不是這個識別碼的：完全相同，或後面接著「.」「-」「_」（com.foo.app.plist、com.foo.app-helper）
    static func matches(_ name: String, _ id: String) -> Bool {
        guard name.hasPrefix(id) else { return false }
        guard let next = name.dropFirst(id.count).first else { return true }
        return ".-_".contains(next)
    }

    /// 名稱相同；大小寫、空格、「-」「_」不算
    static func same(_ a: String, _ b: String) -> Bool {
        func plain(_ s: String) -> String { s.lowercased().filter { !" -_".contains($0) } }
        return plain(a) == plain(b)
    }

    /// 去掉共用資料夾前面的「group.」或 10 個字的開發者代號
    static func ungrouped(_ name: String) -> String {
        var s = Substring(name)
        if let dot = s.firstIndex(of: "."), s.distance(from: s.startIndex, to: dot) == 10, s[..<dot].allSatisfy({ $0.isLetter || $0.isNumber }) { s = s[s.index(after: dot)...] }
        if s.hasPrefix("group.") { s = s.dropFirst(6) }
        return String(s)
    }

    /// 這個檔名對得上的最長識別碼有多長；0 = 對不上
    private static func strength(_ name: String, _ t: Trace) -> Int {
        let n = name.lowercased(), u = ungrouped(n)
        return t.ids.filter { matches(n, $0) || matches(u, $0) }.map(\.count).max() ?? 0
    }

    static func find(_ app: Trace, others: [Trace], zap: [String], downloads: [String] = [], canRead: Bool = true, places p: Places = Places()) -> [Leftover] {
        var found: [String: Leftover.Reason] = [:], whys: [String: Leftover.Why] = [:]
        // 同一個資料夾裡的檔案，上層只要確認一次
        var insideParents: [String: Bool] = [:]
        func inside(_ path: String) -> Bool {
            let parent = (path as NSString).deletingLastPathComponent
            if let known = insideParents[parent] { return known }
            let ok = staysInside(path, p)
            insideParents[parent] = ok
            return ok
        }
        func add(_ path: String, _ r: Leftover.Reason, _ why: Leftover.Why) {
            guard allowed(path, p), exists(path), inside(path) else { return }
            var r = r
            // 別的 App 在簽章裡宣告要用這個共用資料夾
            if r != .shared, others.contains(where: { $0.groups.contains((path as NSString).lastPathComponent.lowercased()) }) { r = .shared }
            // 同一個檔案用不同方法找到時：說是共用的優先，再來是確定的
            switch (found[path], r) {
            case (.shared?, _): break
            case (_, .shared), (nil, _), (.maybe?, .own):
                if whys[path] == nil || found[path] == .maybe { whys[path] = why }
                found[path] = r
            default: break
            }
        }
        func byID(_ dir: String) {
            for f in list(dir) {
                let mine = strength(f, app)
                guard mine > 0 else { continue }
                add(dir + "/" + f, others.contains { strength(f, $0) >= mine } ? .shared : .own, .id)
            }
        }
        /// 和 App 同名的資料夾也可能是公司的資料夾，裡面放著同公司其他 App 的東西
        func holdsOthers(_ dir: String) -> Bool {
            let n = (dir as NSString).lastPathComponent
            if others.contains(where: { $0.vendor.map { same($0, n) } ?? false }) { return true }
            return list(dir).contains { f in others.contains { o in strength(f, o) > strength(f, app) || o.names.contains { same($0, f) } && !app.names.contains { same($0, f) } } }
        }
        func byName(_ dir: String, _ r: Leftover.Reason, prefix: String = "") {
            for f in list(dir) {
                var n = f.lowercased()
                guard n.hasPrefix(prefix) else { continue }
                n = String(n.dropFirst(prefix.count))
                if n.hasSuffix(".plist") { n = String(n.dropLast(6)) }
                guard app.names.contains(where: { same($0, n) }) else { continue }
                add(dir + "/" + f, others.contains { o in o.names.contains { same($0, n) } } || holdsOthers(dir + "/" + f) ? .shared : r, .name)
            }
        }
        let lib = p.library, sys = p.systemLibrary
        for d in ["Application Support", "Caches", "HTTPStorages", "WebKit", "Preferences", "Preferences/ByHost", "Saved Application State", "Logs", "Containers",
                  "Group Containers", "Application Scripts", "LaunchAgents", "Cookies", "Services", "Internet Plug-Ins", "PreferencePanes", "QuickLook", "Spotlight",
                  "Screen Savers", "Input Methods", "Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments",
                  "Caches/com.plausiblelabs.crashreporter.data", "Caches/com.apple.helpd/Generated"] { byID(lib + "/" + d) }
        for d in ["Application Support", "Caches", "Preferences", "Logs", "LaunchAgents", "LaunchDaemons", "PrivilegedHelperTools", "Internet Plug-Ins",
                  "PreferencePanes", "QuickLook", "Screen Savers", "Extensions"] { byID(sys + "/" + d) }
        for d in p.temp {
            byID(d)
            // 網頁元件的暫存：「com.apple.WebKit.GPU+com.foo.app」
            for f in list(d) {
                guard let plus = f.firstIndex(of: "+") else { continue }
                let owner = String(f[f.index(after: plus)...]), mine = strength(owner, app)
                if mine > 0 { add(d + "/" + f, others.contains { strength(owner, $0) >= mine } ? .shared : .own, .id) }
            }
        }
        for d in ["Application Support", "Caches", "Logs", "Preferences"] { byName(lib + "/" + d, .own); byName(sys + "/" + d, .own) }
        // 名稱相同但位置比較特別：只列出來給使用者決定
        byName(lib, .maybe)
        byName(p.home, .maybe, prefix: ".")
        for d in ["/.config", "/.cache", "/.local/share", "/.local/state"] { byName(p.home + d, .maybe) }
        byName(p.root + "/Users/Shared", .maybe)
        // 「公司/App」這種兩層的（例如 Google/Chrome）
        if let vendor = app.vendor {
            for base in [lib + "/Application Support", lib + "/Caches", lib + "/Logs", sys + "/Application Support", sys + "/Logs"] {
                for v in list(base) where v.lowercased().hasPrefix(vendor) {
                    let dir = base + "/" + v, inside = list(dir).filter { $0 != ".DS_Store" && $0 != ".localized" }
                    for f in inside where app.productNames.contains(where: { same($0, f) }) {
                        let shared = others.contains { o in o.vendor == vendor && o.productNames.contains { same($0, f) } }
                        // 公司資料夾裡只剩這一個時，連外層一起移走，不留空資料夾
                        add(inside.count == 1 && !shared ? dir : dir + "/" + f, shared ? .shared : .own, .company)
                    }
                }
            }
        }
        // 「安裝指令列工具」留下的捷徑：指向這個 App 裡面，App 移走後就壞了
        for d in [p.root + "/usr/local/bin", p.home + "/.local/bin"] {
            for f in list(d) where (linkTarget(d + "/" + f) ?? "").hasPrefix(app.path + "/") { add(d + "/" + f, .own, .link) }
        }
        // 內附元件的沙盒資料夾：識別碼要完全相同，別的 App 也有同樣元件時算共用
        for d in ["Containers", "Application Scripts"] {
            for f in list(lib + "/" + d) where app.parts.contains(f.lowercased()) {
                let n = f.lowercased()
                add("\(lib)/\(d)/\(f)", others.contains { $0.parts.contains(n) || $0.ids.contains(n) } ? .shared : .own, .component)
            }
        }
        // 簽章裡宣告的共用資料夾
        for d in ["Group Containers", "Application Scripts"] {
            for f in list(lib + "/" + d) {
                let n = f.lowercased()
                if app.groups.contains(n) { add("\(lib)/\(d)/\(f)", others.contains { $0.groups.contains(n) } ? .shared : .own, .group) }
                else if !app.team.isEmpty, n.hasPrefix(app.team + "."), strength(f, app) == 0 { add("\(lib)/\(d)/\(f)", others.contains { $0.team == app.team } ? .shared : .maybe, .team) }
            }
        }
        // 開機項目：執行的程式在這個 App 裡面
        for d in [lib + "/LaunchAgents", sys + "/LaunchAgents", sys + "/LaunchDaemons"] {
            for f in list(d) where f.hasSuffix(".plist") {
                guard let j = plist(d + "/" + f) else { continue }
                let prog = j["Program"] as? String ?? (j["ProgramArguments"] as? [String])?.first ?? ""
                if prog.hasPrefix(app.path + "/") || found.contains(where: { $0.value == .own && prog.hasPrefix($0.key + "/") }) { add(d + "/" + f, .own, .runs) }
            }
        }
        // 當機報告：「執行檔-日期.ips」、「執行檔_代號.plist」
        if app.executable.count >= 3 {
            for d in [lib + "/Logs/DiagnosticReports", sys + "/Logs/DiagnosticReports", lib + "/Application Support/CrashReporter"] {
                for f in list(d) where f.hasPrefix(app.executable) {
                    var rest = f.dropFirst(app.executable.count)
                    // 「App Helper」、「App Helper (GPU)」也是它的
                    if rest.hasPrefix(" Helper") { rest = rest.dropFirst(7); if rest.hasPrefix(" ("), let end = rest.firstIndex(of: ")") { rest = rest[rest.index(after: end)...] } }
                    if rest.hasPrefix("_") || rest.hasPrefix("-") && rest.dropFirst().first?.isNumber == true {
                        add(d + "/" + f, others.contains { $0.executable == app.executable } ? .shared : .own, .crash)
                    }
                }
            }
        }
        // Homebrew 的清理清單
        let family = !app.team.isEmpty && others.contains { $0.team == app.team }
        for z in zap {
            for path in expand(z, p) {
                let n = (path as NSString).lastPathComponent, mine = strength(n, app)
                let bare = n.lowercased()
                if others.contains(where: { strength(n, $0) > 0 && strength(n, $0) >= mine || $0.names.contains(bare) && !app.names.contains(bare) || $0.groups.contains(bare) }) { add(path, .shared, .zap) }
                // 同一家公司還有別的 App：不是明顯屬於這個 App 的，可能是共用的
                else if family && mine == 0 && !app.names.contains(bare) { add(path, .shared, .zap) }
                else { add(path, path.hasPrefix(p.library + "/") || path.hasPrefix(p.systemLibrary + "/") || (path as NSString).lastPathComponent.hasPrefix(".") ? .own : .maybe, .zap) }
            }
        }
        for d in downloads { add(d, .own, .download) }
        // 上層已經列了，裡面的就不用再列；裡面有共用的，上層也不預先勾選
        var out: [Leftover] = [], index: [String: Int] = [:]
        for path in found.keys.sorted(by: { ($0.utf8.count, $0) < ($1.utf8.count, $1) }) {     // 上層一定比裡面的短，先處理
            var up = (path as NSString).deletingLastPathComponent
            while up.count > 1, index[up] == nil { up = (up as NSString).deletingLastPathComponent }
            if let i = index[up] {
                if found[path] == .shared { out[i].reason = .shared }
                continue
            }
            index[path] = out.count
            out.append(Leftover(path: path, reason: found[path]!, why: whys[path] ?? .id, data: Keepsakes.check(path, p, canRead: canRead)))
        }
        out.sort { $0.path < $1.path }
        return out
    }

    /// 不是 App 的已安裝項目（命令列工具等）也可能用同名的資料夾，例如 App 版和命令列版的 Syncthing 共用設定
    static func toolTrace(_ items: [Item]) -> Trace {
        let names = items.filter { $0.path?.hasSuffix(".app") != true && $0.source != .macOS }.flatMap { [$0.name, $0.key] }
            .map { ($0.split(separator: "/").last.map(String.init) ?? $0).split(separator: "@").first.map { $0.lowercased() } ?? "" }
        return Trace(path: "", ids: [], names: unique(names.filter { $0.count >= 3 }))
    }

    /// 找出一個已安裝的 App 留下的檔案。installed：清單裡的所有項目。要在背景執行緒呼叫
    static func scan(path: String, installed: [Item], token: String?) -> [Leftover] {
        guard let app = trace(path) else { return [] }
        let paths = Array(Set(installed.compactMap(\.path))).filter { $0 != path && !$0.hasPrefix("/System/") && $0.hasSuffix(".app") }
        var others = [Trace?](repeating: nil, count: paths.count)
        let lock = NSLock()
        Shell.parallel(paths.count) { i in let t = trace(paths[i]); lock.lock(); others[i] = t; lock.unlock() }
        return find(app, others: others.compactMap { $0 } + [toolTrace(installed)], zap: token.map(zapPaths(token:)) ?? [],
                    downloads: token.map { downloads(token: $0) } ?? [], canRead: canReadPrivateData)
    }

    // MARK: 安全範圍

    /// 比對時一律用小寫，先轉好，不要每個檔案都重轉一次
    private static let keepInLibrary = lowercase(["Keychains", "Mobile Documents", "CloudStorage", "Mail", "Messages", "Photos", "Calendars", "Accounts", "Safari",
                                                     "Fonts", "Metadata", "Reminders", "Contacts", "Passes", "HomeKit", "IdentityServices", "Sharing", "Shortcuts", "Autosave Information"])
    private static func lowercase(_ a: [String]) -> Set<String> { Set(a.map { $0.lowercased() }) }
    /// macOS 自己在用、名稱卻沒有「com.apple.」的資料夾
    private static let appleFolders: Set<String> = ["apple", "addressbook", "animoji", "app store", "appstore", "baseband", "callhistorydb", "callhistorytransactions", "clouddocs", "contacts",
                                                    "controlcenter", "crashreporter", "diagnosticreports", "differentialprivacy", "diskimages", "dock", "facetime", "familycircle", "fileprovider", "finder",
                                                    "geoservices", "homebrew", "icdd", "icloud", "identityservices", "knowledge", "locationaccessstored", "maps", "mail", "messages", "mobilesync", "music",
                                                    "notes", "notificationcenter", "passkit", "photos", "podcasts", "preview", "privacypreservingmeasurement", "quick look", "reminders", "safari",
                                                    "shortcuts", "siri", "speech", "stickersd", "stocks", "syncservices", "terminal", "transparencyd", "tv", "voice memos", "voicememos", "weather", "script editor"]
    /// 系統資料夾本身和裡面的東西都不碰；只有當機報告是每個 App 各自的檔案
    private static func inAppleFolder(_ c: [String]) -> Bool {
        appleFolders.contains(c[1]) && !(c.count == 3 && ["crashreporter", "diagnosticreports"].contains(c[1]))
    }
    private static let keepDotFiles: Set<String> = [".ssh", ".gnupg", ".config", ".cache", ".local", ".trash", ".zshrc", ".zprofile", ".zshenv", ".bashrc", ".bash_profile",
                                                    ".profile", ".gitconfig", ".aws", ".kube", ".homebrew", ".cfusertextencoding", ".ds_store", ".claude", ".claude.json"]

    /// 只碰「資源庫」裡夠深的位置、家目錄的隱藏檔，和 /Users/Shared 裡的東西。
    /// 規則或清單寫錯時，也不會碰到文件、鑰匙圈、雲端硬碟或整個系統資料夾
    static func allowed(_ path: String, _ p: Places = Places()) -> Bool {
        guard path.hasPrefix("/"), !path.contains("/../"), !path.hasSuffix("/.."), !path.contains("//"), !path.contains("/./"), !path.hasSuffix("/") else { return false }
        func parts(_ base: String) -> [String]? { path.hasPrefix(base + "/") ? path.dropFirst(base.count + 1).split(separator: "/").map(String.init) : nil }
        if let c = parts(p.library) {
            // 磁碟不分大小寫，比對時也不分
            let c = c.map { $0.lowercased() }
            guard let first = c.first, !keepInLibrary.contains(first) else { return false }
            if c.count == 1 { return !standardLibrary.contains(first) && !first.hasPrefix("com.apple.") }
            // Homebrew 的下載檔：只有「代碼--檔名」和「cask 名稱--版本」這兩種
            if c.count == 4, c[0] == "caches", c[1] == "homebrew" { return ["downloads", "cask"].contains(c[2]) && c[3].contains("--") }
            if c.count == 2 && c[1] == "byhost" || inAppleFolder(c) { return false }
            // macOS 自己的資料夾裡，只有這兩個地方會替每個 App 各放一個檔案
            if c.contains(where: { $0.hasPrefix("com.apple.") }) {
                return c.count == 4 && !c[3].hasPrefix("com.apple.") && (c[1] == "com.apple.sharedfilelist" || c[1] == "com.apple.helpd")
            }
            return true
        }
        if let c = parts(p.systemLibrary)?.map({ $0.lowercased() }) {
            return c.count >= 2 && !c.contains { $0.hasPrefix("com.apple.") } && !inAppleFolder(c) && !["fonts", "keychains", "updates", "apple", "security", "systemextensions"].contains(c[0])
        }
        for d in [p.root + "/usr/local/bin", p.home + "/.local/bin"] { if let c = parts(d) { return c.count == 1 && (linkTarget(path) ?? "").contains(".app/") } }
        if let c = parts(p.root + "/Users/Shared") { return c.count >= 1 }
        for t in p.temp { if let c = parts(t) { return c.count >= 1 && (!c[0].hasPrefix("com.apple.") || c[0].contains("+")) } }
        if let c = parts(p.home) {
            guard let f = c.first, f.hasPrefix(".") else { return false }
            return c.count == 1 ? !keepDotFiles.contains(f.lowercased())
                : c.count == 2 ? [".config", ".cache"].contains(f) : f == ".local" && ["share", "state"].contains(c[1])
        }
        return false
    }

    /// 上層資料夾是捷徑、實際指到別的地方（例如「文件」）時不碰
    static func staysInside(_ path: String, _ p: Places = Places()) -> Bool {
        func real(_ s: String) -> String? { realpath(s, nil).map { r in defer { free(r) }; return String(cString: r) } }
        let parent = (path as NSString).deletingLastPathComponent
        for base in p.temp + [p.home, p.root] where path.hasPrefix(base + "/") {
            guard let r = real(parent), let b = base.isEmpty ? "" : real(base) else { return false }
            return r == b + parent.dropFirst(base.count)
        }
        return false
    }

    private static let standardLibrary = lowercase(["Accessibility", "Application Scripts", "Application Support", "Assistant", "Assistants", "Audio", "Biome", "Caches", "ColorPickers",
        "Colors", "Compositions", "ContainerManager", "Containers", "Cookies", "CoreFollowUp", "Daemon Containers", "DataDeliveryServices", "Dictionaries", "DoNotDisturb", "DuetExpertCenter",
        "Favorites", "Finance", "FontCollections", "FrontBoard", "GameKit", "Group Containers", "HTTPStorages", "Input Methods", "IntelligencePlatform", "Intents", "Internet Plug-Ins",
        "Keyboard", "Keyboard Layouts", "KeyboardServices", "LanguageModeling", "LaunchAgents", "LockdownMode", "Logs", "MediaAnalysis", "News", "PersonalizationPortrait", "PreferencePanes",
        "Preferences", "Printers", "QuickLook", "ResponseKit", "SafariSafeBrowsing", "Saved Application State", "Screen Savers", "Services", "Sounds", "Spelling", "Spotlight", "StatusKit",
        "Suggestions", "Translation", "Trial", "UnifiedAssetFramework", "Weather", "WebKit", "Python", "Developer"])

    // MARK: Homebrew 的清理清單

    /// Homebrew 替這個 cask 下載的安裝檔，還有指向它的捷徑。別的 cask 也在用的不算
    static func downloads(token: String, _ p: Places = Places()) -> [String] {
        let cache = p.library + "/Caches/Homebrew", links = list(cache + "/Cask")
        func target(_ l: String) -> String? { linkTarget("\(cache)/Cask/\(l)").map { ($0 as NSString).lastPathComponent } }
        let mine = links.filter { $0.hasPrefix(token + "--") }, others = Set(links.filter { !$0.hasPrefix(token + "--") }.compactMap(target))
        return mine.map { "\(cache)/Cask/\($0)" } + Set(mine.compactMap(target)).subtracting(others).sorted().map { "\(cache)/downloads/\($0)" }.filter(exists)
    }

    /// 向 Homebrew 問這個 App 的 zap 清單（用本機的資料，不用已安裝）。會執行 brew，要在背景執行緒呼叫
    static func zapPaths(token: String) -> [String] {
        let r = Shell.run("brew", ["info", "--cask", "--json=v2", token], timeout: 60)
        return zapPaths(json: r.out)
    }

    static func zapPaths(json: String) -> [String] {
        guard let o = Inventory.json(json) as? [String: Any] else { return [] }
        var out: [String] = []
        for c in o["casks"] as? [[String: Any]] ?? [] {
            for a in c["artifacts"] as? [[String: Any]] ?? [] {
                for z in a["zap"] as? [[String: Any]] ?? [] {
                    for k in ["trash", "delete"] {
                        if let s = z[k] as? String { out.append(s) }
                        out += z[k] as? [String] ?? []
                    }
                }
            }
        }
        return out
    }

    /// 「~」換成家目錄，並展開「*」
    static func expand(_ pattern: String, _ p: Places) -> [String] {
        var s = pattern
        if s.hasPrefix("~/") { s = p.home + s.dropFirst(1) }
        else if s.hasPrefix("/Library/") || s.hasPrefix("/Users/Shared/") { s = p.root + s }
        while s.count > 1, s.hasSuffix("/") { s = String(s.dropLast()) }
        guard s.contains("*") || s.contains("?") || s.contains("[") else { return [s] }
        // 「資料夾/*」這種太寬的不展開
        guard (s as NSString).lastPathComponent.filter({ $0.isLetter || $0.isNumber }).count >= 3 else { return [] }
        var g = glob_t()
        defer { globfree(&g) }
        guard glob(s, 0, nil, &g) == 0 else { return [] }
        return (0..<Int(g.gl_pathc)).compactMap { g.gl_pathv[$0].map { String(cString: $0) } }
    }

    // MARK: 檔案

    static func size(of path: String) -> Int64? {
        var st = stat()
        guard lstat(path, &st) == 0 else { return nil }
        guard st.st_mode & S_IFMT == S_IFDIR else { return Int64(st.st_blocks) * 512 }
        guard (try? FileManager.default.contentsOfDirectory(atPath: path)) != nil else { return nil }
        var total: Int64 = 0
        let e = FileManager.default.enumerator(at: URL(fileURLWithPath: path), includingPropertiesForKeys: [.totalFileAllocatedSizeKey])
        while let u = e?.nextObject() as? URL { total += Int64((try? u.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0) }
        return total
    }

    /// 其他 App 的資料要有權限才能看；沒有時不去量大小，不然 macOS 會一直跳詢問視窗
    static func isPrivateData(_ path: String, _ p: Places = Places()) -> Bool {
        path.hasPrefix(p.library + "/Containers/") || path.hasPrefix(p.library + "/Group Containers/")
    }
    static var canReadPrivateData: Bool { Permissions.tccPreflight("kTCCServiceSystemPolicyAllFiles") == 0 }

    static func linkTarget(_ path: String) -> String? { try? FileManager.default.destinationOfSymbolicLink(atPath: path) }
    static func exists(_ path: String) -> Bool { var st = stat(); return lstat(path, &st) == 0 }
    private static func list(_ dir: String) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? [] }
    private static func plist(_ path: String) -> [String: Any]? {
        guard let d = FileManager.default.contents(atPath: path) else { return nil }
        return try? PropertyListSerialization.propertyList(from: d, format: nil) as? [String: Any]
    }
    private static func unique(_ a: [String]) -> [String] { var s = Set<String>(); return a.filter { s.insert($0).inserted } }
}

// MARK: - 執行

extension Uninstaller {
    /// 要做的事。寫成暫存檔（檔案多時，指令參數會放不下）交給「Stackvane --uninstall」，在更新佇列裡執行，才有進度、紀錄和密碼視窗
    struct Plan: Codable, Equatable {
        var app: String
        var bundleID: String
        var brew: [String]?        // 用 Homebrew 裝的：brew 的參數
        var leftovers: [String]
        var record: String? = nil  // 接續之前沒做完的：移走的檔案記在同一份紀錄裡
    }

    static func job(for item: Item, plan: Plan) -> Item? {
        let file = NSTemporaryDirectory() + "stackvane-uninstall-\(UUID().uuidString).json"
        guard let exe = Bundle.main.executableURL?.path, let d = try? JSONEncoder().encode(plan),
              FileManager.default.createFile(atPath: file, contents: d, attributes: [.posixPermissions: 0o600]) else { return nil }
        var x = item
        x.latest = nil
        x.action = .remove
        x.mayAskPassword = false      // 真的需要時，密碼視窗會自己出現
        x.update = Command(program: exe, args: ["--uninstall", file])
        return x
    }

    /// 計畫檔列出了使用者的檔案，用完就刪
    static func discardPlan(_ it: Item) {
        guard let a = it.update?.args, a.count == 2, a[0] == "--uninstall" else { return }
        try? FileManager.default.removeItem(atPath: a[1])
    }

    /// 可以連同殘留檔案一起解除安裝的 App
    static func canUninstall(_ it: Item) -> Bool {
        guard let p = it.path, p.hasSuffix(".app"), p != Bundle.main.bundlePath, !p.hasPrefix("/System/") else { return false }
        switch it.source {
        case .brewCask: return it.update?.program == "brew"
        case .manual, .selfMade, .appStore: return true
        default: return false
        }
    }

    /// 每一步怎麼做；測試時換成假的
    struct Tools {
        var trash: (String) -> (to: String?, why: String?) = { p in            // why：nil = 成功，否則是原因；to：在垃圾桶裡的位置
            var to: NSURL?
            do { try FileManager.default.trashItem(at: URL(fileURLWithPath: p), resultingItemURL: &to); return (to?.path, nil) }
            catch { return (nil, ((error as NSError).userInfo[NSUnderlyingErrorKey] as? NSError)?.localizedDescription ?? error.localizedDescription) }
        }
        var run: (String, [String]) -> Int32 = { prog, args in Shell.stream(prog, args, onStart: { _ in }, onLine: { print($0); fflush(stdout) }) }
        var quit: (Plan) -> Bool = { Uninstaller.quit($0) }
        var places = Places()
        var save: (Removal) -> Bool = { Uninstaller.save($0) }
        var load: (String) -> Removal? = { Uninstaller.removal($0) }
    }

    /// 回傳結束代碼。App 移除不了就停下，殘留檔案都不動
    static func perform(_ plan: Plan, _ t: Tools = Tools()) -> Int32 {
        func say(_ s: String) { print(s); fflush(stdout) }
        guard plan.app.hasSuffix(".app"), plan.app.hasPrefix("/"), !plan.app.hasPrefix("/System/"), !plan.app.contains("/../") else { say("error: not an app: \(plan.app)"); return 1 }
        let name = ((plan.app as NSString).lastPathComponent as NSString).deletingPathExtension
        guard t.quit(plan) else { say("error: \(name) is still running; nothing was removed"); return 1 }
        say("Removing…")
        let trashDir = t.places.home + "/.Trash"
        var removal = plan.record.flatMap(t.load).flatMap { $0.app == plan.app ? $0 : nil } ?? Removal(name: name, app: plan.app, byHomebrew: plan.brew != nil)
        /// 記下移到哪裡，之後才放得回去。中途失敗也要記
        func remember() {
            guard !removal.moves.isEmpty, t.save(removal) else { return }
            say("put-back: \(removal.id)")
        }
        /// 一般身分移不動時（例如 App Store 裝的 App 屬於 root），用管理員身分移到垃圾桶
        func toTrash(_ p: String) -> String? {
            guard exists(p) else { return nil }
            let r = t.trash(p)
            guard let why = r.why else { if let to = r.to { removal.moves.append(.init(from: p, to: to)) }; return nil }
            guard !p.hasPrefix(t.places.home + "/") else { return why }
            let base = (p as NSString).lastPathComponent
            var dest = trashDir + "/" + base, n = 2
            while exists(dest) { dest = trashDir + "/\((base as NSString).deletingPathExtension) \(n)" + ((base as NSString).pathExtension.isEmpty ? "" : "." + (base as NSString).pathExtension); n += 1 }
            var st = stat()
            let owner = lstat(p, &st) == 0 ? "\(st.st_uid):\(st.st_gid)" : nil
            guard t.run(Shell.sudo, ["-A", "/bin/mv", "-n", "--", p, dest]) == 0, !exists(p) else { return why }
            _ = t.run(Shell.sudo, ["-A", "/usr/sbin/chown", "-hR", "\(getuid())", dest])   // 才能自己清空垃圾桶
            removal.moves.append(.init(from: p, to: dest, owner: owner))
            return nil
        }
        if let b = plan.brew {
            guard t.run("brew", b) == 0 else { say("error: Homebrew could not remove \(name); its other files were kept"); return 1 }
        }
        if let why = toTrash(plan.app) { say("error: could not move \(name) to the Trash: \(why)"); return 1 }
        // App 移走了才停背景程式（移除失敗時什麼都不能變），停了再移走設定檔
        for p in plan.leftovers where p.hasSuffix(".plist") && exists(p) {
            if p.hasPrefix(t.places.library + "/LaunchAgents/") || p.hasPrefix(t.places.systemLibrary + "/LaunchAgents/") { _ = t.run("/bin/launchctl", ["bootout", "gui/\(getuid())", p]) }
            else if p.hasPrefix(t.places.systemLibrary + "/LaunchDaemons/") { _ = t.run(Shell.sudo, ["-A", "/bin/launchctl", "bootout", "system", p]) }
        }
        var moved = 0
        var failed: [String] = []
        for p in plan.leftovers where exists(p) {
            guard allowed(p, t.places), staysInside(p, t.places) else { failed.append(p); continue }     // 再檢查一次範圍
            if let why = toTrash(p) { failed.append(p); say("\(p): \(why)"); continue }
            moved += 1
            say("🗑 \(p)")
        }
        _ = t.run("/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister", ["-u", plan.app])
        remember()
        if !failed.isEmpty { say("leftovers-kept: \(failed.count)"); return 1 }
        say("Done: \(moved) other files moved to the Trash")
        return 0
    }

    /// 請 App 自己結束（它可能會問要不要存檔），再收掉它留在背景的小工具。20 秒內沒結束就放棄
    private static func quit(_ plan: Plan) -> Bool {
        func apps() -> [NSRunningApplication] { NSWorkspace.shared.runningApplications.filter { $0.bundleURL?.path == plan.app } }
        func pids() -> [Int32] {
            Shell.run("/bin/ps", ["-axo", "pid=,comm="], timeout: 10).out.split(separator: "\n").compactMap { l in
                let s = l.trimmingCharacters(in: .whitespaces)
                guard let sp = s.firstIndex(of: " "), s[s.index(after: sp)...].trimmingCharacters(in: .whitespaces).hasPrefix(plan.app + "/") else { return nil }
                return Int32(s[..<sp])
            }
        }
        if !apps().isEmpty { print("Quitting…"); fflush(stdout) }
        for a in apps() { a.terminate() }
        for _ in 0..<80 where !apps().isEmpty { RunLoop.current.run(until: Date().addingTimeInterval(0.25)) }
        guard apps().isEmpty else { return false }
        for p in pids() { kill(p, SIGTERM) }
        for _ in 0..<20 where !pids().isEmpty { Thread.sleep(forTimeInterval: 0.25) }
        return true
    }
}
