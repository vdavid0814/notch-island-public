import Darwin
import Foundation

/// An app as Usage by App lists it: its name and its bundle (for the icon); nil for macOS's own
/// processes taken together.
nonisolated struct AppEnergyApp: Sendable, Codable, Equatable {
    var name: String
    var path: String?
}

/// One row of Usage by App: the battery an app used over a day, in percentage points (the rows of
/// a day add up to what Daily Usage says the day used), and its share of the day's. Energy by App's
/// rows carry the joules instead.
nonisolated struct AppUsageRow: Sendable, Equatable, Identifiable {
    var key: String
    var name: String
    var path: String?
    /// Percentage points of the battery.
    var points: Double
    /// Of the day's use, 0…1.
    var share: Double
    /// The energy it used that day, on battery or not (Energy by App); nil in Usage by App.
    var joules: Double? = nil

    var id: String { key }
    var isSystem: Bool { key == AppAttribution.systemKey }
    var isUnmeasured: Bool { key == AppAttribution.unmeasuredKey }
}

/// The battery each app used, a day each, as the iPhone's Battery Usage by App counts it: every
/// percent the battery drops goes to the apps by the energy each used since the drop before.
/// Kept for the days Daily Usage shows, with the energy each app used, on battery or not (Energy
/// by App).
nonisolated struct AppEnergyLedger: Sendable, Codable, Equatable {
    /// Percentage points by app, by the day's local midnight.
    var days: [Date: [String: Double]] = [:]
    var apps: [String: AppEnergyApp] = [:]
    /// Joules by app, by the day's local midnight, whatever the Mac ran on. Since Nov 2 2026.
    var energy: [Date: [String: Double]] = [:]

    static let retention = BatteryHistory.retention

    /// Whether `key` begins the day `day` begins: the days are kept by the midnight where the Mac was
    /// then, and in another time zone every midnight is another moment (the days before a flight read
    /// as not measured). The same day is the one that began within half a day of it.
    private static func isSameDay(_ key: Date, _ day: Date) -> Bool {
        let apart = key.timeIntervalSince(day)
        return apart >= -43_200 && apart < 43_200
    }

    /// The day already kept that `day` is, or `day` itself.
    private static func key(of day: Date, in kept: [Date: [String: Double]]) -> Date {
        kept[day] != nil ? day : kept.keys.first { isSameDay($0, day) } ?? day
    }

    /// What is kept of `day`, whichever midnights it was written under.
    private static func values(on day: Date, in kept: [Date: [String: Double]]) -> [String: Double] {
        kept.reduce(into: [:]) { sum, entry in
            if isSameDay(entry.key, day) { sum.merge(entry.value, uniquingKeysWith: +) }
        }
    }

    init() {}

    private enum CodingKeys: String, CodingKey { case days, apps, energy }

    /// A file written before Energy by App has no `energy`.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        days = try c.decodeIfPresent([Date: [String: Double]].self, forKey: .days) ?? [:]
        apps = try c.decodeIfPresent([String: AppEnergyApp].self, forKey: .apps) ?? [:]
        energy = try c.decodeIfPresent([Date: [String: Double]].self, forKey: .energy) ?? [:]
    }

    mutating func add(_ points: [String: Double], apps found: [String: AppEnergyApp], on day: Date) {
        guard !points.isEmpty else { return }
        days[Self.key(of: day, in: days), default: [:]].merge(points, uniquingKeysWith: +)
        name(points.keys, from: found)
    }

    /// Joules used since the last sweep, by app.
    mutating func addEnergy(_ joules: [String: Double], apps found: [String: AppEnergyApp], on day: Date) {
        guard !joules.isEmpty else { return }
        energy[Self.key(of: day, in: energy), default: [:]].merge(joules, uniquingKeysWith: +)
        name(joules.keys, from: found)
    }

    private mutating func name(_ keys: some Sequence<String>, from found: [String: AppEnergyApp]) {
        for key in keys { if let app = found[key] { apps[key] = app } }
    }

    /// `drop` percentage points shared out by `energy` (joules by app); with no energy measured,
    /// all of it to macOS.
    static func share(_ drop: Double, by energy: [String: Double]) -> [String: Double] {
        let total = energy.values.reduce(0, +)
        guard drop > 0 else { return [:] }
        guard total > 0 else { return [AppAttribution.systemKey: drop] }
        return energy.compactMapValues { $0 > 0 ? drop * $0 / total : nil }
    }

    /// Forgets the days before `oldest`, and the apps only they had.
    mutating func prune(before oldest: Date) {
        days = days.filter { $0.key >= oldest }
        energy = energy.filter { $0.key >= oldest }
        let used = Set(days.values.flatMap(\.keys)).union(energy.values.flatMap(\.keys))
        apps = apps.filter { used.contains($0.key) }
    }

    /// The day's apps, the most first. With `used` (Daily Usage's figure for the day) the rows add
    /// up to it: what the apps were not measured for — the hours before recording began, the app
    /// not running — is a row of its own, and more than the day used (percents counted twice by
    /// another copy of the app, a test run) is scaled down to it, each app keeping its share.
    func rows(on day: Date, used: Double? = nil) -> [AppUsageRow] {
        var values = Self.values(on: day, in: days).filter { $0.value > 0 }
        let counted = values.values.reduce(0, +)
        if let used {
            if counted > used { values = values.mapValues { $0 * used / counted } }
            else if used - counted >= 0.5 { values[AppAttribution.unmeasuredKey] = used - counted }
        }
        let total = values.values.reduce(0, +)
        guard total > 0 else { return [] }
        return values.map { key, value in
            let app = key == AppAttribution.unmeasuredKey ? AppAttribution.unmeasured : apps[key] ?? AppEnergyApp(name: key, path: nil)
            return AppUsageRow(key: key, name: app.name, path: app.path, points: value, share: value / total)
        }
        .sorted { ($0.points, $1.name) > ($1.points, $0.name) }
    }

    /// Energy by App: the energy each app used on `day`, on battery or not, the most first.
    func energyRows(on day: Date) -> [AppUsageRow] {
        let values = Self.values(on: day, in: energy).filter { $0.value > 0 }
        let total = values.values.reduce(0, +)
        guard total > 0 else { return [] }
        return values.map { key, joules in
            let app = apps[key] ?? (key == AppAttribution.systemKey ? AppAttribution.system : AppEnergyApp(name: key, path: nil))
            return AppUsageRow(key: key, name: app.name, path: app.path, points: 0, share: joules / total, joules: joules)
        }
        .sorted { ($0.share, $1.name) > ($1.share, $0.name) }
    }
}

