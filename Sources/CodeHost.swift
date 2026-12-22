import Foundation

/// 程式碼託管平台上的一個專案（GitHub、Gitee、Gitea/Forgejo、GitLab）。
/// 用來查「最新的 Release」：自製 App 和從網頁下載的 App 都用它檢查更新。
struct CodeRepo: Hashable {
    enum Kind: String { case github, gitee, gitea, gitlab, unknown }
    var kind: Kind
    var host: String        // 例如 codeberg.org
    var path: String        // 擁有者/專案（GitLab 可以有子群組：群組/子群組/專案）

    var web: String { "https://\(host)/\(path)" }
    var releasesPage: String {
        switch kind {
        case .github: web + "/releases/latest"
        case .gitlab: web + "/-/releases"
        default: web + "/releases"
        }
    }
    var label: String { host == "github.com" ? path : host + "/" + path }

    /// 已知的平台；不在清單上的主機（自架的 Gitea、GitLab）查詢時再自動判斷
    static let knownHosts: [String: Kind] = [
        "github.com": .github,
        "gitee.com": .gitee,
        "codeberg.org": .gitea, "gitea.com": .gitea, "git.disroot.org": .gitea,
        "gitlab.com": .gitlab, "framagit.org": .gitlab, "jihulab.com": .gitlab,
        "salsa.debian.org": .gitlab, "gitlab.gnome.org": .gitlab, "invent.kde.org": .gitlab,
        "gitlab.freedesktop.org": .gitlab,
    ]

    static func github(_ path: String) -> CodeRepo { CodeRepo(kind: .github, host: "github.com", path: path) }

    /// 從 git remote 網址解析：https://主機/路徑(.git)、git@主機:路徑(.git)、ssh://git@主機[:埠]/路徑
    static func parse(remote raw: String) -> CodeRepo? {
        var url = raw.trimmingCharacters(in: .whitespaces)
        var host = "", path = ""
        if let r = url.range(of: "://") {
            url = String(url[r.upperBound...])
            if let at = url.firstIndex(of: "@"), url[..<at].firstIndex(of: "/") == nil { url = String(url[url.index(after: at)...]) }
            guard let slash = url.firstIndex(of: "/") else { return nil }
            host = String(url[..<slash]); path = String(url[url.index(after: slash)...])
            if let colon = host.firstIndex(of: ":") { host = String(host[..<colon]) }   // ssh 的埠號
        } else if let at = url.firstIndex(of: "@"), let colon = url.firstIndex(of: ":"), at < colon {
            host = String(url[url.index(after: at)..<colon]); path = String(url[url.index(after: colon)...])
        } else { return nil }
        if path.hasSuffix(".git") { path = String(path.dropLast(4)) }
        while path.hasSuffix("/") { path = String(path.dropLast()) }
        host = host.lowercased()
        let parts = path.split(separator: "/")
        guard !host.isEmpty, host != "localhost", parts.count >= 2, !parts.contains(where: { $0 == ".." }) else { return nil }
        let kind = knownHosts[host] ?? .unknown
        // 只有 GitLab（或還不知道的平台）能有子群組
        if parts.count > 2, kind != .gitlab, kind != .unknown { return nil }
        return CodeRepo(kind: kind, host: host, path: path)
    }

    enum Latest: Equatable { case version(String), noRelease, failed }

    /// 查最新的 Release（會連網路）。不知道是哪種平台時，依序試 Gitea/Forgejo 和 GitLab 的 API
    func latest() -> Latest {
        switch kind {
        case .github:
            switch GitHubAPI.get("repos/\(path)/releases/latest") {
            case .ok(let s):
                guard let tag = (Inventory.json(s) as? [String: Any])?["tag_name"] as? String, !tag.isEmpty else { return .noRelease }
                return .version(Self.cleanTag(tag))
            case .notFound: return .noRelease
            case .failed: return .failed
            }
        case .gitee:
            return Self.fetch("https://gitee.com/api/v5/repos/\(path)/releases/latest")
        case .gitea:
            return Self.fetch("https://\(host)/api/v1/repos/\(path)/releases/latest")
        case .gitlab:
            return Self.fetch(gitlabURL)
        case .unknown:
            var answered = false
            for u in ["https://\(host)/api/v1/repos/\(path)/releases/latest", gitlabURL] {
                let r = Self.fetch(u)
                if case .version = r { return r }
                if r == .noRelease { answered = true }
            }
            return answered ? .noRelease : .failed      // 兩種都沒回應：是連不上，不是沒有 Release
        }
    }

    private var gitlabURL: String {
        let id = path.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? path
        return "https://\(host)/api/v4/projects/\(id)/releases/permalink/latest"
    }

    /// 取 tag_name；404 = 沒有 Release（或專案不存在），不算錯誤
    private static func fetch(_ url: String, _ headers: [String] = []) -> Latest {
        var args = ["-sSL", "-m", "20", "--max-filesize", "2000000", "-A", "Stackvane", "-w", "\n%{http_code}"]
        for h in headers { args += ["-H", h] }
        let r = Shell.run("curl", args + [url], timeout: 30)
        var lines = r.out.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let code = Int(lines.popLast() ?? "") ?? 0
        if code == 404 { return .noRelease }
        guard code == 200, let obj = Inventory.json(lines.joined(separator: "\n")) as? [String: Any],
              let tag = obj["tag_name"] as? String, !tag.isEmpty else {
            return code == 200 ? .noRelease : .failed          // Gitee 沒有 Release 時回 200 + null
        }
        return .version(cleanTag(tag))
    }

    /// 「v1.2.3」「release-1.2.3」「MyApp-1.2.3」→「1.2.3」
    static func cleanTag(_ raw: String) -> String {
        var tag = String(raw.prefix(64))
        // 「INKSCAPE_1_4_2」這種用底線分隔的 tag：沒有點的話，把數字間的底線當成點
        if !tag.contains("."), tag.range(of: #"[0-9]_[0-9]"#, options: .regularExpression) != nil {
            tag = tag.replacingOccurrences(of: #"(?<=[0-9])_(?=[0-9])"#, with: ".", options: .regularExpression)
        }
        // 先找前面不是英文字母的「1.2.3」（「x264-1.2.3」「MP4-Tool-2.0」裡名稱的數字不算），再找任何「1.2.3」；
        // 後面可以接「b1」「p2」「rc1」這種縮寫。都沒有才用只有整數的寫法（「build-512」「2024-05-01」）
        let dotted = #"[0-9]+(?:\.[0-9]+)+(?:\.?[a-z]{1,5}[0-9]*)?(?:[-+_][A-Za-z0-9]+(?:\.[A-Za-z0-9]+)*)*$"#
        for p in [#"(?<![A-Za-z0-9.])"# + dotted, #"(?<=(?<![A-Za-z0-9])[vV])"# + dotted, dotted] {
            if let r = tag.range(of: p, options: .regularExpression) { return String(tag[r]) }
        }
        if let r = tag.range(of: #"[0-9]+(?:\.[0-9]+)*(?:[-+_][A-Za-z0-9]+(?:\.[A-Za-z0-9]+)*)*$"#, options: .regularExpression) {
            return String(tag[r])
        }
        return tag
    }
}
