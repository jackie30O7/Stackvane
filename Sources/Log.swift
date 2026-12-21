import os

/// 寫到系統紀錄：/usr/bin/log show --predicate 'subsystem == "local.stackvane"' --last 1h
enum Log {
    private static let logger = Logger(subsystem: "local.stackvane", category: "app")
    static func info(_ s: String) { logger.info("\(s, privacy: .public)") }
    static func error(_ s: String) { logger.error("\(s, privacy: .public)") }
}
