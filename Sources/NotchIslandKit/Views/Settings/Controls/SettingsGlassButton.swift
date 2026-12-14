import SwiftUI

/// Settings' small buttons beside a row or a title: the system's own Liquid Glass button, all of one
/// size (asked for, Dec 14: Save / Open App Settings were drawn by hand, black with a grey line, and
/// the Mix buttons were two different sizes). Settings' other buttons stay the form's bordered ones.
extension View {
    func settingsGlassButton() -> some View {
        buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .controlSize(SettingsGlassButton.controlSize)
    }
}

nonisolated enum SettingsGlassButton {
    static let controlSize: ControlSize = .small
}

/// The button that opens a colour's mixer under its row, and closes it again (Done): the theme's,
/// the blur colour's, a widget's background and an element's colours — the same button everywhere.
struct MixButton: View {
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            Label(isOpen ? "Done" : "Mix", systemImage: isOpen ? "checkmark" : "paintpalette.fill")
                .contentTransition(.symbolEffect(.replace))
        }
        .settingsGlassButton()
    }
}
