import AppKit
import CoreAudio
import CoreWLAN
import IOKit.pwr_mgt
import Synchronization

/// A Control Center switch; each is its own widget (`IslandWidgetKind.systemControl`).
nonisolated enum SystemControl: String, Sendable, Codable, CaseIterable, Identifiable {
    case wifi, bluetooth, airDrop, darkMode, nightShift, keepAwake, microphone
    // Actions, like Control Center's app and utility controls: they open or do one thing.
    case calculator, voiceMemos, screenshot, notes, lockScreen, focus, clock, home
    // Added in 0.6; what they read and do is `ExtendedControls`.
    case soundOutput, outputMute, trueTone, stageManager, lowPowerMode, screenMirroring, missionControl
    case showDesktop, appsLauncher, characterViewer, displaySleep

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wifi: "Wi-Fi"
        case .bluetooth: "Bluetooth"
        case .airDrop: "AirDrop"
        case .darkMode: "Dark Mode"
        case .nightShift: "Night Shift"
        case .keepAwake: "Keep Awake"
        case .microphone: "Microphone"
        case .calculator: "Calculator"
        case .voiceMemos: "Voice Memos"
        case .screenshot: "Screenshot"
        case .notes: "Notes"
        case .lockScreen: "Lock Screen"
        case .focus: "Focus"
        case .clock: "Clock"
        case .home: "Home"
        case .soundOutput, .outputMute, .trueTone, .stageManager, .lowPowerMode, .screenMirroring, .missionControl,
             .showDesktop, .appsLauncher, .characterViewer, .displaySleep:
            ExtendedControls.title(of: self)
        }
    }

    /// The SF Symbol, as Control Center shows it. Bluetooth has none (its logo is drawn:
    /// `BluetoothLogo`), so it has the nearest one only for places that need a symbol name.
    func symbol(on: Bool) -> String {
        switch self {
        case .wifi: on ? "wifi" : "wifi.slash"
        case .bluetooth: "antenna.radiowaves.left.and.right"
        case .airDrop: "dot.radiowaves.up.forward"
        case .darkMode: "circle.lefthalf.filled"
        case .nightShift: on ? "sun.horizon.fill" : "sun.horizon"
        case .keepAwake: on ? "cup.and.heat.waves.fill" : "cup.and.saucer.fill"
        case .microphone: on ? "mic.fill" : "mic.slash.fill"
        case .calculator: "plus.forwardslash.minus"
        case .voiceMemos: "waveform"
        case .screenshot: "camera.viewfinder"
        case .notes: "note.text"
        case .lockScreen: "lock.fill"
        case .focus: "moon.fill"
        case .clock: "clock.fill"
        case .home: "house.fill"
        case .soundOutput, .outputMute, .trueTone, .stageManager, .lowPowerMode, .screenMirroring, .missionControl,
             .showDesktop, .appsLauncher, .characterViewer, .displaySleep:
            ExtendedControls.symbol(of: self, on: on)
        }
    }

    /// "On", "Off", or what it does.
    func status(on: Bool) -> String {
        switch self {
        case .airDrop, .calculator, .voiceMemos, .notes, .focus, .clock, .home: String(localized: "Open")
        case .screenshot: String(localized: "Capture")
        case .lockScreen: String(localized: "Lock")
        case .microphone: on ? String(localized: "On") : String(localized: "Muted")
        default: ExtendedControls.status(of: self, on: on) ?? (on ? String(localized: "On") : String(localized: "Off"))
        }
    }

    /// The longer of its two states ("Muted" beside "On"): a label sized for it does not change
    /// size when the state flips.
    var longestStatus: String {
        let on = status(on: true), off = status(on: false)
        return on.count >= off.count ? on : off
    }

    /// Opens something rather than switching (no state to show).
    var isAction: Bool {
        switch self {
        case .wifi, .bluetooth, .darkMode, .nightShift, .keepAwake, .microphone: false
        case .airDrop, .calculator, .voiceMemos, .screenshot, .notes, .lockScreen, .focus, .clock, .home: true
        case .soundOutput, .outputMute, .trueTone, .stageManager, .lowPowerMode, .screenMirroring, .missionControl,
             .showDesktop, .appsLauncher, .characterViewer, .displaySleep:
            ExtendedControls.isAction(self)
        }
    }

    /// What an action opens: an app, or a System Settings pane.
    var actionURL: URL? {
        switch self {
        case .airDrop: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app/Contents/Applications/AirDrop.app")
        case .calculator: URL(fileURLWithPath: "/System/Applications/Calculator.app")
        case .voiceMemos: URL(fileURLWithPath: "/System/Applications/VoiceMemos.app")
        case .screenshot: URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app")
        case .notes: URL(fileURLWithPath: "/System/Applications/Notes.app")
        case .clock: URL(fileURLWithPath: "/System/Applications/Clock.app")
        case .home: URL(fileURLWithPath: "/System/Applications/Home.app")
        case .focus: URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension")
        case .soundOutput, .outputMute, .trueTone, .stageManager, .lowPowerMode, .screenMirroring, .missionControl,
             .showDesktop, .appsLauncher, .characterViewer, .displaySleep:
            ExtendedControls.actionURL(of: self)
        default: nil
        }
    }
}

