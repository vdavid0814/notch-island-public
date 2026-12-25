import Foundation
import ServiceManagement

/// The fans for Fan Control: read every second while the widget shows them, held at a speed or
/// given back to macOS through the fan helper (`FanHelper`).
///
/// The helper needs the user's yes once: the first time a speed is set it is registered
/// (`SMAppService.daemon`) and macOS lists it under System Settings ▸ General ▸ Login Items, where
/// it is switched on; until then `access` says so and the widget points there. Where macOS will not
/// register it (a build that is not notarized, on a Mac it was downloaded to), it is installed with
/// an administrator's password instead (`FanInstaller`), asked for then and there.
@Observable final class FanCenter {
    /// Whether the helper may be used.
    nonisolated enum Access: Equatable, Sendable {
        /// Not asked yet (nothing has been set).
        case unknown
        /// Registered; waiting for the switch in Login Items.
        case needsApproval
        /// Being installed: macOS is asking for an administrator's password.
        case installing
        case ready
        /// It cannot be used: why.
        case failed(String)
    }

    /// How the helper stands, for About ▸ Permissions.
    nonisolated enum HelperState: Equatable, Sendable {
        /// Never set up: it is the first time a speed is set.
        case notSetUp
        /// Registered; its switch in Login Items is off.
        case needsApproval
        /// Switched on in Login Items, or installed with a password (`installed`).
        case ready(installed: Bool)
        case failed(String)
    }

    var helperState: HelperState {
        if case .failed(let reason) = access { return .failed(reason) }
        if FanInstaller.isInstalled { return .ready(installed: true) }
        switch daemon.status {
        case .enabled: return .ready(installed: false)
        case .requiresApproval: return .needsApproval
        default: return .notSetUp
        }
    }

    private(set) var fans: [FanReading] = []
    /// The speed the fans are held at by hand, 0…1 of what each can do: from the moment the dial is
    /// turned until the fan in it is clicked (Automatic). Nothing else gives it up but the helper
    /// failing, or the chip at its limit (`isTooHot`): fans macOS took back meanwhile are asked for
    /// again (`sample`), and the dial says Manual all along.
    private(set) var held: Double?
    private(set) var access: Access = .unknown
    /// The helper gave the fans back to macOS because the chip was at its limit: said on the dial
    /// for a few seconds (`heatNotice`).
    private(set) var isTooHot = false

    var hasFans: Bool { FanSensors.hasFans }
    var isManual: Bool { held != nil || fans.contains(where: \.isManual) }

    /// The speed held, 0…1 (the first fan's; they are set alike).
    var heldFraction: Double? {
        if let held { return held }
        guard let fan = fans.first(where: \.isManual) else { return nil }
        return fan.fraction(of: fan.target)
    }

    static let interval: TimeInterval = 1

    /// Each reading's average speed and the fans' fastest (for the graph's rhythm, `ThermalMonitor.record`).
    @ObservationIgnored var onRead: ((_ rpm: Double, _ maximum: Double) -> Void)?

    @ObservationIgnored private var observers = 0
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var isReading = false
    @ObservationIgnored private var connection: NSXPCConnection?
    /// The latest speed waiting to be sent (one request at a time while dragging).
    @ObservationIgnored private var pending: [Double]?
    @ObservationIgnored private var isSending = false
    @ObservationIgnored private var checkedBuild = false
    /// Requests waiting for the helper to say which build it runs.
    @ObservationIgnored private var waiting: [(any FanHelperProtocol) -> Void] = []
    /// When a speed was last sent: fans not held as asked are asked for again `askAgain` later.
    @ObservationIgnored private var askedAt = Date.distantPast
    @ObservationIgnored private var tooHotAt = Date.distantPast
    /// When the fans were given back: for `releaseTime` readings that still say held (the helper
    /// has not answered yet) are not shown as Manual.
    @ObservationIgnored private var releasedAt = Date.distantPast
    /// When the request on its way was sent: one never answered is given up (`answerTimeout`).
    @ObservationIgnored private var sentAt: Date?
    /// The helper was registered again after it could not be reached (once a run).
    @ObservationIgnored private var repaired = false
    /// The installed copy was replaced in this run (once: one that still answers another revision
    /// is used as it is).
    @ObservationIgnored private var reinstalled = false
    /// macOS is being asked whether the helper was switched on in Login Items.
    @ObservationIgnored private var isAskingStatus = false
    /// The connection given up once the helper has nothing to do (`hangUpWhenIdle`).
    @ObservationIgnored private let hangUp = DelayedAction()

