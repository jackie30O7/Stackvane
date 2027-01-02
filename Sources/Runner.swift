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
        /// 解除安裝的紀錄編號：可以用來放回去
        var undo: String? { lines.last { $0.hasPrefix("put-back: ") }.map { String($0.dropFirst(10)) } }
        /// 已經開始換掉 App（舊的移走、新的還沒裝好）
        var replacingApp = false
        /// 做完後顯示的字
        var doneText: String {
            switch item.action {
            case .update: L("Updated")
            case .install: L("Installed")
            case .remove: L("Removed")
            case .restore: L("Put back")
            }
        }
    }

    /// 失敗原因：從輸出裡認出常見的情況，換成看得懂的說明
    enum Failure: Equatable {
        case appManagement, automation, password, network, disk, checksum, stillRunning, leftovers, notPutBack, appStore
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
            case .stillRunning: L("The app is still open. Quit it, then try again.")
            case .leftovers: L("The app was removed, but some of its files could not be moved. Turn on Full Disk Access for Stackvane, then try again.")
            case .notPutBack: L("Some files could not be put back. They are still in the Trash, unless it was emptied. You can drag them out in Finder.")
            case .checksum: L("The download was damaged. Try again.")
            case .appStore: L("The App Store did not complete this and gave no reason. Make sure you are signed in to the App Store and try again, or do it in the App Store.") + " " + L("Apple may ask for Touch ID or your Apple Account password. That window can be hidden behind others.")
            case .other(let s): s
            }
        }

        /// app：更新的是 App（才會被「App 管理」權限擋下；npm 等工具的同一句錯誤是別的原因）
        static func diagnose(_ lines: [String], app: Bool = true) -> Failure {
            let all = lines.joined(separator: "\n").lowercased()
            let rules: [(Failure, [String])] = [
                (.stillRunning, ["is still running; nothing was removed"]),
                (.automation, ["not authorized to send apple events", "-1743", "erraeeventnotpermitted"]),
                (.appManagement, ["operation not permitted", "not permitted to modify", "apply2files"]),
                (.password, ["no password was provided", "incorrect password", "a password is required", "sorry, try again",
                             "a terminal is required", "authentication failed"]),
                (.disk, ["no space left on device", "not enough space", "disk full"]),
                (.checksum, ["sha256 mismatch", "checksum mismatch", "checksum does not match"]),
                (.network, ["could not resolve host", "curl: (6)", "curl: (7)", "curl: (28)", "curl: (35)", "curl: (56)",
                            "failed to connect", "network is unreachable", "enotfound", "econnreset", "etimedout",
                            "timed out", "the internet connection appears to be offline"]),
                (.appStore, ["iserrordomain", "no downloads initiated"]),      // Apple 只回錯誤碼；完整內容留在紀錄裡
            ]
            // App 已經移走，只有殘留檔案移不動（沒輸入密碼的另外說明）
            if all.contains("leftovers-kept:"), !rules.contains(where: { $0.0 == .password && $0.1.contains(where: all.contains) }) { return .leftovers }
            if all.contains("not-put-back:"), !rules.contains(where: { $0.0 == .password && $0.1.contains(where: all.contains) }) { return .notPutBack }
            for (f, keys) in rules where keys.contains(where: all.contains) && (app || f != .appManagement) { return f }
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
    private var stopSent = false   // 真的叫目前這一項停下來了（正在換 App 的會讓它做完）
    /// 這一輪更新的管理員密碼：只放在記憶體，這一輪結束就清掉；一輪只問一次
    private var sudoPassword: String?
    private var sudoDeclined = false
    private let prompts = PromptWatcher()
    private var wrongPassword = false
    private var triedSavedPassword = false   // 這一輪已經用過鑰匙圈裡的密碼
    private var currentJobID: String?
    private var askpassPIDs = Set<Int32>()   // 同一個 sudo 又來要密碼 = 上一次的密碼錯了
    private var ticker: Timer?

    var completedCount: Int { jobs.filter { $0.status.finished }.count }
    var updatedCount: Int { jobs.filter { $0.status == .done }.count }
    var cancelledCount: Int { jobs.filter { $0.status == .cancelled }.count }
    /// 做完後的摘要：取消的另外列，不算成已更新
    /// 全部都是更新，沒有安裝或移除
    private var onlyUpdates: Bool { jobs.allSatisfy { $0.item.action == .update } }
    /// 進行中的標題
    var headline: String {
        let n = min(completedCount + 1, jobs.count)
        return onlyUpdates ? L("Updating %@ of %@", n, jobs.count) : L("In progress: %@ of %@", n, jobs.count)
    }
    var summary: String {
        (onlyUpdates ? L("Finished: %@ updated, %@ failed", updatedCount, failedCount) : L("Finished: %@ done, %@ failed", updatedCount, failedCount))
            + (cancelledCount > 0 ? " · \(L("Cancelled")) \(cancelledCount)" : "")
    }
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

    /// 清單上要顯示的結果。過時的不顯示，讓更新按鈕回來：之後又出了更新的版本，或這一輪已經結束的「已取消」
    func shownJob(for item: Item) -> Job? {
        guard let j = job(for: item.id) else { return nil }
        guard j.status.finished else { return j }
        if j.status == .cancelled && !running { return nil }
        return item.hasUpdate && item.latest != j.item.latest ? nil : j
    }

    /// 把項目加入佇列；正在跑的話接在後面。
    func start(_ items: [Item]) {
        if items.contains(where: { $0.source == .macOS && $0.hasUpdate }) { Updater.openSoftwareUpdate() }
        var new = items.filter { $0.update != nil && $0.source != .macOS && job(for: $0.id).map { $0.status.finished } ?? true }
        // 更新 Stackvane 自己會在最後重新啟動 Stackvane，所以排在最後面
        let isSelf: (Item) -> Bool = { $0.path == Bundle.main.bundlePath }
        new = new.filter { !isSelf($0) } + new.filter(isSelf)
        guard !new.isEmpty else { return }
        // 之前按了取消密碼，現在又自己加了要密碼的項目：再問一次（解除安裝事先不知道要不要密碼，一律可以再問）
        if new.contains(where: { $0.update?.sudo == true || $0.mayAskPassword || $0.action == .remove || $0.action == .restore }) { sudoDeclined = false }
        if !running { jobs.removeAll { $0.status.finished }; log.removeAll(); finishedAt = nil }
        for it in new {
            jobs.removeAll { $0.id == it.id }
            jobs.append(Job(id: it.id, item: it))
        }
        if !running { runQueue() }
    }

    func cancel() {
        cancelRequested = true
        // 還在排隊的立刻取消；取消之後才加進來的不受影響
        for i in jobs.indices where jobs[i].status == .queued {
            jobs[i].status = .cancelled
            jobs[i].phase = L("Cancelled")
            Uninstaller.discardPlan(jobs[i].item)
            settle(jobs[i], .cancelled)
        }
        if let p = current { stop(p) }
    }

    /// 停下目前這一項
    private func stop(_ p: Process) {
        guard let job = currentJob, p.isRunning else { return }
        // Homebrew 被中斷時不會把舊的 App 放回去，App 會不見：已經在換的就讓它裝完
        if job.replacingApp {
            if let i = jobs.firstIndex(where: { $0.id == job.id }) { jobs[i].phase = L("Finishing…") }
            return
        }
        stopSent = true
        guard job.item.update?.sudo == true, let pw = sudoPassword else {
            // Homebrew 停下來前要收拾，多給它一點時間
            Shell.terminateThenKill(p, grace: job.item.update?.program == "brew" ? 5 : 1)
            return
        }
        // 用管理員身分執行的程式，一般身分停不了：用這一輪的密碼請 sudo 來停
        let pid = String(p.processIdentifier)
        // 用自己的執行緒：系統共用的佇列可能被背景下載占住，要等很久才輪得到
        Thread.detachNewThread {
            for cmd in [["/bin/kill", "-TERM", pid], ["/usr/bin/pkill", "-TERM", "-P", pid]] where p.isRunning {
                _ = Shell.stream(Shell.sudo, ["-S", "-p", "", "--"] + cmd, input: pw, onStart: { _ in }, onLine: { _ in })
                for _ in 0..<20 where p.isRunning { Thread.sleep(forTimeInterval: 0.1) }
            }
        }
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

    #if DEBUG
    var testDeclined: Bool { get { sudoDeclined } set { sudoDeclined = newValue } }
    func testPassword(_ p: String) { sudoPassword = p }   // 自動測試用：不跳出密碼視窗
    /// 有存密碼時不會跳出視窗；沒有存的情況不能在測試裡呼叫
    func testSavedPassword() -> String? {
        defer { sudoPassword = nil; triedSavedPassword = false }
        return passwordForSudo(Job(id: "x", item: Item(name: "x", source: .manual, key: "x", version: "")))
    }
    #endif

    /// 清掉已完成的結果
    func clear() {
        guard !running else { return }
        jobs.removeAll()
        log.removeAll()
        finishedAt = nil
    }

    nonisolated static func title(_ it: Item) -> String {
        switch it.action {
        case .update: "▶ \(it.name)  \(it.version) → \(it.latest ?? L("latest"))"
        case .restore: "▶ \(L("Put Back")): \(it.name)"
        case .install, .remove: "▶ \(it.update?.args.first == "--uninstall" ? "\(L("Uninstall")): \(it.name)" : it.update?.shellLine ?? it.name)"
        }
    }

    private func runQueue() {
        running = true
        cancelRequested = false
        AskpassServer.shared.start { pid in
            DispatchQueue.main.sync { MainActor.assumeIsolated { Runner.shared.passwordForAskpass(pid: pid) } }
        }
        Updater.prepareAskpass(token: AskpassServer.shared.token)
        ticker = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
            Task { @MainActor in Runner.shared.creep() }
        }
        Task.detached(priority: .userInitiated) {
            while true {
                let next: Job? = await MainActor.run {
                    guard !Runner.shared.cancelRequested,
                          let i = Runner.shared.jobs.firstIndex(where: { $0.status == .queued }) else { return nil }
                    Runner.shared.stopSent = false
                    Runner.shared.jobs[i].status = .running
                    Runner.shared.jobs[i].started = Date()
                    Runner.shared.jobs[i].phase = L("Starting…")
                    return Runner.shared.jobs[i]
                }
                guard let job = next, let cmd = job.item.update else { break }
                await MainActor.run { Runner.shared.append(Runner.title(job.item)) }

                await MainActor.run { Runner.shared.currentJobID = job.id }
                // 需要 sudo 的項目：這一輪第一次用到時問一次密碼（視窗會列出是哪些項目要用），之後沿用
                var password: String? = nil
                if cmd.sudo {
                    password = await MainActor.run { Runner.shared.passwordForSudo(job) }
                    if password == nil {
                        await MainActor.run {
                            Runner.shared.handle("sudo: no password was provided", for: job.id)
                            Runner.shared.finish(job.id, code: 1)
                        }
                        continue
                    }
                }
                // Homebrew App 安裝時，安裝程式自己可能會叫 sudo：密碼視窗要說是哪一個項目
                await MainActor.run { Updater.setAskpassContext(job.item) }
                let program = cmd.sudo ? Shell.sudo : cmd.program
                let args = cmd.sudo ? ["-S", "-p", "", "--", Shell.which(cmd.program) ?? cmd.program] + cmd.args : cmd.args
                var env = job.item.source == .brewCask || job.item.action == .remove || job.item.action == .restore ? Updater.askpassEnv : [:]
                if job.item.action == .remove { env["HOMEBREW_NO_AUTOREMOVE"] = "1" }   // 只移除使用者確認的這一項
                // 安裝新軟體要用新的目錄（太舊時 Homebrew 會自己更新），不然會找不到或下載到已經下架的版本
                if job.item.action == .install { env["HOMEBREW_NO_AUTO_UPDATE"] = "" }
                var sawWrongPassword = false
                let fromStore = job.item.source == .appStore && job.item.action != .remove && job.item.action != .restore
                if fromStore { await MainActor.run { Runner.shared.prompts.start() } }
                let code = Shell.stream(program, args, extraEnv: env, input: password,
                                        onStart: { p in DispatchQueue.main.async {
                                            Runner.shared.current = p
                                            // 程序啟動的那一瞬間就按了停止：現在才拿得到它，補上停止
                                            if Runner.shared.cancelRequested { Runner.shared.stop(p) }
                                        } },
                                        onLine: { line in
                                            if Runner.isWrongPassword(line) { sawWrongPassword = true }
                                            DispatchQueue.main.async { Runner.shared.handle(line, for: job.id) }
                                        })
                let wrong = sawWrongPassword
                await MainActor.run {
                    if fromStore { Runner.shared.prompts.stop() }
                    if cmd.sudo && code != 0 && wrong { Runner.shared.sudoPassword = nil; Runner.shared.wrongPassword = true }   // 密碼錯了：下一個項目再問一次
                    Runner.shared.finish(job.id, code: code)
                }
            }
            await MainActor.run { Runner.shared.allDone() }
        }
    }

    private func handle(_ line: String, for id: String) {
        append(line)
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        jobs[i].lines.append(line)
        if jobs[i].lines.count > 80 { jobs[i].lines.removeFirst(jobs[i].lines.count - 80) }
        let source = jobs[i].item.source
        if source == .brewCask && Self.startsReplacing(line) || jobs[i].item.action == .remove && line == "Removing…" || jobs[i].item.action == .restore && line == "Putting back…" || jobs[i].item.update?.program == "/bin/bash" && line == "Installing…" { jobs[i].replacingApp = true }
        if let (p, phase) = Self.parse(line) {
            if p > jobs[i].progress { jobs[i].progress = p }
            if let phase { jobs[i].phase = cancelRequested ? L("Finishing…") : phase }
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
        Uninstaller.discardPlan(jobs[i].item)
        if cancelRequested && stopSent && code != 0 {   // 按取消的瞬間剛好做完，還是算完成
            jobs[i].status = .cancelled
            jobs[i].phase = L("Cancelled")
            settle(jobs[i], .cancelled)
        } else if code == 0 {
            jobs[i].status = .done
            jobs[i].progress = 1
            jobs[i].phase = L("Done")
            if jobs[i].item.source == .brewCask, jobs[i].item.action == .update { Permissions.record(caskUpdateSucceeded: true, blockedByAppManagement: false) }
            record(jobs[i], ok: true)
            settle(jobs[i], .done)
        } else {
            let f = Failure.diagnose(jobs[i].lines, app: jobs[i].item.source.group == .apps)
            jobs[i].failure = f
            if f == .appManagement { Permissions.record(caskUpdateSucceeded: false, blockedByAppManagement: true) }
            jobs[i].status = .failed(f.text)
            record(jobs[i], ok: false)
            settle(jobs[i], .failed(permission: f.isPermission, password: f == .password))
            jobs[i].phase = L("Failed")
            Log.info("update failed: \(jobs[i].item.id) code=\(code) reason=\(f.text)")
        }
        append(jobs[i].status == .done ? "✔ " + L("Done") : "✘ " + jobs[i].phase + (jobs[i].failure.map { "：" + $0.text } ?? ""))
    }

    /// 解除安裝沒做完的要記住，做完或放回去的就不用了
    private func settle(_ j: Job, _ outcome: PendingUninstall.Outcome) {
        guard let path = j.item.path else { return }
        switch j.item.update?.args.first {
        case "--uninstall": PendingUninstall.finished(path, outcome, record: j.undo, access: Uninstaller.canReadPrivateData)
        case "--put-back": if case .done = outcome { PendingUninstall.drop(path) }
        default: break
        }
    }

    /// 更新某個套件後，用到它的其他套件可能還連著已被刪掉的舊函式庫（例如 simdjson 更新後 node 就打不開）。
    /// 逐一用 brew linkage --test 檢查，壞掉的：有新版就升級，沒有就重新安裝。
    nonisolated static func repairDependents(of formulas: [String]) -> [String] {
        var deps = Set<String>()
        for f in formulas {
            let r = Shell.run("brew", ["uses", "--installed", "--recursive", "--formula", f], timeout: 120)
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
                                       from: j.item.version, to: j.item.latest ?? "", ok: ok, reason: j.failure?.text,
                                       action: j.item.action == .update ? nil : j.item.action.rawValue, undo: j.undo))
    }

    /// 問管理員密碼。視窗會列出這一輪所有需要密碼的項目；按取消就這一輪都不再問
    /// Homebrew 安裝程式透過 askpass 來要密碼
    fileprivate func passwordForAskpass(pid: Int32) -> String? {
        guard let id = currentJobID, let job = jobs.first(where: { $0.id == id }) else { return nil }
        if askpassPIDs.contains(pid) { sudoPassword = nil; wrongPassword = true }
        askpassPIDs.insert(pid)
        return passwordForSudo(job)
    }

    private func passwordForSudo(_ job: Job) -> String? {
        if let p = sudoPassword { return p }
        if sudoDeclined { return nil }
        // 使用者選擇記住密碼：先用鑰匙圈裡的。sudo 說不對就刪掉，改成詢問
        let vault = PasswordVault.shared
        if triedSavedPassword { if wrongPassword { vault.forget() } }
        else if !wrongPassword, let p = vault.password() { triedSavedPassword = true; sudoPassword = p; return p }
        let rows = jobs.filter { $0.id == job.id || $0.status == .queued && ($0.item.update?.sudo == true || $0.item.mayAskPassword) }
            .map { (name: "\($0.item.name)（\($0.item.source.title)）", path: $0.item.path) }
        let a = NSAlert()
        a.messageText = L("Stackvane needs administrator rights")
        a.informativeText = (wrongPassword ? L("The password was incorrect. Try again.") + "\n\n" : "") + L(!onlyUpdates ? "These items need your login password:" : rows.count == 1 ? "This update needs your login password to install:" : "These updates need your login password to install:")
            + "\n" + L("You're asked once for this round of updates. The password is passed only to macOS (sudo), is not saved, and is forgotten when the updates finish.")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = L("Login password")
        let remember = NSButton(checkboxWithTitle: L("Save in Keychain so Stackvane doesn't ask again"), target: nil, action: nil)
        a.accessoryView = Updater.passwordAccessory(rows, field: field, remember: remember)
        a.addButton(withTitle: L("OK"))
        a.addButton(withTitle: L("Cancel"))
        a.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        wrongPassword = false
        guard a.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty else { sudoDeclined = true; return nil }
        sudoPassword = field.stringValue
        // 密碼打錯時不存，sudo 會再問一次
        if remember.state == .on, PasswordVault.verify(field.stringValue), !vault.save(field.stringValue) { append("⚠️ " + L("The password could not be saved in the Keychain.")) }
        return sudoPassword
    }

    private func allDone() {
        ticker?.invalidate()
        ticker = nil
        // 剛好在這一輪收尾時又加進來的項目：接著跑
        if jobs.contains(where: { $0.status == .queued }) {
            runQueue()
            return
        }
        sudoPassword = nil
        sudoDeclined = false
        wrongPassword = false
        triedSavedPassword = false
        currentJobID = nil
        askpassPIDs.removeAll()
        AskpassServer.shared.stop()
        Updater.setAskpassContext(nil)
        // 用到 Homebrew 時：先確認相依的套件還能用，再清掉舊版本
        if jobs.contains(where: { $0.status == .done && $0.item.action == .update && $0.item.update?.program == "brew" }) {
            let formulas = jobs.filter { $0.status == .done && $0.item.action == .update && $0.item.source == .brewFormula }.map(\.item.key)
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
                await MainActor.run { Runner.shared.wrapUp() }   // Homebrew 收尾做完才重新檢查，避免兩個 brew 同時跑
            }
            return
        }
        wrapUp()
    }

    private func wrapUp() {
        // Homebrew 收尾（可能要幾分鐘）時又按了更新：接著跑，不要卡在等待中
        if jobs.contains(where: { $0.status == .queued }) { runQueue(); return }
        running = false
        finishedAt = Date()
        current = nil
        Log.info("updates finished: \(updatedCount) ok, \(failedCount) failed, \(cancelledCount) cancelled")
        AutoUpdate.finished(jobs)
        Store.shared.refresh(checkUpdates: true)
    }

    private func append(_ s: String) {
        log.append(s)
        if log.count > 400 { log.removeFirst(log.count - 400) }
    }

    /// sudo 說密碼錯了。只認 sudo 的句子：「Please try again later」之類是別的問題
    nonisolated static func isWrongPassword(_ line: String) -> Bool {
        let l = line.lowercased()
        return l.contains("sorry, try again") || l.contains("incorrect password")
    }

    /// Homebrew 開始換 App 的那一行：「==> Upgrading 名稱」（開頭的「Upgrading 2 outdated packages」不算）
    nonisolated static func startsReplacing(_ line: String) -> Bool {
        if line.hasPrefix("==> Upgrading ") { return !line.contains(" outdated ") }
        return ["==> Backing up ", "==> Removing ", "==> Moving ", "==> Uninstalling ", "==> Installing "].contains { line.hasPrefix($0) }
    }

    /// 從輸出判斷目前做到哪一步。回傳（進度, 階段文字）。
    static func parse(_ line: String) -> (Double, String?)? {
        let l = line.lowercased()
        // 明確的百分比（mas、curl、npm 等）
        if let r = line.range(of: #"(?<![\d.])(\d{1,3}(\.\d+)?)\s?%"#, options: .regularExpression),
           let v = Double(line[r].replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)), v <= 100 {
            return (0.1 + 0.6 * v / 100, L("Downloading %@%%", Int(v)))
        }
        let steps: [(String, Double, String)] = [
            ("removing…", 0.4, "Removing…"), ("putting back…", 0.4, "Putting back…"), ("==> fetching", 0.12, "Downloading…"), ("==> downloading", 0.18, "Downloading…"), ("downloading", 0.2, "Downloading…"),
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
