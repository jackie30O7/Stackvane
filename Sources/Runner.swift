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
        var lines: [String] = []          // 這一項自己的輸出（最後 80 行），用來判斷失敗原因
        var failure: Failure?
    }

    /// 失敗原因：從輸出裡認出常見的情況，換成看得懂的說明
    enum Failure: Equatable {
        case appManagement, automation, password, network, disk, checksum
        case other(String)

        /// 是不是權限造成的（可以用權限精靈解決）
        var isPermission: Bool { self == .appManagement || self == .automation }

        var text: String {
            switch self {
            case .appManagement: L("macOS blocked replacing the app: Stackvane needs the App Management permission.")
            case .automation: L("macOS blocked quitting the app: allow Stackvane in Automation.")
            case .password: L("The administrator password was not entered or was wrong.")
            case .network: L("Could not connect to the download server. Check your internet connection and try again.")
            case .disk: L("Not enough disk space.")
            case .checksum: L("The download was damaged. Try again.")
            case .other(let s): s
            }
        }

        static func diagnose(_ lines: [String]) -> Failure {
            let all = lines.joined(separator: "\n").lowercased()
            let rules: [(Failure, [String])] = [
                (.automation, ["not authorized to send apple events", "-1743", "erraeeventnotpermitted"]),
                (.appManagement, ["operation not permitted", "not permitted to modify", "apply2files"]),
                (.password, ["no password was provided", "incorrect password", "a password is required", "sorry, try again",
                             "a terminal is required", "authentication failed"]),
                (.disk, ["no space left on device", "not enough space", "disk full"]),
                (.checksum, ["sha256 mismatch", "checksum mismatch", "checksum does not match"]),
                (.network, ["could not resolve host", "curl: (6)", "curl: (7)", "curl: (28)", "curl: (35)", "curl: (56)",
                            "failed to connect", "network is unreachable", "enotfound", "econnreset", "etimedout",
                            "timed out", "the internet connection appears to be offline"]),
            ]
            for (f, keys) in rules where keys.contains(where: all.contains) { return f }
            // 認不出來：優先用最後一行 Error，否則用最後一行輸出
            let meaningful = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            let err = meaningful.last { $0.lowercased().contains("error") }
            return .other((err ?? meaningful.last ?? L("Unknown error")).trimmingCharacters(in: .whitespaces))
        }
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
    var failedJobs: [Job] { jobs.filter { if case .failed = $0.status { true } else { false } } }
    /// 有失敗是權限造成的
    var hasPermissionFailure: Bool { failedJobs.contains { $0.failure?.isPermission == true } }
    var overall: Double {
        guard !jobs.isEmpty else { return 0 }
        let sum = jobs.reduce(0.0) { $0 + ($1.status.finished ? 1 : ($1.status == .running ? $1.progress : 0)) }
        return sum / Double(jobs.count)
    }

    func job(for id: String) -> Job? { jobs.first { $0.id == id } }

    /// 把項目加入佇列；正在跑的話接在後面。
    func start(_ items: [Item]) {
        if items.contains(where: { $0.source == .macOS && $0.hasUpdate }) { Updater.openSoftwareUpdate() }
        var new = items.filter { $0.update != nil && $0.source != .macOS && job(for: $0.id).map { $0.status.finished } ?? true }
        // 更新 Stackvane 自己會在最後重新啟動 Stackvane，所以排在最後面
        let isSelf: (Item) -> Bool = { $0.path == Bundle.main.bundlePath }
        new = new.filter { !isSelf($0) } + new.filter(isSelf)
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

    /// 測試用：放兩個假的失敗結果，用來看失敗清單長什麼樣子（不會執行任何更新）
    func injectTestFailures(_ items: [Item]) {
        guard !running else { return }
        jobs.removeAll(); log.removeAll()
        let samples: [Failure] = [.appManagement, .network]
        for (it, f) in zip(items, samples) {
            var j = Job(id: it.id, item: it)
            j.status = .failed(f.text); j.failure = f; j.phase = L("Failed"); j.progress = 1
            jobs.append(j)
        }
        finishedAt = Date()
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
        jobs[i].lines.append(line)
        if jobs[i].lines.count > 80 { jobs[i].lines.removeFirst(jobs[i].lines.count - 80) }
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
            if jobs[i].item.source == .brewCask { Permissions.record(caskUpdateSucceeded: true, blockedByAppManagement: false) }
            record(jobs[i], ok: true)
        } else {
            let f = Failure.diagnose(jobs[i].lines)
            jobs[i].failure = f
            if f == .appManagement { Permissions.record(caskUpdateSucceeded: false, blockedByAppManagement: true) }
            jobs[i].status = .failed(f.text)
            record(jobs[i], ok: false)
            jobs[i].phase = L("Failed")
            Log.info("update failed: \(jobs[i].item.id) code=\(code) reason=\(f.text)")
        }
        append(jobs[i].status == .done ? "✔ " + L("Done") : "✘ " + jobs[i].phase + (jobs[i].failure.map { "：" + $0.text } ?? ""))
    }

    /// 更新某個套件後，用到它的其他套件可能還連著已被刪掉的舊函式庫（例如 simdjson 更新後 node 就打不開）。
    /// 逐一用 brew linkage --test 檢查，壞掉的：有新版就升級，沒有就重新安裝。
    nonisolated static func repairDependents(of formulas: [String]) -> [String] {
        var deps = Set<String>()
        for f in formulas {
            let r = Shell.run("brew", ["uses", "--installed", "--recursive", f], timeout: 120)
            for l in r.out.split(separator: "\n") { deps.insert(String(l).trimmingCharacters(in: .whitespaces)) }
        }
        deps.remove("")
        guard !deps.isEmpty else { return [] }
        let broken = deps.sorted().filter { !Shell.run("brew", ["linkage", "--test", $0], timeout: 120).ok }
        guard !broken.isEmpty else { return ["✔ " + L("Packages that depend on them still work")] }
        Log.info("broken dependents: \(broken)")
        var out = ["⚠️ " + L("Broken after the update, repairing: %@", broken.joined(separator: ", "))]
        let outdated = Set(Shell.run("brew", ["outdated", "--formula", "--quiet"], timeout: 120).out
            .split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) })
        let up = broken.filter { outdated.contains($0) }, re = broken.filter { !outdated.contains($0) }
        if !up.isEmpty { _ = Shell.run("brew", ["upgrade", "--formula"] + up, timeout: 1800) }
        if !re.isEmpty { _ = Shell.run("brew", ["reinstall", "--formula"] + re, timeout: 1800) }
        let still = broken.filter { !Shell.run("brew", ["linkage", "--test", $0], timeout: 120).ok }
        out.append(still.isEmpty ? "✔ " + L("Repaired: %@", broken.joined(separator: ", "))
                                 : "✘ " + L("Still broken: %@", still.joined(separator: ", ")))
        return out
    }

    private func record(_ j: Job, ok: Bool) {
        UpdateHistory.shared.add(.init(date: j.ended ?? Date(), name: j.item.name, source: j.item.source.title,
                                       from: j.item.version, to: j.item.latest ?? "", ok: ok, reason: j.failure?.text))
    }

    private func allDone() {
        ticker?.invalidate()
        ticker = nil
        for i in jobs.indices where jobs[i].status == .queued {
            jobs[i].status = .cancelled
            jobs[i].phase = L("Cancelled")
        }
        // 用到 Homebrew 時：先確認相依的套件還能用，再清掉舊版本
        if jobs.contains(where: { $0.status == .done && $0.item.update?.program == "brew" }) {
            let formulas = jobs.filter { $0.status == .done && $0.item.source == .brewFormula }.map(\.item.key)
            Task.detached {
                if !formulas.isEmpty {
                    await MainActor.run { Runner.shared.append("🔗 " + L("Checking packages that depend on the updated ones…")) }
                    let msg = Runner.repairDependents(of: formulas)
                    await MainActor.run { for m in msg { Runner.shared.append(m) } }
                }
                await MainActor.run { Runner.shared.append("🧹 " + L("Removing old Homebrew versions…")) }
                let r = Shell.run("brew", ["cleanup", "--prune=30"], timeout: 600)
                let last = (r.out + r.err).split(separator: "\n").last.map(String.init) ?? ""
                await MainActor.run { if !last.isEmpty { Runner.shared.append(last) } }
            }
        }
        running = false
        finishedAt = Date()
        current = nil
        Log.info("updates finished: \(completedCount - failedCount) ok, \(failedCount) failed")
        AutoUpdate.finished(jobs)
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