/// Which app a process works for: the app responsible for it (macOS's own record: a browser's
/// helpers, a command run in Terminal, an app's XPC services), as the outermost `.app` on its path.
/// Processes of no app, and macOS's own apps that are not opened by name (the Dock, the menu bar,
/// Control Center), count as macOS.
nonisolated enum AppAttribution {
    static let systemKey = "macOS"
    static var system: AppEnergyApp { AppEnergyApp(name: String(localized: "macOS"), path: nil) }
    /// What the day used that no app was measured for.
    static let unmeasuredKey = "unmeasured"
    static var unmeasured: AppEnergyApp { AppEnergyApp(name: String(localized: "Not measured"), path: nil) }

    /// The outermost app bundle on `path`.
    static func appBundle(in path: String) -> String? {
        if let range = path.range(of: ".app/") { return String(path[..<range.lowerBound]) + ".app" }
        return path.hasSuffix(".app") ? path : nil
    }

    /// One of macOS's own parts rather than an app someone opens.
    static func isSystem(bundle: String) -> Bool {
        guard bundle.hasPrefix("/System/Library/") else { return false }
        return !bundle.hasSuffix("/Finder.app") && !bundle.hasPrefix("/System/Library/CoreServices/Applications/")
    }

    /// The key and the app for a process run from `path`.
    static func app(forPath path: String?) -> (key: String, app: AppEnergyApp) {
        guard let path, let bundle = appBundle(in: path), !isSystem(bundle: bundle) else { return (systemKey, system) }
        let key = Bundle(path: bundle)?.bundleIdentifier ?? bundle
        var name = FileManager.default.displayName(atPath: bundle)
        if name.hasSuffix(".app") { name.removeLast(4) }
        return (key, AppEnergyApp(name: name, path: bundle))
    }

    /// The process that `pid` works for (itself where macOS keeps no other).
    static func responsible(for pid: pid_t) -> pid_t {
        guard let lookup = responsibleLookup else { return pid }
        let owner = lookup(pid)
        return owner > 0 ? owner : pid
    }

    private typealias Lookup = @convention(c) (pid_t) -> pid_t
    /// `responsibility_get_pid_responsible_for_pid`, libsystem's (no header): what Activity Monitor
    /// groups an app's processes by.
    private static let responsibleLookup: Lookup? = dlsym(UnsafeMutableRawPointer(bitPattern: -2),
                                                          "responsibility_get_pid_responsible_for_pid")
        .map { unsafeBitCast($0, to: Lookup.self) }

    static func path(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }
}