/// Reads and switches the Control Center items the widgets offer.
///
/// Energy: nothing polls. States are read when a widget comes on screen (`refresh`) and right
/// after a switch; Dark Mode also follows the system's theme notification while observed. The
/// private switches (Bluetooth, Night Shift, keyboard backlight, Dark Mode) are looked up once
/// with `dlsym` / `NSClassFromString` and simply stay unavailable if an OS release drops them.
@Observable final class SystemControls {
    private(set) var states: [SystemControl: Bool] = [:]
    /// 0…1, nil without a keyboard backlight.
    private(set) var keyboardBrightness: Double?
    /// The last switch that failed, for a moment (the widget shakes it).
    private(set) var failed: SystemControl?

    /// How many widgets on screen show each control. Only these are read: reading Bluetooth asks
    /// for its permission the first time.
    @ObservationIgnored private var shown: [SystemControl: Int] = [:]
    @ObservationIgnored private var themeToken: (any NSObjectProtocol)?
    @ObservationIgnored private var awakeAssertion: IOPMAssertionID?

    /// How a switch is read and made (a test's stand in for the Mac's). On the main thread, the radios
    /// (`isRadio`) on their own queue.
    nonisolated struct Mac: Sendable {
        var isOn: @Sendable (SystemControl) -> Bool
        /// False: refused.
        var set: @Sendable (SystemControl, Bool) -> Bool
    }
    @ObservationIgnored private let mac: Mac
    /// How long after a switch it is read back.
    @ObservationIgnored private let readBackDelay: Duration

    /// What was switched a moment ago and may still read as before: Bluetooth says Off for a second or
    /// more after it was switched on. Shown so, the switch went back by itself, and the next click
    /// switched it to what it already was.
    @ObservationIgnored private var settling: [SystemControl: (target: Bool, until: ContinuousClock.Instant)] = [:]
    /// By then it is what it reads as.
    @ObservationIgnored private let settleTime: Duration

    init(mac: Mac = .real, readBackDelay: Duration = .milliseconds(600), settleTime: Duration = .seconds(5)) {
        self.mac = mac
        self.readBackDelay = readBackDelay
        self.settleTime = settleTime
    }

    /// What to show for a reading: itself, or while the switch is on its way there, its target.
    private func shownState(_ control: SystemControl, reading on: Bool) -> Bool {
        guard let switched = settling[control] else { return on }
        guard on != switched.target, ContinuousClock.now < switched.until else {
            settling[control] = nil
            return on
        }
        return switched.target
    }

    func isOn(_ control: SystemControl) -> Bool { states[control] ?? false }