    /// The helper answers within this (holding a fan the first time takes M1–M4 up to fifteen
    /// seconds); past it the connection is dropped and the next request starts over.
    static let answerTimeout: TimeInterval = 30
    /// Fans seen out of the speed they are held at are asked for again this long after the last
    /// request (the helper holds them again by itself within three seconds, when it can).
    static let askAgain: TimeInterval = 5
    /// How long the helper is given to hand the fans back before a reading that says held is believed.
    static let releaseTime: TimeInterval = 4
    /// The fans with macOS this long: the helper is hung up on, and quits a minute later.
    static let hangUpDelay: TimeInterval = 5
    /// How long the dial says the chip was too hot.
    static let heatNotice: TimeInterval = 8

    /// Whether `fan` is held at `held` of what it can do — or at its slowest, where that is more
    /// (a Mac that will not stop a fan holds it there).
    nonisolated static func holds(_ fan: FanReading, at held: Double) -> Bool {
        guard fan.isManual else { return false }
        let wanted = fan.rpm(at: held)
        return abs(fan.target - wanted) <= 60 || wanted < fan.minimum && abs(fan.target - fan.minimum) <= 60
    }

    private var daemon: SMAppService { .daemon(plistName: FanHelper.plistName) }

    // MARK: Reading

    func startObserving() {
        observers += 1
        guard timer == nil, hasFans else { return }
        sample()
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        timer.tolerance = Self.interval / 4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stopObserving() {
        observers = max(0, observers - 1)
        guard observers == 0 else { return }
        timer?.invalidate()
        timer = nil
    }

    private func sample() {
        askForApproval()
        if isSending, let sentAt, Date.now.timeIntervalSince(sentAt) > Self.answerTimeout {
            Log.fans.error("fan helper did not answer")
            unreachable(String(localized: "The fan helper did not answer."))
        }
        guard !isReading else { return }
        isReading = true
        Task {
            var read = await Task.detached(priority: .utility) { FanSensors.read() }.value
            isReading = false
            // Just given back: Automatic at once, not a second later.
            if held == nil, Date.now.timeIntervalSince(releasedAt) < Self.releaseTime {
                for index in read.indices { read[index].isManual = false }
            }
            // Steps of under 20 rpm are noise: left out, so the dial redraws only when it moves.
            let same = read.count == fans.count && zip(read, fans).allSatisfy {
                abs($0.rpm - $1.rpm) < 20 && $0.isManual == $1.isManual && abs($0.target - $1.target) < 20
                    && $0.minimum == $1.minimum && $0.maximum == $1.maximum
            }
            if !same { fans = read }
            if !read.isEmpty { onRead?(read.map(\.rpm).reduce(0, +) / Double(read.count), read.map(\.maximum).max() ?? 1) }
            if isTooHot, Date.now.timeIntervalSince(tooHotAt) > Self.heatNotice { isTooHot = false }
            // Held by hand, and the fans are not (macOS took them back and the helper has not held
            // them again, or gave them up): asked for again. The speed stays the user's until they
            // click Automatic.
            if let held, access == .ready, !isSending, pending == nil, read.contains(where: { !Self.holds($0, at: held) }),
               Date.now.timeIntervalSince(askedAt) > Self.askAgain {
                Log.fans.notice("fans not held as asked; asking again")
                askedAt = .now
                send(read.map { $0.rpm(at: held) })
            }
        }
    }

    /// Switched on in Login Items meanwhile: ready, and the speed asked for is sent now. Asked off the
    /// main thread (~15 ms each time, every second while it waits).
    private func askForApproval() {
        guard access == .needsApproval, !isAskingStatus else { return }
        isAskingStatus = true
        Task {
            let isEnabled = await Task.detached(priority: .utility) {
                SMAppService.daemon(plistName: FanHelper.plistName).status == .enabled
            }.value
            isAskingStatus = false
            guard isEnabled, access == .needsApproval else { return }
            access = .ready
            if let pending { send(pending) }
        }
    }

    // MARK: Setting

    /// Holds every fan at `fraction` of what it can do (0 standing still, 1 its fastest), until
    /// `setAutomatic`.
    func setSpeed(_ fraction: Double) {
        guard hasFans else { return }
        let fraction = min(max(fraction, 0), 1)
        hangUp.cancel()
        held = fraction
        isTooHot = false
        askedAt = .now
        let rpms = (fans.isEmpty ? FanSensors.read() : fans).map { $0.rpm(at: fraction) }
        guard !rpms.isEmpty else { return }
        send(rpms)
    }

    /// Gives the fans back to macOS: its own curve, as from the factory.
    func setAutomatic() {
        hangUp.cancel()
        held = nil
        isTooHot = false
        pending = nil
        releasedAt = .now
        if fans.contains(where: \.isManual) {
            for index in fans.indices { fans[index].isManual = false }
        }
        // A click on the fan after a failure: the next turn of the dial starts over.
        if case .failed = access { access = .unknown }
        if FanSensors.isSimulated {
            FanSimulator.shared.setAutomatic()
            return sample()
        }
        guard access == .ready || FanInstaller.isInstalled || daemon.status == .enabled else { return }
        withHelper { helper in
            helper.setAutomatic { error in
                Task { @MainActor in
                    if let error { Log.fans.error("fans to automatic: \(error, privacy: .public)") }
                    self.sample()
                    self.hangUpWhenIdle()
                }
            }
        }
    }

    private func send(_ rpms: [Double]) {
        if FanSensors.isSimulated {
            FanSimulator.shared.set(rpms)
            if access != .ready { access = .ready }
            return
        }
        pending = rpms
        guard prepare(), !isSending else { return }
        isSending = true
        sentAt = .now
        let sent = rpms
        pending = nil
        withHelper { helper in
            helper.setSpeeds(sent.map { NSNumber(value: $0) }) { error in
                Task { @MainActor in
                    self.isSending = false
                    self.sentAt = nil
                    if error == FanHelper.tooHot {
                        // The chip is at its limit: the helper keeps the fans with macOS until it
                        // has cooled. Not a failure; the dial says why it is Automatic again.
                        Log.fans.notice("fans left to macOS: the chip is too hot")
                        self.held = nil
                        self.pending = nil
                        self.isTooHot = true
                        self.tooHotAt = .now
                    } else if let error {
                        Log.fans.error("fan speed: \(error, privacy: .public)")
                        self.access = .failed(error)
                        self.held = nil
                        self.pending = nil
                    } else if let next = self.pending {
                        self.send(next)
                    }
                    if self.held == nil { self.hangUpWhenIdle() }
                }
            }
        }
    }

    /// Nothing held and nothing asked for a few seconds: the connection is given up. The helper quits
    /// by itself a minute after the last one ends, and with the app's open it stayed, root's, for as
    /// long as the app ran. The next request connects again (launchd starts the helper).
    private func hangUpWhenIdle() {
        hangUp.schedule(after: Self.hangUpDelay) { [weak self] in
            guard let self, held == nil, pending == nil, !isSending, waiting.isEmpty else { return }
            connection?.invalidate()
            connection = nil
            checkedBuild = false
        }
    }

    /// Whether the helper can be used now; registers it the first time, points at Login Items
    /// while it waits for the user's yes, and installs it with a password where macOS will not
    /// register it.
    private func prepare() -> Bool {
        if access == .installing { return false }
        // Known to be usable: not asked again for every step of a turn of the dial (asking macOS
        // how the daemon stands takes ~15 ms each time, on the main thread — a turn stuttered).
        // What fails afterwards says so itself (`unreachable`).
        if access == .ready { return true }
        // Installed with a password before: used as it is.
        if FanInstaller.isInstalled {
            access = .ready
            return true
        }
        switch daemon.status {
        case .enabled:
            access = .ready
            return true
        case .requiresApproval:
            if access != .needsApproval { SMAppService.openSystemSettingsLoginItems() }
            access = .needsApproval
            return false
        default:
            // Not registered yet. macOS reports a daemon it has never seen as `.notFound`, not
            // `.notRegistered` (0.8.4 took that for a build without the helper and gave up: Fan
            // Control said Unavailable on every MacBook Pro), so both are registered here.
            var failure: NSError?
            do {
                try daemon.register()
                Log.fans.notice("fan helper registered")
            } catch {
                // Registering asks for the user's yes and throws meanwhile ("Operation not
                // permitted"): the status says whether it went through.
                failure = error as NSError
            }
            switch daemon.status {
            case .enabled:
                access = .ready
            case .requiresApproval:
                Log.fans.notice("fan helper registered; waiting for Login Items")
                access = .needsApproval
                SMAppService.openSystemSettingsLoginItems()
            default:
                // macOS will not register it (not notarized, it says no more than "not found"):
                // installed with a password instead.
                let reason = failure.map { "\($0.domain) \($0.code): \($0.localizedDescription)" } ?? "status \(daemon.status.rawValue)"
                Log.fans.notice("fan helper not registered (\(reason, privacy: .public)); installing it with a password")
                install()
            }
            return access == .ready
        }
    }

    /// Installs the helper with an administrator's password (macOS asks), then sends the speed asked
    /// for. Cancelled: nothing is held, and the next turn of the dial asks again.
    private func install() {
        guard access != .installing else { return }
        access = .installing
        connection?.invalidate()
        connection = nil
        checkedBuild = false
        let daemon = daemon
        Task {
            // Never both: the registered one and the installed one share a Mach service.
            if daemon.status != .notFound && daemon.status != .notRegistered { try? await daemon.unregister() }
            let outcome = await FanInstaller.install()
            switch outcome {
            case .done:
                Log.fans.notice("fan helper installed")
                access = .ready
                if let pending { send(pending) }
            case .cancelled:
                Log.fans.notice("fan helper: the password was not given")
                access = .unknown
                held = nil
                pending = nil
            case .failed(let reason):
                Log.fans.error("fan helper install failed: \(reason, privacy: .public)")
                access = .failed(reason)
                held = nil
                pending = nil
            }
        }
    }

    /// Removes the helper, however it was put there (the fans back to macOS first): the registered
    /// one unregistered, the installed one removed with an administrator's password. The next speed
    /// set, or `setUpHelper`, puts it back.
    func removeHelper() async {
        setAutomatic()
        connection?.invalidate()
        connection = nil
        checkedBuild = false
        repaired = false
        let daemon = daemon
        if daemon.status != .notFound && daemon.status != .notRegistered {
            do { try await daemon.unregister() } catch {
                Log.fans.error("fan helper unregister: \(error.localizedDescription, privacy: .public)")
            }
        }
        if FanInstaller.isInstalled {
            let outcome = await FanInstaller.remove()
            Log.fans.notice("fan helper removed: \(String(describing: outcome), privacy: .public)")
        }
        Log.fans.notice("fan helper reset")
        access = .unknown
    }

    /// Sets the helper up without setting a speed (About's button): registered, and Login Items
    /// opened for its switch — or installed with a password where macOS will not register it.
    func setUpHelper() {
        guard hasFans, !FanSensors.isSimulated else { return }
        if case .failed = access { access = .unknown }
        _ = prepare()
    }

    /// Whether the helper answers now: asked over a connection of its own (launchd starts it for
    /// the question; idle, it quits a minute later), given four seconds.
    func helperAnswers() async -> Bool {
        guard case .ready = helperState else { return false }
        let connection = NSXPCConnection(machServiceName: FanHelper.label, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.resume()
        defer { connection.invalidate() }
        return await withCheckedContinuation { continuation in
            let answer = OneAnswer(continuation)
            // Called on the connection's queue (`proxy()`).
            let helper = connection.remoteObjectProxyWithErrorHandler { @Sendable error in
                Log.fans.error("fan helper does not answer: \(error.localizedDescription, privacy: .public)")
                answer.give(false)
            } as? any FanHelperProtocol
            guard let helper else { return answer.give(false) }
            helper.build { _ in answer.give(true) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 4) { answer.give(false) }
        }
    }

    /// The helper's proxy, connected on first use; a helper of another build (the app updated since
    /// it started) is asked to quit first, so launchd starts the current one.
    private func withHelper(_ body: @escaping (any FanHelperProtocol) -> Void) {
        guard let helper = proxy() else { return }
        if checkedBuild { return body(helper) }
        waiting.append(body)
        guard waiting.count == 1 else { return }
        helper.build { build in
            Task { @MainActor in self.helperRuns(build) }
        }
    }

    /// The helper said which build it runs: the requests waiting go to it, or — another build —
    /// it is asked to quit first and they go to the one launchd starts next.
    private func helperRuns(_ build: String) {
        guard let helper = proxy() else { return waiting.removeAll() }
        let installed = FanInstaller.isInstalled
        // An installed copy of another revision: replaced (the password again), once a run; the
        // speed asked for is sent when it is in.
        if installed, build != FanHelper.installedBuild, !reinstalled {
            reinstalled = true
            Log.fans.notice("fan helper \(build, privacy: .public) is not revision \(FanHelper.revision); installing this one")
            waiting.removeAll()
            isSending = false
            sentAt = nil
            if pending == nil, let held {
                pending = (fans.isEmpty ? FanSensors.read() : fans).map { $0.rpm(at: held) }
            }
            return install()
        }
        if installed || build == FanHelper.build {
            checkedBuild = true
            let bodies = waiting
            waiting.removeAll()
            return bodies.forEach { $0(helper) }
        }
        Log.fans.notice("fan helper \(build, privacy: .public) is not this build; restarting it")
        helper.quit {
            Task { @MainActor in
                self.connection?.invalidate()
                self.connection = nil
                try? await Task.sleep(for: .milliseconds(400))
                let bodies = self.waiting
                self.waiting.removeAll()
                self.checkedBuild = true
                bodies.forEach { self.withHelper($0) }
            }
        }
    }

    private func proxy() -> (any FanHelperProtocol)? {
        let connection = connection ?? connect()
        // Called on the connection's queue: without `@Sendable` Swift takes the closure for the main
        // actor's and ends the app when the helper cannot be reached.
        return connection.remoteObjectProxyWithErrorHandler { @Sendable error in
            Task { @MainActor in
                Log.fans.error("fan helper connection: \(error.localizedDescription, privacy: .public)")
                self.unreachable(error.localizedDescription)
            }
        } as? any FanHelperProtocol
    }

    /// The helper could not be reached, or never answered: the connection is dropped. The first
    /// time in a run it is registered again and the speed asked for sent once more — a registration
    /// left by another copy of the app (moved, or replaced by hand) points at an executable that is
    /// gone; after that the widget says why.
    private func unreachable(_ reason: String) {
        let wasSending = isSending
        connection?.invalidate()
        connection = nil
        checkedBuild = false
        isSending = false
        sentAt = nil
        waiting.removeAll()
        guard wasSending else { return }
        guard !repaired, let last = held, !FanInstaller.isInstalled, daemon.status == .enabled else {
            access = .failed(reason)
            held = nil
            pending = nil
            return
        }
        repaired = true
        Log.fans.notice("fan helper unreachable; registering it again")
        // Not known to be usable any more: `prepare` asks macOS again.
        access = .unknown
        let daemon = daemon
        Task {
            try? await daemon.unregister()
            try? await Task.sleep(for: .milliseconds(500))
            guard held == last else { return }
            setSpeed(last)
        }
    }

    private func connect() -> NSXPCConnection {
        let connection = NSXPCConnection(machServiceName: FanHelper.label, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.invalidationHandler = { [weak self, weak connection] in
            Task { @MainActor in
                // One given up may end after the next was made: that one stays.
                guard let self, let connection, self.connection === connection else { return }
                self.connection = nil
                self.checkedBuild = false
            }
        }
        // The helper ended while it was idle or holding (a crash): the one launchd starts next gives
        // the fans back, so the speed held is asked for again. A request on its way has its own
        // error (`unreachable`).
        connection.interruptionHandler = { [weak self, weak connection] in
            Task { @MainActor in
                guard let self, let connection, self.connection === connection else { return }
                self.checkedBuild = false
                guard let held = self.held, !self.isSending else { return }
                Log.fans.notice("fan helper ended; asking for the speed again")
                self.setSpeed(held)
            }
        }
        connection.resume()
        self.connection = connection
        return connection
    }
}

/// One answer to a question asked of the helper: the first given counts (its reply, the
/// connection's error or the time running out).
nonisolated private final class OneAnswer: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Bool, Never>?

    init(_ continuation: CheckedContinuation<Bool, Never>) { self.continuation = continuation }

    func give(_ answer: Bool) {
        lock.lock()
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume(returning: answer)
    }
}
