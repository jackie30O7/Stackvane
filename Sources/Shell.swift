import Foundation

/// 執行外部指令（brew、mas、npm…）。
///
/// 一律用「程式 + 參數陣列」直接啟動，不經過 /bin/sh，所以套件名稱之類的字串
/// 永遠不會被 shell 解讀。這個做法，以及逾時先送 SIGTERM、1 秒後再 SIGKILL 的
/// terminateThenKill，改寫自 Applite 的 Shell.swift（MIT，Copyright (c) 2023-2026
/// Milán Várady），見 THIRD_PARTY_NOTICES.md。
enum Shell {
    struct Result {
        var out: String
        var err: String
        var code: Int32
        var timedOut: Bool
        var ok: Bool { code == 0 && !timedOut }
    }

    static let home = FileManager.default.homeDirectoryForCurrentUser.path

    /// GUI App 啟動時沒有終端機的 PATH，這裡補上各安裝管理工具的位置。
    /// 測試用：STACKVANE_TEST_PATH 裡的資料夾優先（用假的工具測試解析）
    static let searchPath: [String] = testBare ? ["/usr/bin", "/bin", "/usr/sbin", "/sbin"] : testPath + [
        "/opt/homebrew/bin", "/opt/homebrew/sbin",          // Homebrew（Apple 晶片）
        "/opt/homebrew/opt/rustup/bin",                      // Homebrew 的 rustup
        "/usr/local/bin", "/usr/local/sbin",                 // Homebrew（Intel）
        home + "/.cargo/bin", home + "/go/bin", home + "/.local/bin",
        "/opt/local/bin", "/opt/local/sbin",                 // MacPorts
        home + "/.nix-profile/bin", "/nix/var/nix/profiles/default/bin",   // Nix
        home + "/miniforge3/bin", home + "/miniconda3/bin", home + "/anaconda3/bin",   // conda
        home + "/.local/share/mise/bin",
        // 沒有在 VS Code 裡裝過「code」指令時，用 App 裡附的
        "/Applications/Visual Studio Code.app/Contents/Resources/app/bin",
        home + "/Applications/Visual Studio Code.app/Contents/Resources/app/bin",
        "/usr/bin", "/bin", "/usr/sbin", "/sbin",
    ]