    /// A widget showing `control` appeared (balanced by `stopObserving`).
    func startObserving(_ control: SystemControl) {
        shown[control, default: 0] += 1
        refresh()
        if control == .darkMode, themeToken == nil {
            themeToken = DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.states[.darkMode] = Self.readDarkMode() }
            }
        }
    }

    func stopObserving(_ control: SystemControl) {
        let count = (shown[control] ?? 0) - 1
        shown[control] = count > 0 ? count : nil
        if shown[.darkMode] == nil, let themeToken {
            DistributedNotificationCenter.default().removeObserver(themeToken)
            self.themeToken = nil
        }
    }

    /// The pointer came back onto the open panel: a switch may have been made elsewhere meanwhile (Control
    /// Center, a key), and a click goes by what is shown.
    func pointerCame() { if !shown.isEmpty { refresh() } }

    /// The sound changed, perhaps by the mute key with the pointer on the panel.
    func soundChanged() {
        guard shown[.outputMute] != nil else { return }
        let muted = shownState(.outputMute, reading: read(.outputMute))
        if states[.outputMute] != muted { states[.outputMute] = muted }
    }

    func refresh() {
        var next = states
        for control in shown.keys where !Self.isRadio(control) { next[control] = shownState(control, reading: read(control)) }
        if next != states { states = next }
        for control in shown.keys where Self.isRadio(control) { readRadio(control, waitsAtFirst: true) }
        let keyboard = Private.keyboardBrightness()
        if keyboard != keyboardBrightness { keyboardBrightness = keyboard }
    }

    /// A control's state read from the system now, also when no widget shows it (Spotlight's
    /// switches: `refresh` reads only the ones on screen). `found` at once; Wi-Fi's and
    /// Bluetooth's a moment later (`readRadio`).
    func liveState(of control: SystemControl, _ found: @escaping @MainActor (Bool) -> Void) {
        guard !Self.isRadio(control) else { return readRadio(control, waitsAtFirst: false, found) }
        let on = shownState(control, reading: read(control))
        if states[control] != on { states[control] = on }
        found(on)
    }

    // MARK: Wi-Fi and Bluetooth

    private static func isRadio(_ control: SystemControl) -> Bool { control == .wifi || control == .bluetooth }

    /// Where Wi-Fi and Bluetooth are read and switched, one after the other: each is a message to a
    /// daemon that waits for its answer (a switch of Wi-Fi for as long as the radio takes), which is
    /// not the main thread's to wait for.
    nonisolated private static let radios = DispatchQueue(label: "com.davidvarga.notchisland.radios", qos: .userInitiated)

    /// How many times each was switched here: a read that began before does not undo a switch.
    @ObservationIgnored private var switches: [SystemControl: Int] = [:]

    /// Reads a radio, its last known state standing until the answer is there. `waitsAtFirst`: one
    /// never read has no state to stand, and its first frame would say Off whatever it is, so that
    /// one answer is waited for (a millisecond or two; not for long if it does not come).
    private func readRadio(_ control: SystemControl, waitsAtFirst: Bool, _ found: (@MainActor (Bool) -> Void)? = nil) {
        let switched = switches[control]
        let first = waitsAtFirst && states[control] == nil ? FirstAnswer() : nil
        Self.radios.async { [weak self, mac] in
            let on = mac.isOn(control)
            first?.give(on)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if self.switches[control] == switched {
                        let on = self.shownState(control, reading: on)
                        if self.states[control] != on { self.states[control] = on }
                    }
                    found?(self.states[control] ?? on)
                }
            }
        }
        if let on = first?.wait(for: .milliseconds(150)) { states[control] = on }
    }

    /// An answer from another thread, waited for once.
    nonisolated private final class FirstAnswer: Sendable {
        private let value = Mutex<Bool?>(nil)
        private let isThere = DispatchSemaphore(value: 0)

        func give(_ on: Bool) {
            value.withLock { $0 = on }
            isThere.signal()
        }

        func wait(for limit: DispatchTimeInterval) -> Bool? {
            guard isThere.wait(timeout: .now() + limit) == .success else { return nil }
            return value.withLock { $0 }
        }
    }

    nonisolated fileprivate static func radioIsOn(_ control: SystemControl) -> Bool {
        control == .wifi ? CWWiFiClient.shared().interface()?.powerOn() ?? false : Private.bluetoothPower() ?? false
    }

    nonisolated fileprivate static func switchRadio(_ control: SystemControl, to target: Bool) -> Bool {
        control == .wifi ? (try? CWWiFiClient.shared().interface()?.setPower(target)) != nil : Private.setBluetoothPower(target)
    }

    /// Shown switched at once; back as it was, and shaken, when the system refuses.
    private func setRadio(_ control: SystemControl, to target: Bool) {
        let before = states[control]
        let switched = (switches[control] ?? 0) + 1
        switches[control] = switched
        states[control] = target
        settling[control] = (target, .now + settleTime)
        Self.radios.async { [weak self, mac] in
            let succeeded = mac.set(control, target)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if !succeeded {
                        if self.switches[control] == switched {
                            self.states[control] = before
                            self.settling[control] = nil
                        }
                        self.showFailure(of: control)
                    }
                    self.readBack()
                }
            }
        }
    }

    private func read(_ control: SystemControl) -> Bool {
        switch control {
        // Not here (`readRadio`).
        case .wifi, .bluetooth: states[control] ?? false
        case .keepAwake: awakeAssertion != nil
        default: mac.isOn(control)
        }
    }

    func toggle(_ control: SystemControl) { set(control, to: !isOn(control)) }

    /// Switches `control` to `target`; an action (AirDrop, Lock Screen…) just runs.
    func set(_ control: SystemControl, to target: Bool) {
        let succeeded: Bool
        switch control {
        case .wifi, .bluetooth:
            setRadio(control, to: target)
            return
        case .lockScreen:
            if !Private.lockScreen() { Log.app.error("lock screen unavailable") }
            return
        case .airDrop, .calculator, .voiceMemos, .screenshot, .notes, .focus, .clock, .home:
            if let url = control.actionURL { NSWorkspace.shared.open(url) }
            return
        case .keepAwake:
            succeeded = setKeepAwake(target)
        default:
            succeeded = mac.set(control, target)
        }
        // Low Power Mode's click only opens its settings: nothing is switched yet, and shown switched
        // it went back a moment later.
        if !succeeded {
            showFailure(of: control)
        } else if !control.isAction, control != .lowPowerMode {
            states[control] = target
            settling[control] = (target, .now + settleTime)
        }
        readBack()
    }

    private func showFailure(of control: SystemControl) {
        Log.app.error("control \(control.rawValue, privacy: .public) could not be switched")
        failed = control
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if self?.failed == control { self?.failed = nil }
        }
    }

    /// Reads back what the system actually did (a switch may be refused or take a moment), and again
    /// while one of those shown is still on its way.
    private func readBack() {
        Task { [weak self, readBackDelay] in
            try? await Task.sleep(for: readBackDelay)
            guard let self else { return }
            self.refresh()
            if self.shown.keys.contains(where: { self.settling[$0] != nil }) { self.readBack() }
        }
    }

    func setKeyboardBrightness(_ value: Double) {
        guard Private.setKeyboardBrightness(value) else { return }
        keyboardBrightness = value
    }

    /// Keeps the Mac (and its display) awake until switched off or the app quits.
    private func setKeepAwake(_ on: Bool) -> Bool {
        if on {
            guard awakeAssertion == nil else { return true }
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                                     IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                     "NotchIsland Keep Awake" as CFString, &id)
            guard result == kIOReturnSuccess else { return false }
            awakeAssertion = id
        } else if let id = awakeAssertion {
            IOPMAssertionRelease(id)
            awakeAssertion = nil
        }
        return true
    }

    fileprivate static func readDarkMode() -> Bool {
        Private.darkMode() ?? (UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark")
    }

    isolated deinit {
        if let id = awakeAssertion { IOPMAssertionRelease(id) }
        if let themeToken { DistributedNotificationCenter.default().removeObserver(themeToken) }
    }
}

