import AppKit
import Combine

/// 在 Stackvane 視窗裡依序執行更新，提供每一項和整體的進度。
@MainActor
final class Runner: ObservableObject {
    static let shared = Runner()

    enum Status: Equatable {
        case queued
        case running
        case done
        case failed(String)
        case cancelled

        var finished: Bool { self == .done || self == .cancelled || { if case .failed = self { true } else { false } }() }
    }

    struct Job: Identifiable {
        let id: String          // = Item.id
        let item: Item
        var status: Status = .queued
        var progress: Double = 0
        var phase = ""
        var started: Date?
        var ended: Date?
    }

    @Published private(set) var jobs: [Job] = []
    @Published private(set) var log: [String] = []
    @Published private(set) var running = false
    @Published private(set) var finishedAt: Date?

    private var current: Process?
    private var cancelRequested = false
    private var ticker: Timer?

    var completedCount: Int { jobs.filter { $0.status.finished }.count }
    var failedCount: Int { jobs.filter { if case .failed = $0.status { true } else { false } }.count }
    var currentJob: Job? { jobs.first { $0.status == .running } }
    var overall: Double {
        guard !jobs.isEmpty else { return 0 }
        let sum = jobs.reduce(0.0) { $0 + ($1.status.finished ? 1 : ($1.status == .running ? $1.progress : 0)) }
        return sum / Double(jobs.count)
    }

    func job(for id: String) -> Job? { jobs.first { $0.id == id } }

    /// 把項目加入佇列；正在跑的話接在後面。
    func start(_ items: [Item]) {
        if items.contains(where: { $0.source == .macOS && $0.hasUpdate }) { Updater.openSoftwareUpdate() }
        let new = items.filter { $0.update != nil && $0.source != .macOS && job(for: $0.id).map { $0.status.finished } ?? true }
        guard !new.isEmpty else { return }
        if !running { jobs.removeAll { $0.status.finished }; log.removeAll(); finishedAt = nil }
        for it in new {
            jobs.removeAll { $0.id == it.id }
            jobs.append(Job(id: it.id, item: it))
        }
        if !running { runQueue() }
    }

    func cancel() {
        cancelRequested = true
        if let p = current { Shell.terminateThenKill(p) }
    }

    /// 清掉已完成的結果
    func clear() {
        guard !running else { return }
        jobs.removeAll()
        log.removeAll()
        finishedAt = nil
    }

