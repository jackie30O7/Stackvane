import AppKit

/// App Store 安裝時，Apple 的驗證視窗（Touch ID、Apple 帳號密碼）由系統的背景程式開啟，
/// 不會自己跑到前面，可能被 Stackvane 的視窗蓋住。安裝期間看到新的這種視窗，就讓它露出來。
/// 只看視窗的編號、程式和大小，不讀取內容，也不需要額外權限。
@MainActor
final class PromptWatcher {
    struct Window: Equatable { var id: Int, pid: pid_t, layer: Int, width: Double, height: Double }

    private var timer: Timer?
    private var seen = Set<Int>()

    func start() {
        stop()
        seen = Set(Self.windows().map(\.id))
        let t = Timer(timeInterval: 0.7, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func look() {
        let now = Self.windows()
        let new = Self.prompts(now, seen: seen) { NSRunningApplication(processIdentifier: $0).map { ($0.executableURL?.path ?? "", $0.activationPolicy == .regular) } }
        seen.formUnion(now.map(\.id))
        guard let w = new.first, let app = NSRunningApplication(processIdentifier: w.pid) else { return }
        // 把自己的視窗移到它後面：不靠對方配合，一定不會再蓋住它
        for mine in NSApp.windows where mine.isVisible && mine.level == .normal { mine.order(.below, relativeTo: w.id) }
        // 使用者已經切到別的程式就不搶前景
        if NSApp.isActive { NSApp.yieldActivation(to: app); app.activate(options: [.activateAllWindows]) }
        Log.info("uncovered a system prompt: \(app.executableURL?.lastPathComponent ?? "?")")
    }

    /// 新出現、一般層級（層級更高的本來就不會被蓋住）、由系統背景程式開啟的視窗
    nonisolated static func prompts(_ list: [Window], seen: Set<Int>, owner: (pid_t) -> (path: String, regular: Bool)?) -> [Window] {
        list.filter { w in
            guard !seen.contains(w.id), w.layer == 0, w.width >= 200, w.height >= 80, let o = owner(w.pid), !o.regular else { return false }
            return o.path.hasPrefix("/System/Library/") || o.path.hasPrefix("/usr/")
        }
    }

    nonisolated static func windows() -> [Window] {
        let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return l.compactMap { d in
            guard let id = d[kCGWindowNumber as String] as? Int, let pid = d[kCGWindowOwnerPID as String] as? Int else { return nil }
            let b = d[kCGWindowBounds as String] as? [String: Any]
            return Window(id: id, pid: pid_t(pid), layer: d[kCGWindowLayer as String] as? Int ?? 0,
                          width: b?["Width"] as? Double ?? 0, height: b?["Height"] as? Double ?? 0)
        }
    }
}
