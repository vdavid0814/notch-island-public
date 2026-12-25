import SwiftUI

/// Live Activities ▸ Lyrics: the words of the song that plays (`LyricsCenter`). What is sent for them, and where to, is said on
/// the page itself, not behind its ⓘ.
struct LyricsSettingsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var preferences = model.preferences
        let isOn = preferences.lyrics.isOn
        Section {
            Toggle(isOn: $preferences.lyrics.isOn) {
                InfoLabel("Show lyrics", "The words of the song that is playing, line by line as it is sung. The Lyrics widget, in Widgets, has all of them: scroll through, or click a line to play from there. Now Playing can have them too: switch Lyrics on in its settings. A double-click on the song's title then puts them away, and another brings them back. Not every song has them; for some they come without times, and then only the widgets show them.")
            }
            .disabled(!preferences.showNowPlaying)
            Text("Needs Now Playing in Live Activities, which tells the island what is playing.")
                .font(.caption)
                .foregroundStyle(SettingsPalette.secondary)
                .settingsFolded(preferences.showNowPlaying)
            Toggle(isOn: $preferences.lyrics.underNotch) {
                InfoLabel("Under the notch", "While a song plays and the island is closed, the line being sung is on a row under the notch, as large as New Track's title. Where nobody sings, it goes.")
            }
            .settingsFolded(!isOn)
            Toggle(isOn: $preferences.lyrics.inBrowsers) {
                InfoLabel("Music in browsers too", "YouTube, web players and the like. A browser does not say what is music, so the name of any video you play, from half a minute to a quarter of an hour long, is looked up too.")
            }
            .settingsFolded(!isOn)
        } header: {
            Text("Lyrics")
        } footer: {
            Text("To find the words, NotchIsland sends each song's title, artist and length to lrclib.net, a free library its users add to. Like any website, it also sees your internet address. Nothing is sent while this is off.")
        }
    }
}
