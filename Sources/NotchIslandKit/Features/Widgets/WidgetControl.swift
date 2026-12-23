import Foundation

/// What a control widget (`ControlWidget`) switches or opens: one of Control Center's controls,
/// Siri, or the screen recording. Its name, its symbol, its state as words, and whether it only
/// opens something.
nonisolated enum WidgetControl: Hashable, Sendable {
    case system(SystemControl)
    case assistant
    /// Starts and stops recording the screen (`ScreenRecorder`): on while it records.
    case screenRecording
    /// Turns the Mac's camera on and off (`CameraCenter`): on while it runs.
    case camera

    var title: String {
        switch self {
        case .system(let control): control.title
        case .assistant: "Siri"
        case .screenRecording: String(localized: "Screen Recording")
        case .camera: String(localized: "Camera")
        }
    }

    /// What a widget calls it, from the longest: in fewer words where the whole name is too long for two cells at the
    /// size its neighbours' are set at, in one short word for one cell (`Wording`).
    var names: [String] {
        switch self {
        case .system(let control): [control.title] + Self.shorter(control)
        // As its field has it, where there is room.
        case .assistant: [String(localized: "Ask Siri"), title]
        case .screenRecording: [title, String(localized: "Record Screen"), String(localized: "Rec")]
        case .camera: [title, String(localized: "Cam")]
        }
    }

    private static func shorter(_ control: SystemControl) -> [String] {
        switch control {
        case .wifi, .notes, .focus, .clock, .home, .outputMute, .appsLauncher: []
        case .bluetooth: [String(localized: "BT")]
        case .airDrop: [String(localized: "Drop")]
        case .darkMode: [String(localized: "Dark")]
        case .nightShift: [String(localized: "Night")]
        case .keepAwake: [String(localized: "Awake")]
        case .microphone: [String(localized: "Mic")]
        case .calculator: [String(localized: "Calc")]
        case .voiceMemos: [String(localized: "Voice")]
        case .screenshot: [String(localized: "Shot")]
        case .lockScreen: [String(localized: "Lock")]
        case .soundOutput: [String(localized: "Sound")]
        case .trueTone: [String(localized: "Tone")]
        case .stageManager: [String(localized: "Stage")]
        case .lowPowerMode: [String(localized: "Low Power"), String(localized: "Power")]
        case .screenMirroring: [String(localized: "Mirror")]
        case .missionControl: [String(localized: "Space")]
        case .showDesktop: [String(localized: "Desk")]
        case .characterViewer: [String(localized: "Emoji")]
        case .displaySleep: [String(localized: "Sleep")]
        }
    }

    /// The symbol the widget draws: the control's own, but Bluetooth's and AirDrop's logos, which
    /// the system has no symbol for, drawn by hand (`DrawnSymbol`).
    func symbol(on: Bool) -> String {
        switch self {
        case .system(.bluetooth): DrawnSymbol.bluetoothName
        case .system(.airDrop): DrawnSymbol.airDropName
        case .system(let control): control.symbol(on: on)
        case .assistant: "siri"
        case .screenRecording: on ? "record.circle.fill" : "record.circle"
        case .camera: on ? "video.fill" : "video"
        }
    }

    /// "On" or "Off", or what else it is now: a screen recording's time is the widget's to run (`ControlWidget`).
    func status(on: Bool) -> String {
        switch self {
        // What is muted is off as well: the switch is Mute.
        case .system(.outputMute), .camera, .assistant: on ? String(localized: "On") : String(localized: "Off")
        case .system(let control): control.status(on: on)
        case .screenRecording: on ? String(localized: "Recording") : String(localized: "Off")
        }
    }

    /// The longer of its two states: a label sized for it does not change size when it flips. (Of a control that has
    /// two: where the sound plays is read from the system.)
    var longestStatus: String {
        guard self != .screenRecording else { return status(on: false) }
        let on = status(on: true), off = status(on: false)
        return on.count >= off.count ? on : off
    }

    /// There is something to say of it besides its name: it is on or off, or the sound plays somewhere. What only
    /// opens or does something says its name alone — "Open" under every app told nothing.
    var hasState: Bool { !isAction || self == .system(.soundOutput) }

    /// Opens or does something rather than switching: no state to show.
    var isAction: Bool {
        switch self {
        case .system(let control): control.isAction
        case .assistant: true
        case .screenRecording, .camera: false
        }
    }

    var systemControl: SystemControl? {
        if case .system(let control) = self { control } else { nil }
    }
}

/// The level a level widget (`LevelWidget`) shows and sets.
nonisolated enum WidgetLevel: Hashable, Sendable {
    case volume, brightness, keyboard

    /// What the slider is called (for VoiceOver).
    var title: String {
        switch self {
        case .volume: String(localized: "Volume")
        case .brightness: String(localized: "Display Brightness")
        case .keyboard: String(localized: "Keyboard Brightness")
        }
    }

    /// The island's own level, where it is one (the keyboard's is `SystemControls`').
    var levelKind: LevelKind? {
        switch self {
        case .volume: .volume
        case .brightness: .brightness
        case .keyboard: nil
        }
    }

    /// The symbol for `reading`: the volume's speaker and the display's sun as the island draws
    /// them, the keyboard's light dimmed at zero.
    func symbol(_ reading: LevelReading) -> String {
        switch self {
        case .volume: IslandFormat.levelSymbol(.volume, reading: reading)
        case .brightness: IslandFormat.levelSymbol(.brightness, reading: reading)
        case .keyboard: reading.value < 0.01 ? "light.min" : "light.max"
        }
    }
}

nonisolated extension SoundOutput {
    /// A device's `name` in fewer words, from the longest: without whose it is ("AirPods Pro"), the Mac's own speakers as
    /// just that ("MacBook Pro Speakers": which Mac is no question), any other without what goes without saying ("Studio
    /// Display Speakers", "Multi-Output Device", "External Headphones").
    static func shorter(_ name: String) -> [String] {
        func range(_ pattern: String, in name: String) -> Range<String.Index>? { name.range(of: pattern, options: .regularExpression) }
        guard range(#"^(MacBook|iMac|Mac) ?.*Speakers$"#, in: name) == nil else { return [String(localized: "Speakers")] }
        var names = [name]
        for pattern in [#"^.+[’']s "#, #"^External "#, #"(?<=.{5}) (Display Audio|Speakers|Device)$"#] {
            guard var short = names.last, let spare = range(pattern, in: short) else { continue }
            short.removeSubrange(spare)
            names.append(short)
        }
        return Array(names.dropFirst())
    }
}
