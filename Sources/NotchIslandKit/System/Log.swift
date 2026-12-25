import Foundation
import os

/// Unified-logging categories under one subsystem, so `Scripts/logs.sh` can stream the whole app
/// and filter by category.
///
/// `nonisolated` because C callbacks, CoreAudio queues and child-process pipes log from their own
/// threads; `Logger` is `Sendable`, so no hop to the main actor is needed just to log.
///
/// The log goes with a diagnostics report: no line holds what the user typed, a file's name or
/// path, a contact or a device's name.
nonisolated enum Log {
    static let subsystem = "com.davidvarga.notchisland"

    static let app = Logger(subsystem: subsystem, category: "app")
    static let island = Logger(subsystem: subsystem, category: "island")
    static let window = Logger(subsystem: subsystem, category: "window")
    static let media = Logger(subsystem: subsystem, category: "media")
    static let power = Logger(subsystem: subsystem, category: "power")
    static let levels = Logger(subsystem: subsystem, category: "levels")
    static let shelf = Logger(subsystem: subsystem, category: "shelf")
    static let timers = Logger(subsystem: subsystem, category: "timers")
    static let recording = Logger(subsystem: subsystem, category: "recording")
    /// Fan Control: the fan helper, its install, and what it set.
    static let fans = Logger(subsystem: subsystem, category: "fans")
    /// Window Anchor: what was held, put back and let go.
    static let anchor = Logger(subsystem: subsystem, category: "anchor")
    /// Coding agents at the notch: that something came and was answered, never what it said.
    static let agents = Logger(subsystem: subsystem, category: "agents")
    /// Permissions, sleep/wake, power and thermal state, launch at login.
    static let system = Logger(subsystem: subsystem, category: "system")

    /// An error by its domain and number, and the one under it: an error's own words name the
    /// user's file ("“Taxes.pdf” couldn't be moved…"), its description the path or the address too.
    static func code(_ error: any Error) -> String {
        let error = error as NSError
        let under = (error.userInfo[NSUnderlyingErrorKey] as? NSError).map { " (\($0.domain) \($0.code))" } ?? ""
        return "\(error.domain) \(error.code)\(under)"
    }
}
