import SwiftUI

/// Live Activities ▸ Lock Screen: the notch while the Mac is locked (`LockScreenNotch`).
struct LockScreenSettingsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var preferences = model.preferences
        let isOn = preferences.lockScreen.isOn, isAvailable = LockScreenSpace.isAvailable
        Section("Lock Screen") {
            Toggle(isOn: $preferences.lockScreen.isOn) {
                InfoLabel("Show on the Lock Screen", "While the Mac is locked, the notch shows only what is chosen here. Never your files, what you copied, events, messages or searches. Anyone at the Mac can see it and use the song's controls without unlocking. The password field and the keyboard stay with macOS.")
            }
            .disabled(!isAvailable)
            if !isAvailable {
                StatusLabel(title: String(localized: "Not available on this version of macOS"), tone: .neutral)
            }
            Toggle(isOn: $preferences.lockScreen.showsSong) {
                InfoLabel("Song and its controls", "The cover beside the notch while something plays. Point at it for the title, the artist, Play, Previous, Next and the place in the song.")
            }
            .settingsFolded(!isOn)
            Toggle("Timer and stopwatch", isOn: $preferences.lockScreen.showsTimer)
                .settingsFolded(!isOn)
            Toggle("Battery while charging", isOn: $preferences.lockScreen.showsCharge)
                .settingsFolded(!isOn)
        }
    }
}