nonisolated extension SystemControls.Mac {
    static let real = SystemControls.Mac { control in
        if control == .wifi || control == .bluetooth { return SystemControls.radioIsOn(control) }
        // All but the radios on the main thread (`SystemControls.read`).
        return MainActor.assumeIsolated {
            switch control {
            case .darkMode: SystemControls.readDarkMode()
            case .nightShift: Private.nightShiftActive() ?? false
            case .microphone: !(Microphone.isMuted() ?? false)
            default: ExtendedControls.isOn(control)
            }
        }
    } set: { control, target in
        if control == .wifi || control == .bluetooth { return SystemControls.switchRadio(control, to: target) }
        return MainActor.assumeIsolated {
            switch control {
            case .darkMode: Private.setDarkMode(target)
            case .nightShift: Private.setNightShift(target)
            case .microphone: Microphone.setMuted(!target)
            default: ExtendedControls.toggle(control, to: target)
            }
        }
    }
}

/// The default input device's mute (the Control Center microphone switch).
nonisolated enum Microphone {
    private static func defaultInput() -> AudioObjectID? {
        var device = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr,
              device != 0 else { return nil }
        return device
    }

    private static var muteAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeInput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    static func isMuted() -> Bool? {
        guard let device = defaultInput() else { return nil }
        var address = muteAddress
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var muted = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &muted) == noErr else { return nil }
        return muted != 0
    }

    static func setMuted(_ muted: Bool) -> Bool {
        guard let device = defaultInput() else { return false }
        var address = muteAddress
        var value = UInt32(muted ? 1 : 0)
        return AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value) == noErr
    }
}

/// Private system switches, looked up at run time.
private enum Private {
    // MARK: Bluetooth (IOBluetooth)

