import AppKit
import UniformTypeIdentifiers

/// 「更新內容」：找出一個項目的更新說明頁。只從已經知道的資料推出網址，不另外連網路。
enum ReleaseNotes {
    /// 找不到就回傳 nil（選單就不顯示）
    static func page(for it: Item) -> URL? {
        guard let s = address(for: it), Shell.isWebURL(s) else { return nil }
        return URL(string: s)
    }

    /// 常見軟體自己的更新說明頁（Homebrew 名稱 → 網址），都是官方網站
    private static let known: [String: String] = [
        "firefox": "https://www.firefox.com/en-US/firefox/{version}/releasenotes/",
        "thunderbird": "https://www.thunderbird.net/en-US/thunderbird/releases/",
        "google-chrome": "https://chromereleases.googleblog.com/search/label/Desktop%20Update",
        "libreoffice": "https://www.libreoffice.org/release-notes/",
        "visual-studio-code": "https://code.visualstudio.com/updates",
        "docker-desktop": "https://docs.docker.com/desktop/release-notes/",
        "alfred": "https://www.alfredapp.com/changelog/",
        "slack": "https://slack.com/release-notes/mac",
        "zoom": "https://support.zoom.com/hc/en/release-notes",
        "figma": "https://www.figma.com/release-notes/",
        "notion": "https://www.notion.com/releases",
        "vlc": "https://www.videolan.org/vlc/releases/",
        "tailscale-app": "https://tailscale.com/changelog",
        "signal": "https://github.com/signalapp/Signal-Desktop/releases/latest",
        "obs": "https://github.com/obsproject/obs-studio/releases/latest",
        "git": "https://github.com/git/git/tree/master/Documentation/RelNotes",
        "node": "https://nodejs.org/en/blog/release",
        "go": "https://go.dev/doc/devel/release",
    ]

    /// 項目在 Homebrew 的名稱；從網頁下載、但對得到 Homebrew 資料的 App 也算
    private static func brewName(_ it: Item) -> String? {
        if it.source == .brewCask || it.source == .brewFormula { return it.key }
        if case .cask(let token) = it.feed { return token }
        return nil
    }

    private static func address(for it: Item) -> String? {
        if let r = it.repo { return r.releasesPage }
        if let k = brewName(it).flatMap({ known[$0] }) { return fill(k, version: it.latest ?? it.version) }
        if let n = it.notesPage, let s = fill(n, version: it.latest ?? it.version) { return s }
        switch it.feed {
        case .repo(let r): return r.releasesPage
        case .recipe(let r):
            if let c = r.changelog, let s = fill(c, version: it.latest ?? it.version) { return s }
            if let p = r.repo { return CodeRepo.github(p).releasesPage }
        default: break
        }
        if let d = it.downloadURL, let r = CodeRepo.containing(d) { return r.releasesPage }
        switch it.source {
        case .vscode: return "https://marketplace.visualstudio.com/items/\(it.key)/changelog"
        case .appStore: return it.homepage          // App Store 頁面上就有「新功能」
        default: return it.homepage.flatMap(CodeRepo.containing)?.releasesPage
        }
    }

    /// 食譜裡的網址可能有 {version}、{tag}。標籤的寫法每個專案不同，不猜：改用專案的 Release 頁
    static func fill(_ template: String, version: String) -> String? {
        let v = version.split(separator: ",").first.map(String.init) ?? version   // Homebrew 的「1.2,345」只取前面
        let s = template.replacingOccurrences(of: "{version}", with: v)
        return s.contains("{") ? CodeRepo.containing(s)?.releasesPage : s
    }

    @MainActor static func open(_ it: Item) { if let u = page(for: it) { NSWorkspace.shared.open(u) } }
}

extension CodeRepo {
    /// 一個網址（專案首頁、下載檔、Release 頁…）屬於哪個專案；只認得已知的平台
    static func containing(_ url: String) -> CodeRepo? {
        guard let c = URLComponents(string: url), let host = c.host?.lowercased(), let kind = knownHosts[host] else { return nil }
        var parts = c.path.split(separator: "/").map(String.init)
        if kind == .gitlab {
            if let i = parts.firstIndex(of: "-") { parts = Array(parts[..<i]) }   // 群組/子群組/專案/-/releases
        } else {
            parts = Array(parts.prefix(2))
        }
        guard parts.count >= 2 else { return nil }
        if parts[parts.count - 1].hasSuffix(".git") { parts[parts.count - 1].removeLast(4) }
        return CodeRepo(kind: kind, host: host, path: parts.joined(separator: "/"))
    }
}

/// 把清單存成 CSV（Numbers、Excel 可以直接打開）
enum ListExport {
    static func csv(_ items: [Item]) -> String {
        let head = [L("Name"), L("Source"), L("Version"), L("New version"), L("Vendor"), "ID", L("Location"), "URL"]
        let rows = items.map { [$0.name, $0.source.title, $0.version, $0.latest ?? "", $0.vendor, $0.key, $0.path ?? "", $0.homepage ?? ""] }
        // 開頭的 BOM 讓 Excel 知道是 UTF-8，中文才不會變亂碼
        return "\u{FEFF}" + ([head] + rows).map { $0.map(field).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    static func field(_ s: String) -> String {
        // 看起來像公式的內容（=、+…）前面加單引號，試算表才不會執行；@scope/name 這種套件名不受影響
        let formula = s.first.map { "=+-@".contains($0) } == true && s.contains { "(|!".contains($0) }
        let t = formula ? "'" + s : s
        // 用 unicodeScalars：Swift 把 \r\n 當成一個字元，單獨的 \n 會漏掉
        return t.unicodeScalars.contains { ",\"\r\n".unicodeScalars.contains($0) } ? "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : t
    }

    @MainActor static func save(_ items: [Item]) {
        let p = NSSavePanel()
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        p.nameFieldStringValue = "Stackvane \(f.string(from: Date())).csv"
        p.allowedContentTypes = [.commaSeparatedText]
        NSApp.activate(ignoringOtherApps: true)
        guard p.runModal() == .OK, let u = p.url else { return }
        do { try csv(items).write(to: u, atomically: true, encoding: .utf8) }
        catch { Actions.showError(L("Could not save the list"), error) }
    }
}
