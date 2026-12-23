import Foundation

/// 查 GitHub 的 REST API。電腦上有 GitHub CLI（gh）而且已經登入時，改用 `gh api`：
/// 用的是你自己的 GitHub 登入，額度從每小時 60 次變成 5,000 次。
/// Stackvane 不讀取、不保存你的 token，由 gh 自己處理。沒裝或沒登入就照舊匿名查。
enum GitHubAPI {
    enum Result { case ok(String), notFound, failed }

    private static let lock = NSLock()
    private static var checked: (at: Date, ok: Bool)?

    /// gh 有沒有登入 github.com（結果記 10 分鐘，不用每次都問）
    static var useGH: Bool {
        if UserDefaults.standard.bool(forKey: "githubAnonymousOnly") { return false }
        lock.lock(); defer { lock.unlock() }
        if let c = checked, Date().timeIntervalSince(c.at) < 600 { return c.ok }
        let ok = Shell.which("gh") != nil
            && Shell.run("gh", ["auth", "status", "--hostname", "github.com"], timeout: 15).ok
        checked = (Date(), ok)
        return ok
    }

    /// path 例如「repos/owner/name/releases/latest」
    static func get(_ path: String) -> Result {
        if useGH {
            let r = Shell.run("gh", ["api", "-H", "Accept: application/vnd.github+json", path], timeout: 30)
            if r.ok { return .ok(r.out) }
            if r.err.contains("HTTP 404") || r.err.contains("HTTP 422") ||   // 422：搜尋的帳號不存在
                 r.out.contains("\"Not Found\"") { return .notFound }
            // gh 失敗（例如登入過期）時退回匿名查
            if !r.err.contains("HTTP 403") && !r.err.contains("HTTP 429") {
                lock.lock(); checked = (Date(), false); lock.unlock()
            }
        }
        let r = Shell.run("curl", ["-sSL", "-m", "20", "-A", "Stackvane", "-H", "Accept: application/vnd.github+json",
                                   "-w", "\n%{http_code}", "https://api.github.com/" + path], timeout: 30)
        var lines = r.out.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let code = Int(lines.popLast() ?? "") ?? 0
        if code == 404 || code == 422 { return .notFound }
        return code == 200 ? .ok(lines.joined(separator: "\n")) : .failed
    }

    static func json(_ path: String) -> Any? {
        if case .ok(let s) = get(path) { return Inventory.json(s) }
        return nil
    }
}