/// A process's energy counter as one sweep read it.
nonisolated struct ProcessEnergyReading: Sendable, Equatable {
    var pid: pid_t
    /// When it started (mach time): a pid used again is another process.
    var start: UInt64
    var energyNJ: UInt64
}

/// The arithmetic between two sweeps: each process's energy since the last one, by app. A process
/// started since the last sweep counts from its start; one already running at the first sweep
/// counts from that sweep (the baseline).
nonisolated enum AppEnergySweep {
    struct Seen: Sendable, Equatable {
        var start: UInt64
        var energyNJ: UInt64
        var key: String
    }

    static func step(seen: [pid_t: Seen], readings: [ProcessEnergyReading], lastSweep: UInt64?,
                     key: (pid_t) -> String) -> (seen: [pid_t: Seen], joules: [String: Double]) {
        var next: [pid_t: Seen] = [:]
        next.reserveCapacity(readings.count)
        var joules: [String: Double] = [:]
        for reading in readings {
            let used: UInt64
            let owner: String
            if let old = seen[reading.pid], old.start == reading.start {
                owner = old.key
                used = reading.energyNJ >= old.energyNJ ? reading.energyNJ - old.energyNJ : 0
            } else {
                owner = key(reading.pid)
                used = lastSweep.map { reading.start > $0 } == true ? reading.energyNJ : 0
            }
            next[reading.pid] = Seen(start: reading.start, energyNJ: reading.energyNJ, key: owner)
            if used > 0 { joules[owner, default: 0] += Double(used) / 1e9 }
        }
        return (next, joules)
    }

    /// Every process whose counter can be read: the user's own (the kernel measures root's too but
    /// keeps them from other users). About 12 ms of CPU for 500 processes.
    static func readAll() -> [ProcessEnergyReading] {
        var pids = [pid_t](repeating: 0, count: 4096)
        let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
        return pids.prefix(max(count, 0)).compactMap { pid in
            guard pid > 0 else { return nil }
            var info = rusage_info_v6()
            let result = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V6, $0) }
            }
            guard result == 0 else { return nil }
            return ProcessEnergyReading(pid: pid, start: info.ri_proc_start_abstime, energyNJ: info.ri_energy_nj)
        }
    }
}

