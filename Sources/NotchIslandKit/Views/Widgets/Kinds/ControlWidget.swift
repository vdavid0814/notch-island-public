import SwiftUI

/// One of Control Center's controls (Wi-Fi first), Siri or the screen recording as a widget: alone
/// the widget itself is the button; with its name or state on, a tile (`ControlLayout`).
///
/// A switch shows its state — its button filled with the accent while it is on, and On or Off where there is
/// room; an action (AirDrop, Calculator, Lock Screen, Siri…) opens or does something and has none: its button
/// is always clear, its name alone.
struct ControlWidget: View {
    let control: WidgetControl
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview

    /// On: a switch that is on (in a picture, every switch). An action never is.
    static func isOn(_ control: WidgetControl, model: AppModel, picture: Bool) -> Bool {
        // A picture shows the recording as it starts: off.
        if control == .screenRecording { return !picture && model.recorder.isRecording }
        // A picture shows the camera off, as it is until turned on.
        if control == .camera { return !picture && model.camera.isOn }
        guard !control.isAction, let system = control.systemControl else { return false }
        return picture || model.controls.isOn(system)
    }

    /// A picture's state where the live one is this Mac's own (where the sound plays): a sample,
    /// so a picture is the same on every Mac and with any output.
    static func status(_ control: WidgetControl, on: Bool, picture: Bool) -> String {
        picture && control == .system(.soundOutput) ? String(localized: "Speakers") : control.status(on: on)
    }

    /// Its button's colour while it is on: recording is red, as the notch shows it.
    static func tint(_ control: WidgetControl) -> Color { control == .screenRecording ? RecordingStyle.red : .islandAccent }

    /// What its button is for: a switch, on or off, or an action.
    static func role(_ control: WidgetControl, on: Bool) -> WidgetButton.Role { control.isAction ? .plain : .toggle(isOn: on) }

    var body: some View {
        let on = Self.isOn(control, model: model, picture: isPreview)
        let system = control.systemControl
        let failed = system != nil && model.controls.failed == system
        let status = Self.status(control, on: on, picture: isPreview)
        let (device, room) = control == .system(.soundOutput) ? Self.device(status, of: widget, in: room) : (nil, room)
        Button {
            guard !isPreview else { return }
            perform()
            model.haptics.play(.tick)
        } label: {
            WidgetCanvas(widget: widget, room: room) { part in
                switch part.id {
                case .controlButton:
                    WidgetButton(part: part, symbol: control.symbol(on: on), role: Self.role(control, on: on), tint: Self.tint(control),
                                 gradient: control == .assistant ? WidgetSpecs.siri.map(\.color) : nil)
                case .controlName: name(part)
                default: state(part, status, on: on, device: device)
                }
            }
            // A failed switch shakes.
            .offset(x: failed ? 3 : 0)
            // The whole widget is the switch, its margin too.
            .contentShape(Rectangle().inset(by: -room.padding))
        }
        .buttonStyle(.plain)
        .animation(Motion.content, value: on)
        .animation(.spring(duration: 0.12, bounce: 0.6).repeatCount(3, autoreverses: true), value: failed)
        .help(control.title)
        .accessibilityLabel(control.title)
        .accessibilityValue(control.isAction ? "" : status)
        .accessibilityAddTraits(control.isAction ? .isButton : [.isButton, .isToggle])
        .whileShown {
            if !isPreview, let system { withoutAnimation { model.controls.startObserving(system) } }
        } stop: {
            if !isPreview, let system { model.controls.stopObserving(system) }
        }
    }

    /// Its name in the words its layout reckoned with; in a box or at a size of its own, in the longest that can be read.
    @ViewBuilder private func name(_ part: PlacedPart) -> some View {
        if part.style.isPlaced {
            WidgetText(part: part, text: control.names.first ?? control.title, shorter: Array(control.names.dropFirst()))
        } else {
            WidgetText(part: part, text: Self.wording(ControlLayout.names(control, widget, room), for: part))
        }
    }

    /// Its state: On or Off, how long the screen has been recorded, or where the sound plays (`device`).
    @ViewBuilder private func state(_ part: PlacedPart, _ status: String, on: Bool, device: String?) -> some View {
        if control == .screenRecording, on {
            TickingValue(anchor: model.recorder.startedAt, countsDown: false, still: 0) { WidgetText(part: part, text: IslandFormat.clock($0)) }
        } else if let device {
            WidgetText(part: part, text: part.style.isPlaced ? status : device, shorter: part.style.isPlaced ? SoundOutput.shorter(status) : [])
        } else {
            let states = ControlLayout.states(control, isNamed: widget.shows(.controlName))
            let widest = control == .screenRecording ? control.longestStatus : states.on.count >= states.off.count ? states.on : states.off
            WidgetText(part: part, text: control == .screenRecording ? status : on ? states.on : states.off, widest: widest)
                // Fading over as the button's colour does.
                .contentTransition(.opacity)
        }
    }

    /// The device called `name` in the words `widget` has room for, and `room` told how large they are whole there: the
    /// longest that can be with the widget's own name under them, else the longest that can be alone. In two cells, where a
    /// long one would have only a few letters left, it is that name instead. (One given a place or a size in Customize has it
    /// whatever plays.)
    static func device(_ name: String, of widget: IslandWidget, in room: WidgetRoom) -> (name: String, room: WidgetRoom) {
        // As wide whatever it reads.
        let slots = WidgetLayouts.layout(widget, room)
        guard let part = slots[.controlStatus], var slot = part.text else { return (name, room) }
        slot.box = nil
        // As large as the names beside it, not as the longer one that stood in for it.
        slot.size = max(slot.size, ControlLayout.size(.system(.soundOutput), widget, room))
        let names = [name] + SoundOutput.shorter(name) + (ControlLayout.isNarrow(room) ? [WidgetControl.system(.soundOutput).title] : [])
        guard !widget.isSetApart(.controlStatus), !widget.isSetApart(.controlName) else {
            return (Wording(names, width: part.frame.width, size: slot.size, lines: slot.lines, weight: slot.weight).text, room)
        }
        let ways = names.map { name in
            var told = room
            let whole = TextFit.whole(name, width: part.frame.width, lines: 3, style: widget.textStyle(of: .controlStatus).typeOnly, slot: slot)
            told.whole[.controlStatus] = whole
            let layout = WidgetLayouts.layout(widget, told), set = layout[.controlStatus]?.text
            let isGood = set.map { Wording.isGood(min($0.size, whole[min($0.lines, whole.count) - 1]), of: slot.size) } ?? false
            return (name: name, room: told, isGood: isGood, isNamed: layout[.controlName] != nil)
        }
        let best = ways.first { $0.isGood && $0.isNamed } ?? ways.first(where: \.isGood) ?? ways[ways.count - 1]
        return (best.name, best.room)
    }

    /// Which of `names` stands in `part`, as its layout chose.
    static func wording(_ names: [String], for part: PlacedPart) -> String {
        guard let slot = part.slot.text else { return names.first ?? "" }
        return Wording.set(names, width: part.slot.frame.width, size: slot.size, lines: slot.lines, weight: slot.weight)
    }

    /// The switch, or the action: Siri opens in the notch.
    private func perform() {
        switch control {
        case .system(let system): model.controls.toggle(system)
        case .assistant: model.perform(.assistant)
        case .screenRecording: model.perform(.toggleRecording)
        case .camera: model.camera.toggle()
        }
    }
}
