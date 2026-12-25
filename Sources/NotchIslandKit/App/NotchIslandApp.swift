import AppKit
import SwiftUI

/// The app. It has no scene of its own to show: the island is an AppKit panel owned by the window
/// controller (SwiftUI scenes cannot sit in the menu-bar strip), Settings is an `NSWindow` so it can be
/// opened from the island, the menu, a URL or a Finder re-open alike, and the menu bar's icon is a
/// status item (`MenuBarItem`). SwiftUI still brings the main menu, whose Edit menu gives the text
/// fields ⌘C, ⌘V and the like.
public struct NotchIslandApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    public init() {}

    public var body: some Scene {
        // An app has to have one; this one is never opened (⌘, shows the app's own Settings).
        SwiftUI.Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appSettings) {
                    Button("Settings…") { AppModel.shared.perform(.showSettings) }
                        .keyboardShortcut(",")
                }
            }
    }
}
