import Foundation
import SystemConfiguration

/// Takes who the user is out of a report, in one place for all of it: its sections (the probes, the
/// app's state, the environment) and its files (the log, crash reports), before anything reads it on
/// — so for Sentry, Discord and the preview alike. Reports go under an anonymous ID.
///
/// The home folder becomes "~", another account's `/Users/<user>`; the user's name, the account's and
/// this Mac's are replaced by what they are.
nonisolated struct DiagnosticsPrivacy: Sendable {
    var home: String
    /// The account's short name ("anna") and the name of whose it is ("Anna Smith").
    var account = ""
    var fullName = ""
    /// This Mac's names ("Anna's MacBook Air", "Annas-MacBook-Air").
    var computers: [String] = []
    /// Names of Bluetooth, AirPlay and iPhone sound devices there now, usually the user's own too: the
    /// system's lines in the log may hold them.
    var devices: [String] = []

    static func current() -> DiagnosticsPrivacy {
        let computers = [SCDynamicStoreCopyComputerName(nil, nil), SCDynamicStoreCopyLocalHostName(nil)].compactMap { $0 as String? }
        let devices = DiagnosticsEnvironment.audioDevices()
            .filter { DiagnosticsEnvironment.isPersonal(DiagnosticsEnvironment.transport($0)) }
            .compactMap(DiagnosticsEnvironment.deviceName)
        return DiagnosticsPrivacy(home: NSHomeDirectory(), account: NSUserName(), fullName: NSFullUserName(),
                                  computers: computers, devices: devices)
    }

    /// Names nobody is known by: replaced, they would only take words out of a report.
    private static let generic: Set<String> = [
        "admin", "administrator", "user", "guest", "test", "root", "mac", "apple", "imac", "macbook", "macbook air", "macbook pro",
        "mac mini", "mac studio", "mac pro", "airpods", "airpods pro", "airpods max", "headphones",
    ]

    private static func isTelling(_ name: String) -> Bool {
        name.count >= 3 && !generic.contains(name.lowercased().replacingOccurrences(of: "-", with: " "))
    }

    func redacted(_ report: DiagnosticsReport) -> DiagnosticsReport {
        var report = report
        let words = names
        for section in report.sections.indices {
            for entry in report.sections[section].entries.indices {
                // Keys by their paths only: the report is read by them.
                report.sections[section].entries[entry].key = withoutPaths(report.sections[section].entries[entry].key)
                report.sections[section].entries[entry].value = Self.replacing(words, in: withoutPaths(report.sections[section].entries[entry].value))
            }
        }
        for index in report.attachments.indices {
            let text = withoutPaths(report.attachments[index].text)
            // macOS's own reports (JSON) name the user in paths only, and a name may be one of their keys.
            report.attachments[index].text = report.attachments[index].name == "log.txt" ? Self.replacing(words, in: text) : text
        }
        return report
    }

    func redacted(_ text: String) -> String { Self.replacing(names, in: withoutPaths(text)) }

    // MARK: Paths

    /// Also as JSON writes them ("\/Users\/anna").
    private func withoutPaths(_ text: String) -> String {
        var text = text
        if home.count > 1 {
            for home in [home, home.replacingOccurrences(of: "/", with: "\\/")] {
                text = text.replacingOccurrences(of: NSRegularExpression.escapedPattern(for: home) + #"(?![\p{L}\p{N}_-])"#, with: "~",
                                                 options: .regularExpression)
            }
        }
        // Other accounts' ("Shared" is nobody's; macOS writes "USER" itself).
        return text.replacingOccurrences(of: #"(\\?/)Users(\\?/)(?!Shared\b|USER\b|<)[^/\\\s"',;:()]+"#, with: "$1Users$2<user>",
                                         options: .regularExpression)
    }

    // MARK: Names

    private var names: [(pattern: NSRegularExpression, stand: String)] {
        let parts = fullName.split(whereSeparator: \.isWhitespace).map(String.init)
        return [(computers, "<this Mac>"), (devices, "<device>"), ([fullName], "<user>"), (parts + [account], "<user>")].compactMap { names, stand in
            let names = names.filter(Self.isTelling).sorted { $0.count > $1.count }.map(NSRegularExpression.escapedPattern)
            guard !names.isEmpty else { return nil }
            // Whole words, and none of a dotted name: "com.anna.app" is an app's identifier.
            let pattern = #"(?<![\p{L}\p{N}_]|[\p{L}\p{N}]\.)(?:"# + names.joined(separator: "|") + #")(?![\p{L}\p{N}_]|\.[\p{L}\p{N}])"#
            return (try? NSRegularExpression(pattern: pattern)).map { ($0, stand) }
        }
    }

    private static func replacing(_ names: [(pattern: NSRegularExpression, stand: String)], in text: String) -> String {
        names.reduce(text) { text, name in
            name.pattern.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: name.stand)
        }
    }
}