/// Records which apps use the battery, and the energy each uses on battery or not: every process's
/// energy counter read every five minutes from the first power reading on, and at each percent the
/// battery drops. Each drop goes to the apps by the energy they used since the drop before, so a
/// day's apps add up to the percent it used (Usage by App); every sweep's joules go to the day
/// whatever the Mac runs on (Energy by App). A sweep is about 12 ms of CPU, so the charger's
/// sweeps cost nothing anyone could measure. All of it on a background queue of its own; the ledger
/// is handed to the main thread only while something shows it.
///
/// A process that ends between two sweeps loses its last few minutes, and one that starts and
/// ends between them is not seen; root's processes (WindowServer, the kernel) cannot be read.
nonisolated final class AppEnergyRecorder: @unchecked Sendable {
    static let interval: TimeInterval = 300
    /// Energy by App opened: a sweep first, if the last one is older than this.
    static let freshness: TimeInterval = 60

    /// Percentage points since Oct 13 2026 15:50; `app-energy.json` (joules, an afternoon's) before.
    /// Nil outside the app: a test's made-up readings must not reach the user's file (they did, Oct
    /// 31 – Nov 2 2026: the tests' "battery" drops went to Claude Code, which ran them).
    static var defaultURL: URL? {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return nil }
        return DiagnosticsCenter.supportFolder?.appendingPathComponent("app-battery.json")
    }

    private let queue = DispatchQueue(label: "com.davidvarga.notchisland.app-energy", qos: .background)
    private let url: URL?
    private let now: @Sendable () -> Date
    private let read: @Sendable () -> [ProcessEnergyReading]
    private let resolve: @Sendable (pid_t) -> (key: String, app: AppEnergyApp)

    // Everything below on `queue` only.
    private var ledger = AppEnergyLedger()
    private var isLoaded = false
    private var onBattery = false
    private var seen: [pid_t: AppEnergySweep.Seen] = [:]
    private var lastSweep: UInt64?
    private var sweptAt: Date?
    private var found: [String: AppEnergyApp] = [:]
    /// The battery's level at the last drop (or since unplugging), and each app's energy since.
    private var level: Int?
    private var pending: [String: Double] = [:]
    /// Something was counted since the last write.
    private var isDirty = false
    private var timer: (any DispatchSourceTimer)?
    private var watcher: (@MainActor @Sendable (AppEnergyLedger) -> Void)?

    init(url: URL? = AppEnergyRecorder.defaultURL, now: @escaping @Sendable () -> Date = Date.init,
         read: @escaping @Sendable () -> [ProcessEnergyReading] = AppEnergySweep.readAll,
         resolve: @escaping @Sendable (pid_t) -> (key: String, app: AppEnergyApp) = {
             AppAttribution.app(forPath: AppAttribution.path(of: AppAttribution.responsible(for: $0)) ?? AppAttribution.path(of: $0))
         }) {
        self.url = url
        self.now = now
        self.read = read
        self.resolve = resolve
    }

    /// Every real power reading (`PowerMonitor.onRealReading`): the first starts the sweeps from a
    /// baseline, unplugging starts counting percents, each percent lost on battery is shared out,
    /// plugging in stops counting them (the sweeps go on).
    func power(onBattery value: Bool, level newLevel: Int) {
        queue.async { [self] in
            loadIfNeeded()
            if timer == nil {
                sweep()
                startTimer()
            }
            if value != onBattery {
                // What was used until now, on the source it was used on. A part of a percent used
                // since the last drop is not one Daily Usage counts.
                sweep()
                onBattery = value
                level = value ? newLevel : nil
                pending.removeAll()
                save()
                return
            }
            guard onBattery, let last = level, newLevel != last else { return }
            if newLevel < last {
                sweep()
                let today = Calendar.autoupdatingCurrent.startOfDay(for: now())
                ledger.add(AppEnergyLedger.share(Double(last - newLevel), by: pending), apps: named, on: today)
                ledger.prune(before: today.addingTimeInterval(-AppEnergyLedger.retention))
                pending.removeAll()
                isDirty = true
                save()
                deliver()
            }
            level = newLevel
        }
    }

    /// Hands the ledger to `watcher` on the main thread now (after a sweep, if the last one is a
    /// minute old, so the day's energy is current) and after every sweep until `unwatch()`.
    func watch(_ watcher: @escaping @MainActor @Sendable (AppEnergyLedger) -> Void) {
        queue.async { [self] in
            loadIfNeeded()
            self.watcher = watcher
            if timer != nil, sweptAt.map({ now().timeIntervalSince($0) >= Self.freshness }) ?? true { sweep() }
            deliver()
        }
    }

    func unwatch() {
        queue.async { [self] in watcher = nil }
    }

    /// Writes what is counted, synchronously: the app is quitting.
    func stop() {
        queue.sync {
            stopTimer()
            save()
        }
    }

    /// Waits for what is queued (tests).
    func drain() { queue.sync {} }

    /// The apps found, macOS among them.
    private var named: [String: AppEnergyApp] {
        found.merging([AppAttribution.systemKey: AppAttribution.system]) { a, _ in a }
    }

    private func startTimer() {
        guard timer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + Self.interval, repeating: Self.interval, leeway: .seconds(30))
        // Between drops: so a process that ends before the next one is counted up to here.
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            sweep()
            ledger.prune(before: Calendar.autoupdatingCurrent.startOfDay(for: now()).addingTimeInterval(-AppEnergyLedger.retention))
            save()
            deliver()
        }
        timer.resume()
        self.timer = timer
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    /// Each process's energy since the last sweep: to the day's energy, and on battery to the
    /// percent being used.
    private func sweep() {
        let resolve = self.resolve
        var found = self.found
        let readings = read()
        let result = AppEnergySweep.step(seen: seen, readings: readings, lastSweep: lastSweep) { pid in
            let owner = resolve(pid)
            found[owner.key] = owner.app
            return owner.key
        }
        seen = result.seen
        lastSweep = mach_absolute_time()
        sweptAt = now()
        self.found = found
        if !result.joules.isEmpty {
            ledger.addEnergy(result.joules, apps: named, on: Calendar.autoupdatingCurrent.startOfDay(for: now()))
            isDirty = true
        }
        if onBattery { pending.merge(result.joules, uniquingKeysWith: +) }
        // The apps still running are remembered between sweeps, and those that used energy since
        // the last drop (named at the next one, ended or not).
        let running = Set(result.seen.values.map(\.key))
        self.found = found.filter { running.contains($0.key) || pending[$0.key] != nil }
    }

    private func deliver() {
        guard let watcher else { return }
        let ledger = ledger
        DispatchQueue.main.async { MainActor.assumeIsolated { watcher(ledger) } }
    }

    private func loadIfNeeded() {
        guard !isLoaded else { return }
        isLoaded = true
        guard let url, let data = try? Data(contentsOf: url),
              let saved = try? JSONDecoder().decode(AppEnergyLedger.self, from: data) else { return }
        ledger = saved
    }

    private func save() {
        guard isDirty, let url, let data = try? JSONEncoder().encode(ledger) else { return }
        isDirty = false
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
