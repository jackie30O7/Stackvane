import Foundation
import Darwin

/// 讓一輪更新只問一次密碼。
///
/// Homebrew 安裝某些 App（例如用 pkg 安裝程式的）時，會自己叫 sudo，sudo 再透過 SUDO_ASKPASS 執行
/// 「Stackvane --askpass」。那個小程式不是 Stackvane 本體，看不到本體記住的密碼，所以原本每次都要再問。
/// 現在它會先透過只有你自己能用的本機 socket（權限 0600、檢查對方的使用者 ID、每一輪換一個隨機代碼）
/// 問 Stackvane 本體：本體已經有這一輪的密碼就直接給；還沒有就由本體跳出唯一的一個密碼視窗。
/// 密碼只在記憶體裡傳遞，不寫進任何檔案；這一輪結束 socket 就關掉。
final class AskpassServer: @unchecked Sendable {
    static let shared = AskpassServer()
    /// 一輪的開關。監聽的 socket 只由那一輪自己的執行緒關掉：從外面關的話，
    /// 編號可能馬上被下一輪拿去用，舊的執行緒就會搶走新一輪的連線
    private final class Round: @unchecked Sendable {
        private let lock = NSLock()
        private var over = false
        var isOver: Bool { lock.lock(); defer { lock.unlock() }; return over }
        func end() { lock.lock(); over = true; lock.unlock() }
    }
    private var round: Round?
    private(set) var token = ""
    static var path: String { Updater.folder.appendingPathComponent("askpass.sock").path }

    /// answer(sudo 的 pid) 在背景執行緒呼叫，回傳密碼；nil = 使用者取消
    func start(answer: @escaping @Sendable (Int32) -> String?) {
        stop()
        let path = Self.path
        unlink(path)
        let s = socket(AF_UNIX, SOCK_STREAM, 0)
        guard s >= 0, var addr = Self.address(path) else { if s >= 0 { close(s) }; return }
        let bound = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0 else { close(s); return }
        chmod(path, 0o600)
        // 等你輸入密碼時，要密碼的安裝程式可能已經結束：寫到關掉的連線不能讓整個 App 跟著結束。
        // 設在監聽端，每條連線都會繼承（對方先關掉之後才設，macOS 會拒絕）
        var on: Int32 = 1
        setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        guard listen(s, 4) == 0 else { close(s); unlink(path); return }
        let me = Round()
        round = me
        let tok = UUID().uuidString
        token = tok
        Thread.detachNewThread {
            defer { close(s) }
            while !me.isOver {
                var p = pollfd(fd: s, events: Int16(POLLIN), revents: 0)
                let ready = poll(&p, 1, 250)      // 定時醒來看這一輪是不是結束了
                if ready == 0 || (ready < 0 && errno == EINTR) { continue }
                if ready < 0 || me.isOver { break }
                let c = accept(s, nil, nil)
                if c < 0 { if errno == EINTR || errno == ECONNABORTED { continue }; break }
                var limit = timeval(tv_sec: 5, tv_usec: 0)   // 連上來卻不說話的，不要一直等
                setsockopt(c, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout<timeval>.size))
                var uid: uid_t = 0, gid: gid_t = 0
                guard getpeereid(c, &uid, &gid) == 0, uid == getuid(), Self.isOurs(c) else { close(c); continue }
                let line = Self.readLine(c)
                let parts = line.split(separator: " ")
                var reply = ""
                if parts.count == 2, String(parts[0]) == tok, let ppid = Int32(parts[1]) { reply = answer(ppid) ?? "" }
                if !reply.isEmpty, !me.isOver { Self.writeAll(c, reply + "\n") }
                close(c)
            }
        }
    }

    func stop() {
        round?.end()
        round = nil
        unlink(Self.path)
        token = ""
    }

    /// --askpass 那一邊：向本體要密碼。回傳 nil = 連不到本體（改用自己的視窗）；"" = 使用者取消
    static func request(token: String) -> String? {
        let s = socket(AF_UNIX, SOCK_STREAM, 0)
        guard s >= 0, var addr = address(path) else { return nil }
        defer { close(s) }
        let ok = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard ok == 0 else { return nil }
        writeAll(s, "\(token) \(getppid())\n")
        var data = Data()
        var buf = [UInt8](repeating: 0, count: 512)
        while true {
            let n = read(s, &buf, buf.count)
            if n <= 0 { break }
            data.append(contentsOf: buf[0..<n])
        }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
    }

    private static func address(_ path: String) -> sockaddr_un? {
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { return nil }
        withUnsafeMutableBytes(of: &addr.sun_path) { b in
            for (i, x) in bytes.enumerated() { b[i] = x }
            b[bytes.count] = 0
        }
        return addr
    }

    /// 對方是不是 Stackvane 自己叫出來的（Stackvane → brew → sudo → 小程式）。
    /// 代碼寫在 askpass.sh 裡，同一個使用者的其他程式也讀得到，不能只靠代碼，不然它們可以來拿密碼
    private static func isOurs(_ c: Int32) -> Bool {
        var pid: pid_t = 0, size = socklen_t(MemoryLayout<pid_t>.size)
        guard getsockopt(c, SOL_LOCAL, LOCAL_PEERPID, &pid, &size) == 0 else { return false }
        return descends(pid, from: getpid())
    }

    static func descends(_ pid: pid_t, from root: pid_t) -> Bool {
        var p = pid
        for _ in 0..<32 {
            if p == root { return true }
            guard p > 1, let up = parent(p) else { return false }
            p = up
        }
        return false
    }

    private static func parent(_ pid: pid_t) -> pid_t? {
        var k = kinfo_proc(), n = MemoryLayout<kinfo_proc>.stride
        var mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        return sysctl(&mib, 4, &k, &n, nil, 0) == 0 && n > 0 ? k.kp_eproc.e_ppid : nil
    }

    private static func readLine(_ c: Int32) -> String {
        var buf = [UInt8](repeating: 0, count: 256)
        let n = read(c, &buf, 255)
        return n > 0 ? String(decoding: buf[0..<n], as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    private static func writeAll(_ c: Int32, _ s: String) {
        let b = Array(s.utf8)
        var off = 0
        while off < b.count {
            let n = b[off...].withUnsafeBufferPointer { write(c, $0.baseAddress, $0.count) }
            if n <= 0 { break }
            off += n
        }
    }
}
