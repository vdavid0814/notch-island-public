import Foundation
import MetricKit

/// What macOS itself caught about the app (MetricKit): main-thread hangs, CPU and disk-write
/// exceptions, crashes and slow launches, each with the call stacks the system sampled. The system
/// collects them at no cost to the app and hands them over as they come (up to a day late); each
/// is kept on disk until a report has carried it, and a new one sends a report of its own.
nonisolated enum DiagnosticsSystemReports {
    /// Attachments with this prefix are the system's reports, not crash reports (`.ips`).
    static let prefix = "system-"
    /// Reports kept for a report, how many go with one, and the largest that is attached.
    static let keptLimit = 20
    static let attachedLimit = 4
    static let perFile = 500_000

    static var folder: URL? {
        DiagnosticsCenter.supportFolder?.appendingPathComponent("SystemDiagnostics", isDirectory: true)
    }

    /// Waits for the system's reports for as long as the app runs (nothing runs until one comes):
    /// each is saved, then `arrived` gets its one-line summary on the main actor.
    static func watch(arrived: @escaping @MainActor @Sendable (String) -> Void) -> Task<Void, Never> {
        Task.detached(priority: .background) {
            let manager = MetricManager()
            for await report in manager.diagnosticReports {
                guard let folder else { continue }
                guard save(report, in: folder) != nil else { continue }
                let line = headline(report)
                await arrived(line)
            }
            withExtendedLifetime(manager) {}
        }
    }

    // MARK: Storing

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        // Compact: laid out, the call stacks' indentation is most of the file.
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    @discardableResult
    static func save(_ report: DiagnosticReport, in folder: URL) -> URL? {
        guard let data = try? encoder.encode(report) else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = report.timeRange.end.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)
            .dateSeparator(.omitted).timeSeparator(.omitted).dateTimeSeparator(.standard))
        let url = folder.appendingPathComponent("\(prefix)\(stamp)-\(kind(report.result))-\(UUID().uuidString.prefix(4)).json")
        guard (try? data.write(to: url, options: .atomic)) != nil else { return nil }
        prune(folder)
        return url
    }

    /// The reports not yet carried by a report, oldest first.
    static func pending(in folder: URL? = folder) -> [URL] {
        guard let folder else { return [] }
        return ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" && $0.lastPathComponent.hasPrefix(prefix) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// A report carried these: they go.
    static func markSent(_ names: [String], in folder: URL? = folder) {
        guard let folder else { return }
        for name in names where name.hasPrefix(prefix) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    /// Only the newest `keptLimit` stay (a report that never goes out must not fill the disk).
    private static func prune(_ folder: URL) {
        let files = pending(in: folder)
        for file in files.dropLast(keptLimit) { try? FileManager.default.removeItem(at: file) }
    }

    // MARK: Reading

    static func kind(_ result: DiagnosticResult) -> String {
        switch result {
        case .crash: "crash"
        case .hang: "hang"
        case .cpuException: "cpu"
        case .diskWriteException: "diskwrite"
        case .appLaunch: "launch"
        @unknown default: "other"
        }
    }

    static func headline(_ report: DiagnosticReport) -> String {
        let when = DiagnosticsFormat.date(report.timeRange.end)
        let version = "v\(report.environment.applicationVersion) (\(report.environment.applicationBuildVersion))"
        return switch report.result {
        case .hang(let hang):
            String(format: "Main thread hung %.2f s, %@, %@", hang.hangDuration.converted(to: .seconds).value, version, when)
        case .crash(let crash):
            "Crash: signal \(crash.signal.map(String.init) ?? "?"), exception \(crash.exceptionType.map(String.init) ?? "?")"
                + (crash.terminationReason.map { ", \($0.rawValue)" } ?? "")
                + (crash.exceptionReason.map { ", \($0.className): \($0.composedMessage)" } ?? "") + ", \(version), \(when)"
        case .cpuException(let cpu):
            String(format: "CPU exception: %.1f s of CPU in %.1f s, %@, %@", cpu.totalCPUTime.converted(to: .seconds).value,
                   cpu.totalSampledTime.converted(to: .seconds).value, version, when)
        case .diskWriteException(let disk):
            "Disk writes exception: \(disk.totalBytesWritten.converted(to: .megabytes).value.formatted(.number.precision(.fractionLength(1)))) MB, \(version), \(when)"
        case .appLaunch(let launch):
            String(format: "Slow launch: %.2f s, %@, %@", launch.launchDuration.converted(to: .seconds).value, version, when)
        @unknown default:
            "A system report, \(version), \(when)"
        }
    }

    static func tree(_ result: DiagnosticResult) -> CallStackTree? {
        switch result {
        case .crash(let crash): crash.callStackTree
        case .hang(let hang): hang.callStackTree
        case .cpuException(let cpu): cpu.callStackTree
        case .diskWriteException(let disk): disk.callStackTree
        case .appLaunch(let launch): launch.callStackTree
        @unknown default: nil
        }
    }

    /// The heaviest path through the attributed thread's stacks (the most samples at each step),
    /// as binary + offset: NotchIsland's own offsets symbolicate against the build (`atos`).
    static func heaviestPath(_ tree: CallStackTree, limit: Int = 16) -> [String] {
        let thread = tree.callStackThreads.first { $0.threadAttributed == true } ?? tree.callStackThreads.first
        var frames = thread?.rootFrames ?? []
        var lines: [String] = []
        while let frame = frames.max(by: { ($0.sampleCount ?? 0) < ($1.sampleCount ?? 0) }), lines.count < limit {
            let binary = frame.binaryName(from: tree) ?? "?"
            let offset = frame.offsetIntoBinaryTextSegment.map { "+0x" + String($0, radix: 16) } ?? ""
            lines.append("\(binary) \(offset)\(frame.sampleCount.map { " (\($0) samples)" } ?? "")")
            frames = frame.subFrames
        }
        return lines
    }

    /// The report's section and attachments: the newest waiting reports, summed up and attached.
    /// More than one report carries (`attachedLimit`) go with the next ones.
    static func collect(in folder: URL? = folder) -> (section: DiagnosticsReport.Section, attachments: [DiagnosticsReport.Attachment], count: [String: Int]) {
        var section = DiagnosticsReport.Section(title)
        let waiting = pending(in: folder)
        let files = waiting.suffix(attachedLimit)
        var counts: [String: Int] = [:]
        var attachments: [DiagnosticsReport.Attachment] = []
        section.add("Waiting", waiting.isEmpty ? "none (macOS reported no hang, crash or CPU/disk exception)"
            : waiting.count > files.count ? "\(waiting.count) (the newest \(files.count) here, the others with the next reports)" : "\(waiting.count)")
        for file in files {
            guard let data = try? Data(contentsOf: file) else { continue }
            guard let report = try? decoder.decode(DiagnosticReport.self, from: data) else {
                section.add(file.lastPathComponent, unreadable)
                continue
            }
            counts[kind(report.result), default: 0] += 1
            var lines = [headline(report)]
            if let tree = tree(report.result) { lines += heaviestPath(tree).map { "  " + $0 } }
            // Written again: the ones kept by an earlier version are laid out, and so four times the size.
            if let attachment = attachment(file.lastPathComponent, (try? encoder.encode(report)) ?? data) {
                attachments.append(attachment)
            } else {
                lines.append("  " + tooLarge)
            }
            section.add(file.lastPathComponent, lines.joined(separator: "\n"))
        }
        if !counts.isEmpty {
            section.entries.insert(.init(key: kindsKey, value: counts.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }
                .joined(separator: ", ")), at: 1)
        }
        return (section, attachments, counts)
    }

    /// The whole of a report, or nothing when it is too large: cut, it is no JSON any more, and
    /// neither Sentry's event (`NativeCrash`) nor anyone else can read it.
    static func attachment(_ name: String, _ data: Data) -> DiagnosticsReport.Attachment? {
        data.count > perFile ? nil : .init(name: name, text: String(decoding: data, as: UTF8.self))
    }

    /// What a delivered report is done with: the reports attached to it, and the ones no report can
    /// attach (what its section says is all there is to send of them). The others wait.
    static func carried(by report: DiagnosticsReport) -> [String] {
        let listed = report.sections.first { $0.title == title }?.entries ?? []
        return report.attachments.map(\.name).filter { $0.hasPrefix(prefix) }
            + listed.filter { $0.key.hasPrefix(prefix) && ($0.value == unreadable || $0.value.hasSuffix(tooLarge)) }.map(\.key)
    }

    private static let unreadable = "unreadable"
    private static let tooLarge = "(too large to attach)"
    static let title = "System diagnostics (MetricKit)"
    static let kindsKey = "Kinds"
}

extension DiagnosticsReport.Attachment {
    /// A crash, hang or resource report from the crash reporter (not the log, not MetricKit's).
    nonisolated var isCrashReport: Bool { name != "log.txt" && !name.hasPrefix(DiagnosticsSystemReports.prefix) }
}