    nonisolated(unsafe) private static let bluetooth = dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_LAZY)
    private typealias GetPower = @convention(c) () -> Int32
    private typealias SetPower = @convention(c) (Int32) -> Void

    nonisolated static func bluetoothPower() -> Bool? {
        // Reading the controller needs the Bluetooth permission (NSBluetoothAlwaysUsageDescription).
        guard let symbol = dlsym(bluetooth, "IOBluetoothPreferenceGetControllerPowerState") else { return nil }
        return unsafeBitCast(symbol, to: GetPower.self)() != 0
    }

    nonisolated static func setBluetoothPower(_ on: Bool) -> Bool {
        guard let symbol = dlsym(bluetooth, "IOBluetoothPreferenceSetControllerPowerState") else { return false }
        unsafeBitCast(symbol, to: SetPower.self)(on ? 1 : 0)
        return true
    }

    // MARK: Lock Screen (login)

    private static let login = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY)
    private typealias LockNow = @convention(c) () -> Void

    /// Locks the screen at once, as Control Center's Lock Screen does.
    static func lockScreen() -> Bool {
        guard let symbol = dlsym(login, "SACLockScreenImmediate") else { return false }
        unsafeBitCast(symbol, to: LockNow.self)()
        return true
    }

    // MARK: Dark Mode (SkyLight)

    private static let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
    private typealias GetTheme = @convention(c) () -> Bool
    private typealias SetTheme = @convention(c) (Bool) -> Void

    static func darkMode() -> Bool? {
        guard let symbol = dlsym(skyLight, "SLSGetAppearanceThemeLegacy") else { return nil }
        return unsafeBitCast(symbol, to: GetTheme.self)()
    }

    static func setDarkMode(_ on: Bool) -> Bool {
        guard let symbol = dlsym(skyLight, "SLSSetAppearanceThemeLegacy") else { return false }
        unsafeBitCast(symbol, to: SetTheme.self)(on)
        return true
    }

    // MARK: Night Shift and keyboard backlight (CoreBrightness)

    private static let coreBrightness = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY)

    private static let blueLight: NSObject? = {
        _ = coreBrightness
        return (NSClassFromString("CBBlueLightClient") as? NSObject.Type)?.init()
    }()

    private static let keyboard: NSObject? = {
        _ = coreBrightness
        return (NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type)?.init()
    }()

    /// `getBlueLightStatus:` fills a struct: whether the client is active, then whether the screen is
    /// warm now, which is what `setEnabled:` sets (then the schedule).
    static func nightShiftActive() -> Bool? {
        guard let client = blueLight else { return nil }
        let selector = NSSelectorFromString("getBlueLightStatus:")
        guard client.responds(to: selector) else { return nil }
        typealias Get = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
        let status = UnsafeMutableRawPointer.allocate(byteCount: 128, alignment: 8)
        defer { status.deallocate() }
        status.initializeMemory(as: UInt8.self, repeating: 0, count: 128)
        guard unsafeBitCast(client.method(for: selector), to: Get.self)(client, selector, status) else { return nil }
        return status.load(fromByteOffset: 1, as: UInt8.self) != 0
    }

    static func setNightShift(_ on: Bool) -> Bool {
        guard let client = blueLight else { return false }
        let selector = NSSelectorFromString("setEnabled:")
        guard client.responds(to: selector) else { return false }
        typealias Set = @convention(c) (AnyObject, Selector, Bool) -> Bool
        return unsafeBitCast(client.method(for: selector), to: Set.self)(client, selector, on)
    }

    private static var keyboardID: UInt64? {
        guard let client = keyboard else { return nil }
        let selector = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard client.responds(to: selector) else { return nil }
        let ids = client.perform(selector)?.takeRetainedValue() as? [NSNumber]
        return ids?.first?.uint64Value
    }

    static func keyboardBrightness() -> Double? {
        guard let client = keyboard, let id = keyboardID else { return nil }
        let selector = NSSelectorFromString("brightnessForKeyboard:")
        guard client.responds(to: selector) else { return nil }
        typealias Get = @convention(c) (AnyObject, Selector, UInt64) -> Float
        return Double(unsafeBitCast(client.method(for: selector), to: Get.self)(client, selector, id))
    }

    static func setKeyboardBrightness(_ value: Double) -> Bool {
        guard let client = keyboard, let id = keyboardID else { return false }
        let selector = NSSelectorFromString("setBrightness:forKeyboard:")
        guard client.responds(to: selector) else { return false }
        typealias Set = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
        return unsafeBitCast(client.method(for: selector), to: Set.self)(client, selector, Float(min(max(value, 0), 1)), id)
    }
}