    static var environment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = searchPath.joined(separator: ":")
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        env["HOMEBREW_NO_ENV_HINTS"] = "1"
        env["NO_COLOR"] = "1"
        env["LANG"] = "en_US.UTF-8"
        return env
    }

    /// 在 searchPath 裡找可執行檔，找不到回傳 nil。
    static func which(_ name: String) -> String? {
        if name.hasPrefix("/") { return FileManager.default.isExecutableFile(atPath: name) ? name : nil }
        for dir in searchPath {
            let p = dir + "/" + name
            if FileManager.default.isExecutableFile(atPath: p) { return p }
        }
        return nil
    }

    #if DEBUG
    private static let testPath = ProcessInfo.processInfo.environment["STACKVANE_TEST_PATH"]
        .map { $0.split(separator: ":").map(String.init) } ?? []
    static let sudo = testPath.first.map { $0 + "/sudo" } ?? "/usr/bin/sudo"
    private static let testBare = ProcessInfo.processInfo.environment["STACKVANE_TEST_BARE"] != nil   // 假裝什麼工具都沒裝
    #else
    static let sudo = "/usr/bin/sudo"   // 固定用系統的 sudo，不找 PATH
    private static let testBare = false
    private static let testPath: [String] = []
    #endif

    /// 同時做好幾件「大多在等待」的工作（連網路、等指令）。
    /// 不用 concurrentPerform：巢狀使用時裡面那層常常變成一個一個做，等待的時間會加起來
    static func parallel(_ count: Int, max: Int = 8, _ work: @escaping (Int) -> Void) {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = max
        q.qualityOfService = .utility
        for i in 0..<count { q.addOperation { work(i) } }
        q.waitUntilAllOperationsAreFinished()
    }

    /// 網址只能是 http/https：curl 不接受 file://、ftp:// 等，跳轉也一樣；網址前加「--」，不會被當成選項
    static func isWebURL(_ s: String) -> Bool {
        let l = s.lowercased(); return l.hasPrefix("https://") || l.hasPrefix("http://")
    }
    private static func safeCurl(_ args: [String]) -> [String]? {
        guard let url = args.last, isWebURL(url) else { return nil }
        // 8 秒內連不上就放棄，不要讓一台壞掉的伺服器拖慢整輪檢查
        return ["--connect-timeout", "8", "--proto", "=http,https", "--proto-redir", "=http,https"] + Array(args.dropLast()) + ["--", url]
    }

    /// 逾時和強制結束的計時。不用系統共用的佇列：它被背景工作占滿時，時間到了也不會執行
    private static let clock = DispatchQueue(label: "stackvane.clock", qos: .userInitiated)

    /// 邊讀邊存一個管道的輸出。
    private final class Collector: @unchecked Sendable {
        private let lock = NSLock()
        private var data = Data()
        init(_ pipe: Pipe, _ group: DispatchGroup) {
            group.enter()
            pipe.fileHandleForReading.readabilityHandler = { h in
                let d = h.availableData
                if d.isEmpty { h.readabilityHandler = nil; group.leave(); return }
                self.lock.lock(); self.data.append(d); self.lock.unlock()
            }
        }
        var text: String { lock.lock(); defer { lock.unlock() }; return String(decoding: data, as: UTF8.self) }
    }

    /// 同步執行（請在背景執行緒呼叫）。
    static func run(_ program: String, _ args: [String], timeout: TimeInterval = 120,
                    cwd: String? = nil, extraEnv: [String: String] = [:]) -> Result {
        var args = args
        if program == "curl" {
            guard let a = safeCurl(args) else { return Result(out: "", err: "blocked URL", code: 3, timedOut: false) }
            args = a
        }
        guard let exe = which(program) else {
            return Result(out: "", err: L("%@ not found", program), code: 127, timedOut: false)
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        var env = environment
        for (k, v) in extraEnv { env[k] = v }
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: cwd ?? NSTemporaryDirectory())
        p.standardInput = FileHandle.nullDevice
        let outPipe = Pipe(), errPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = errPipe

        // 兩個管道同時讀，避免輸出太多時塞住
        let group = DispatchGroup()
        let out = Collector(outPipe, group), err = Collector(errPipe, group)

        do { try p.run() } catch {
            try? outPipe.fileHandleForWriting.close(); try? errPipe.fileHandleForWriting.close()
            group.wait()
            return Result(out: "", err: error.localizedDescription, code: 126, timedOut: false)
        }
        var timedOut = false
        let timer = DispatchWorkItem { timedOut = true; terminateThenKill(p) }
        clock.asyncAfter(deadline: .now() + timeout, execute: timer)
        p.waitUntilExit()
        timer.cancel()
        // 程式結束了，但它留下的背景程式可能還握著管道：最多再等 3 秒，不要永遠卡住
        if group.wait(timeout: .now() + 3) == .timedOut {
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
        } else {
            // 讀完就關：不關的話要等執行緒閒置才會釋放，連續執行很多指令時會越積越多
            try? outPipe.fileHandleForReading.close()
            try? errPipe.fileHandleForReading.close()
        }
        return Result(out: out.text, err: err.text,
                      code: p.terminationStatus, timedOut: timedOut)
    }

    /// 邊執行邊逐行回報輸出（stdout 和 stderr 都算），回傳結束代碼。
    /// onStart 會拿到 Process，可以用來取消。請在背景執行緒呼叫。
    /// input：要送進 stdin 的文字（例如給 sudo -S 的密碼），送完就關掉 stdin，不寫到任何檔案
    static func stream(_ program: String, _ args: [String], extraEnv: [String: String] = [:], input: String? = nil,
                       onStart: (Process) -> Void, onLine: @escaping (String) -> Void) -> Int32 {
        guard let exe = which(program) else { onLine(L("%@ not found", program)); return 127 }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        var env = environment
        for (k, v) in extraEnv { env[k] = v }
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
        let inPipe = input == nil ? nil : Pipe()
        p.standardInput = inPipe ?? FileHandle.nullDevice
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe

        let lock = NSLock()
        var buffer = Data()
        func flush(_ final: Bool) {
            lock.lock(); defer { lock.unlock() }
            // 進度列常用 \r 覆寫同一行，所以 \r 和 \n 都當成換行
            while let i = buffer.firstIndex(where: { $0 == 10 || $0 == 13 }) {
                let line = String(decoding: buffer[buffer.startIndex..<i], as: UTF8.self)
                buffer.removeSubrange(buffer.startIndex...i)
                if !line.trimmingCharacters(in: .whitespaces).isEmpty { onLine(line) }
            }
            if final, !buffer.isEmpty { onLine(String(decoding: buffer, as: UTF8.self)); buffer.removeAll() }
        }
        let done = DispatchSemaphore(value: 0)
        pipe.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            if d.isEmpty { h.readabilityHandler = nil; done.signal(); return }
            lock.lock(); buffer.append(d); lock.unlock()
            flush(false)
        }
        do { try p.run() } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            onLine(error.localizedDescription)
            return 126
        }
        if let inPipe, let input {
            // 對方可能已經結束了：不要因此讓整個 App 跟著結束
            _ = fcntl(inPipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            try? inPipe.fileHandleForWriting.write(contentsOf: Data((input + "\n").utf8))
            try? inPipe.fileHandleForWriting.close()
        }
        onStart(p)
        p.waitUntilExit()
        if done.wait(timeout: .now() + 2) == .success { try? pipe.fileHandleForReading.close() }   // 讀完就關，不要越積越多
        flush(true)
        return p.terminationStatus
    }

    /// 先請程式結束（SIGTERM），過一會兒（預設 1 秒）還在就強制結束（SIGKILL）。
    static func terminateThenKill(_ p: Process, grace: TimeInterval = 1) {
        guard p.isRunning else { return }
        p.terminate()
        let pid = p.processIdentifier
        clock.asyncAfter(deadline: .now() + grace) {
            if p.isRunning { kill(pid, SIGKILL) }
        }
    }

    /// 把字串包成 shell 安全的單引號字串（只用在產生給終端機執行的更新腳本）。
    static func quote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
