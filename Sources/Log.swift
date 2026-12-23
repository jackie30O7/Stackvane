import os

/// 寫到系統紀錄：/usr/bin/log show --predicate 'subsystem == "local.stackvane"' --last 1d
/// info 用 notice 等級寫：macOS 不會把 info 等級存下來，過一陣子就查不到了
enum Log {
    private static let logger = Logger(subsystem: "local.stackvane", category: "app")
    static func info(_ s: String) { logger.notice("\(s, privacy: .public)") }
    static func debug(_ s: String) { logger.debug("\(s, privacy: .public)") }
    static func error(_ s: String) { logger.error("\(s, privacy: .public)") }
}