    private func runQueue() {
        running = true
        cancelRequested = false
        Updater.prepareAskpass()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
            Task { @MainActor in Runner.shared.creep() }
        }
        Task.detached(priority: .userInitiated) {
            while true {
                let next: Job? = await MainActor.run {
                    guard !Runner.shared.cancelRequested,
                          let i = Runner.shared.jobs.firstIndex(where: { $0.status == .queued }) else { return nil }
                    Runner.shared.jobs[i].status = .running
                    Runner.shared.jobs[i].started = Date()
                    Runner.shared.jobs[i].phase = L("Starting…")
                    return Runner.shared.jobs[i]
                }
                guard let job = next, let cmd = job.item.update else { break }
                await MainActor.run { Runner.shared.append("▶ \(job.item.name)  \(job.item.version) → \(job.item.latest ?? L("latest"))") }

                let program = cmd.sudo ? "/usr/bin/sudo" : cmd.program
                let args = cmd.sudo ? ["-A", Shell.which(cmd.program) ?? cmd.program] + cmd.args : cmd.args
                let code = Shell.stream(program, args, extraEnv: Updater.askpassEnv,
                                        onStart: { p in DispatchQueue.main.async { Runner.shared.current = p } },
                                        onLine: { line in DispatchQueue.main.async { Runner.shared.handle(line, for: job.id) } })
                await MainActor.run { Runner.shared.finish(job.id, code: code) }
            }
            await MainActor.run { Runner.shared.allDone() }
        }
    }

    private func handle(_ line: String, for id: String) {
        append(line)
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        if let (p, phase) = Self.parse(line) {
            if p > jobs[i].progress { jobs[i].progress = p }
            if let phase { jobs[i].phase = phase }
        }
    }

    /// 沒有明確進度時，讓進度條慢慢往前爬，但不超過 90%
    private func creep() {
        guard let i = jobs.firstIndex(where: { $0.status == .running }), let s = jobs[i].started else { return }
        let t = Date().timeIntervalSince(s)
        let c = 0.85 * (1 - exp(-t / 45))
        if c > jobs[i].progress { jobs[i].progress = min(c, 0.9) }
        objectWillChange.send()   // 讓經過時間也跟著更新
    }

    private func finish(_ id: String, code: Int32) {
        current = nil
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        jobs[i].ended = Date()
        if cancelRequested {
            jobs[i].status = .cancelled
            jobs[i].phase = L("Cancelled")
        } else if code == 0 {
            jobs[i].status = .done
            jobs[i].progress = 1
            jobs[i].phase = L("Done")
        } else {
            let last = log.last { !$0.hasPrefix("▶") } ?? ""
            jobs[i].status = .failed(last)
            jobs[i].phase = L("Failed")
        }
        append(jobs[i].status == .done ? "✔ " + L("Done") : "✘ " + jobs[i].phase)
    }

    private func allDone() {
        ticker?.invalidate()
        ticker = nil
        for i in jobs.indices where jobs[i].status == .queued {
            jobs[i].status = .cancelled
            jobs[i].phase = L("Cancelled")
        }
        // 用到 Homebrew 時，順便清掉舊版本
        if jobs.contains(where: { $0.status == .done && $0.item.update?.program == "brew" }) {
            append("🧹 " + L("Removing old Homebrew versions…"))
            Task.detached {
                let r = Shell.run("brew", ["cleanup", "--prune=30"], timeout: 600)
                let last = (r.out + r.err).split(separator: "\n").last.map(String.init) ?? ""
                await MainActor.run { if !last.isEmpty { Runner.shared.append(last) } }
            }
        }
        running = false
        finishedAt = Date()
        current = nil
        Log.info("updates finished: \(completedCount - failedCount) ok, \(failedCount) failed")
        Store.shared.refresh(checkUpdates: true)
    }

    private func append(_ s: String) {
        log.append(s)
        if log.count > 400 { log.removeFirst(log.count - 400) }
    }

    /// 從輸出判斷目前做到哪一步。回傳（進度, 階段文字）。
    static func parse(_ line: String) -> (Double, String?)? {
        let l = line.lowercased()
        // 明確的百分比（mas、curl、npm 等）
        if let r = line.range(of: #"(\d{1,3}(\.\d)?)\s?%"#, options: .regularExpression),
           let v = Double(line[r].replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)), v <= 100 {
            return (0.1 + 0.6 * v / 100, L("Downloading %@%%", Int(v)))
        }
        let steps: [(String, Double, String)] = [
            ("==> fetching", 0.12, "Downloading…"), ("==> downloading", 0.18, "Downloading…"), ("downloading", 0.2, "Downloading…"),
            ("==> upgrading", 0.45, "Upgrading…"), ("==> verifying", 0.5, "Verifying…"),
            ("==> pouring", 0.65, "Installing…"), ("==> installing", 0.7, "Installing…"), ("installing", 0.7, "Installing…"),
            ("==> moving", 0.78, "Installing…"), ("==> uninstalling", 0.6, "Removing old version…"),
            ("==> purging", 0.85, "Cleaning up…"), ("==> linking", 0.88, "Linking…"), ("compiling", 0.5, "Compiling…"),
            ("🍺", 0.95, "Finishing…"), ("added ", 0.9, "Finishing…"), ("changed ", 0.9, "Finishing…"),
            ("installed", 0.92, "Finishing…"), ("updated", 0.9, "Finishing…"),
        ]
        for (k, p, phase) in steps where l.contains(k) { return (p, L(phase)) }
        return nil
    }
}
