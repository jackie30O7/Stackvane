import AppKit
import CryptoKit

/// 電腦上沒有 Homebrew 時，協助使用者安裝：下載 Homebrew 官方的安裝程式（.pkg），核對過才用 macOS 的
/// 「安裝程式」打開。Stackvane 不碰密碼，也不會自己執行它；每一步都由使用者在「安裝程式」裡確認。
@MainActor
final class HomebrewSetup: ObservableObject {
    static let shared = HomebrewSetup()

    enum Phase: Equatable { case idle, downloading(Double), checking, waiting, failed(String) }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var installed = Shell.which("brew") != nil
    private var watcher: Timer?

    struct Package: Equatable { var url: String; var size: Int64; var sha256: String; var version: String }

    /// 官方的 .pkg 只支援 Apple 晶片和 macOS 15 以上；其他的 Mac 到 brew.sh 照說明安裝
    static var supported: Bool {
        #if arch(arm64)
        return ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: 15, minorVersion: 0, patchVersion: 0))
        #else
        return false
        #endif
    }

    var busy: Bool { switch phase { case .downloading, .checking: true; default: false } }

    func refresh() {
        let now = Shell.which("brew") != nil
        guard now != installed else { return }
        installed = now
        if now {
            phase = .idle
            watcher?.invalidate(); watcher = nil
            Store.shared.refresh(checkUpdates: true)
        }
    }

    /// 說明要下載什麼，使用者同意才開始
    func start() {
        refresh()
        guard !installed, !busy else { return }
        guard Self.supported else { NSWorkspace.shared.open(URL(string: "https://brew.sh")!); return }
        phase = .checking
        Task.detached(priority: .userInitiated) {
            var found: Package?
            if case .ok(let s) = GitHubAPI.get("repos/Homebrew/brew/releases/latest") { found = Self.package(s) }
            await MainActor.run { [found] in
                self.phase = .idle
                guard let p = found else { self.phase = .failed(Runner.Failure.network.text); return }
                let a = NSAlert()
                a.messageText = L("Download the official Homebrew installer?")
                a.informativeText = "Homebrew \(p.version) · \(ByteCountFormatter.string(fromByteCount: p.size, countStyle: .file))\n" + L("Downloads from: %@", "github.com/Homebrew/brew")
                    + "\n\n" + L("Stackvane checks the download, then macOS opens the installer. You confirm each step and enter your password there.")
                a.addButton(withTitle: L("Download"))
                a.addButton(withTitle: L("Cancel"))
                NSApp.activate(ignoringOtherApps: true)
                if a.runModal() == .alertFirstButtonReturn { self.download(p) }
            }
        }
    }

    /// 只接受 Homebrew 官方專案的安裝程式，而且要有驗證碼
    nonisolated static func package(_ json: String) -> Package? {
        guard let o = Inventory.json(json) as? [String: Any], let tag = o["tag_name"] as? String,
              let a = (o["assets"] as? [[String: Any]] ?? []).first(where: { $0["name"] as? String == "Homebrew.pkg" }),
              let url = a["browser_download_url"] as? String, url.hasPrefix("https://github.com/Homebrew/brew/releases/download/"),
              let digest = a["digest"] as? String, digest.hasPrefix("sha256:"), digest.count == 71 else { return nil }
        return Package(url: url, size: (a["size"] as? NSNumber)?.int64Value ?? 0, sha256: String(digest.dropFirst(7)).lowercased(), version: tag)
    }

    private func download(_ p: Package) {
        phase = .downloading(0)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("stackvane-homebrew-\(UUID().uuidString)")
        let file = dir.appendingPathComponent("Homebrew.pkg")
        let meter = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard case .downloading = self.phase, p.size > 0 else { return }
                let got = ((try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? NSNumber)?.doubleValue ?? 0
                self.phase = .downloading(min(got / Double(p.size), 1))
            }
        }
        Task.detached(priority: .userInitiated) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let got = Shell.run("curl", ["-sSfL", "-m", "3600", "-A", "Stackvane", "-o", file.path, p.url], timeout: 3700).ok
            await MainActor.run { meter.invalidate(); if got { self.phase = .checking } }
            let good = got && Self.verified(file, p)
            await MainActor.run {
                guard good, NSWorkspace.shared.open(file) else {
                    try? FileManager.default.removeItem(at: dir)
                    self.phase = .failed(got ? L("The download could not be verified, so it was deleted.") : Runner.Failure.network.text)
                    return
                }
                self.phase = .waiting
                self.watch(dir)
            }
        }
    }

    /// 內容跟 GitHub 公布的一樣，而且有 Apple 的公證
    nonisolated static func verified(_ file: URL, _ p: Package) -> Bool {
        guard sha256(file) == p.sha256 else { return false }
        let r = Shell.run("/usr/sbin/spctl", ["--assess", "--type", "install", "--verbose=2", file.path], timeout: 120)
        return r.ok && (r.out + r.err).contains("Notarized Developer ID")
    }

    nonisolated static func sha256(_ file: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? h.close() }
        var s = SHA256()
        while let d = try? h.read(upToCount: 4 << 20), !d.isEmpty { s.update(data: d) }
        return s.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// 等使用者裝完；裝好後刪掉下載的檔案
    private func watch(_ dir: URL) {
        watcher?.invalidate()
        watcher = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
            MainActor.assumeIsolated {
                // 安裝程式還在複製檔案時就會有 brew：等它說裝完了（收據出現）才算
                guard Shell.which("brew") != nil, Shell.run("/usr/sbin/pkgutil", ["--pkg-info", "sh.brew.homebrew"], timeout: 10).ok else { return }
                try? FileManager.default.removeItem(at: dir)
                self.refresh()
            }
        }
    }
}
