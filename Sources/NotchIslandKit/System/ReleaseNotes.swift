import SwiftUI

/// What a version brought, for the page shown in the notch after an update (`WhatsNewPage`): first its
/// highlights in pictures, then its features, performance (with the largest numbers), fixes and what is good
/// to know. Written with each release,
/// with the `whats-new` skill; the page shows only the notes of the version that runs
/// (`AppUpdater.current`).
nonisolated struct ReleaseNotes: Sendable {
    enum Section: String, CaseIterable, Identifiable, Sendable {
        case new, performance, fixed, known

        var id: String { rawValue }

        var title: String {
            switch self {
            case .new: String(localized: "Features")
            case .performance: String(localized: "Performance")
            case .fixed: String(localized: "Fixes")
            case .known: String(localized: "Good to Know")
            }
        }
    }

    /// A large number at the top of Performance (three, one row).
    struct Stat: Identifiable, Sendable {
        var title: String
        var symbol: String
        var tint: Color
        var value: String
        var detail: String

        var id: String { title }
    }

    /// A tile of the first page (`WhatsNewHighlights`): a picture drawn from what it says, and its title.
    struct Highlight: Identifiable, Sendable {
        /// What a `.track` tile shows (`WhatsNewHighlights`).
        enum TrackPicture: Sendable { case looks, hero, coverColor, once, browser, tint, restore }
        /// What an `.island` tile shows (`WhatsNewHighlights`).
        enum IslandPicture: Sendable { case opening, bounce, shelfPreview, swipe, levelCard, animations, buttons }

        /// What the tile draws. Only from what is true of the version: its numbers measured, its symbols
        /// those of its cards.
        enum Visual: Sendable {
            /// 0.9.3.1's New Track pictures: the island's real photographs, macOS's own controls and icons.
            case track(TrackPicture)
            /// 0.9.4's pictures: the island's opening as Settings shows it, the app's own controls, and the
            /// island's real photographs.
            case island(IslandPicture)
            /// Glossy symbols side by side, the middle one largest.
            case bubbles([Bubble])
            /// A large number in a ring filled to `fraction`, a short line under it.
            case gauge(value: String, unit: String, fraction: Double, tint: Color, note: String = "")
            /// Bars side by side, before and after: each with its value over it and its version under it.
            case bars([Bar])
            /// Small symbols going into one: several things kept as one.
            case flow([Bubble], into: Bubble)
            /// One symbol in the three icon styles of macOS: Clear, Dark and Tinted.
            case iconStyles(String, tint: Color)
            /// One large symbol, smaller ones around it.
            case orbit(Bubble, around: [Bubble])
        }

        struct Bubble: Sendable {
            var symbol: String
            var tint: Color
        }

        struct Bar: Sendable {
            var label: String
            var value: String
            var amount: Double
            var tint: Color
        }

        var title: String
        var visual: Visual
        var caption = ""

        var id: String { title }
    }

    typealias Item = InfoCard

    var version: String
    /// One line under the title of the first page.
    var summary = ""
    /// The first page's tiles: none, or exactly `highlightSlots`; with none it opens on the cards.
    var highlights: [Highlight] = []
    var stats: [Stat] = []
    var new: [Item]
    var performance: [Item] = []
    var fixed: [Item]
    var known: [Item]

    func items(_ section: Section) -> [Item] {
        switch section {
        case .new: new
        case .performance: performance
        case .fixed: fixed
        case .known: known
        }
    }

    /// A row of the page: a large number's card fits, and three lines of text. Four rows (16 cards) are
    /// lower, so the window doesn't take the whole screen: their cards have three lines at most.
    static func rowHeight(rows: Int) -> CGFloat { rows >= 4 ? 132 : 160 }

    /// The cards a topic may have, the only ones that fill their rows: 2×2, 3×2, 4×2, 3×3, 4×3, 4×4. Asked
    /// for: at least 4, at most 15 and `manyMore`, always even and square with the window (`InfoCardGrid`).
    static let allowedCounts: Set<Int> = [4, 6, 8, 9, 12, 16]

    /// The last of 16 cards: a topic says at most 15 things itself.
    static let manyMore = Item(symbol: "ellipsis.circle.fill", tint: .white, title: String(localized: "And many more…"),
                               detail: String(localized: "Smaller changes all over. Look around Settings to find them."))

    /// Two left, one above the title, two below it, then two right.
    static let highlightSlots = 7

    /// The first page is as high as three rows of cards.
    static let highlightRows = 3

    /// Its cards, Performance's large numbers among them.
    func cardCount(_ section: Section) -> Int {
        items(section).count + (section == .performance ? stats.count : 0)
    }

    /// Cards in each of its rows. Performance's numbers are three in a row, the rest under them too.
    func columns(_ section: Section) -> Int {
        if section == .performance, !stats.isEmpty { return 3 }
        return switch cardCount(section) {
        case 4: 2
        case 8, 12, 16: 4
        default: 3
        }
    }

    /// Its rows: the window is as high as they are (`IslandLayout.size(for:)`).
    func rows(_ section: Section) -> Int {
        (cardCount(section) + columns(section) - 1) / columns(section)
    }

    /// `rows` together, with the gaps between them (`InfoRow.spacing`).
    static func cardsHeight(rows: Int) -> CGFloat {
        let rows = CGFloat(rows)
        return rows * rowHeight(rows: Int(rows)) + max(0, rows - 1) * 12
    }

    /// The sections with anything in them.
    var sections: [Section] { Section.allCases.filter { !items($0).isEmpty } }

    // What’s New for 0.9.4 edited by ChatGPT.
    static let current = ReleaseNotes(
        version: "0.9.4",
        summary: String(localized: "Preview files on the shelf, adjust how the island opens and swipe smoothly between pages."),
        highlights: [
            Highlight(title: String(localized: "Preview files on the shelf"), visual: .island(.shelfPreview),
                      caption: String(localized: "Click a file to preview it on the island. Double-click to open it in its app.")),
            Highlight(title: String(localized: "Smoother page swipes"), visual: .island(.swipe),
                      caption: String(localized: "Pages follow your two-finger swipe and spring back if you stop short.")),
            Highlight(title: String(localized: "New opening animation"), visual: .island(.opening),
                      caption: String(localized: "Widgets grow with the island as it opens and fold back into the notch as it closes.")),
            Highlight(title: String(localized: "New animations all around"), visual: .island(.animations),
                      caption: String(localized: "Volume, brightness and more spring from the notch.")),
            Highlight(title: String(localized: "Liquid Glass buttons"), visual: .island(.buttons),
                      caption: String(localized: "The main action in Settings now stands out in color.")),
            Highlight(title: String(localized: "Adjust the bounce"), visual: .island(.bounce),
                      caption: String(localized: "Drag to preview the opening. Set your bounce in Settings → General.")),
            Highlight(title: String(localized: "Controls hide after use"), visual: .island(.levelCard),
                      caption: String(localized: "Volume and brightness cards stay open while you adjust the slider.")),
        ],
        new: [
            Item(symbol: "tray.full.fill", tint: .teal, title: String(localized: "Preview files on the shelf"),
                 detail: String(localized: "Click a file to see it below the shelf. Click another to switch previews, or double-click to open the file.")),
            Item(symbol: "person.crop.rectangle", tint: .pink, title: String(localized: "Copy a photo’s subject"),
                 detail: String(localized: "Right-click a photo in the shelf preview to copy or share just the subject. You can also share the whole image.")),
            Item(symbol: "arrow.left.and.right", tint: .orange, title: String(localized: "Browse a full shelf"),
                 detail: String(localized: "New files scroll into view automatically. Drag the bar below the files to see the rest.")),
            Item(symbol: "rectangle.expand.vertical", tint: .blue, title: String(localized: "Open from the notch"),
                 detail: String(localized: "Widgets grow and sharpen as the island opens. Settings and banners now expand from the notch too.")),
            Item(symbol: "slider.horizontal.3", tint: .indigo, title: String(localized: "Adjust the bounce"),
                 detail: String(localized: "In General → Opening and Animation, drag Bounce to preview the effect. Choose 0% for no bounce or 80% for the default.")),
            Item(symbol: "hand.draw.fill", tint: .purple, title: String(localized: "Swipe between pages"),
                 detail: String(localized: "Swipe with two fingers and the page follows your movement. Stop partway and it slides back into place.")),
            Item(symbol: "speaker.wave.2.fill", tint: .pink, title: String(localized: "Controls hide after use"),
                 detail: String(localized: "Volume and brightness cards close automatically. Hover over the slider or drag it to keep the controls open.")),
            Item(symbol: "hand.tap.fill", tint: .cyan, title: String(localized: "Feel each slider step"),
                 detail: String(localized: "With haptics on, you feel a tap at each step. For example, Hover delay changes in 10 ms increments.")),
            Item(symbol: "capsule.fill", tint: .blue, title: String(localized: "Liquid Glass buttons"),
                 detail: String(localized: "Settings, Customize, Size and Top Bar now use macOS Liquid Glass buttons. The main action stands out in color.")),
        ],
        performance: [
            Item(symbol: "square.grid.3x3.fill", tint: .blue, title: String(localized: "Smoother app gallery in Spotlight"),
                 detail: String(localized: "NotchIsland prepares app icons in the background so Spotlight’s app gallery opens smoothly the first time you use it.")),
            Item(symbol: "cursorarrow.motionlines", tint: .teal, title: String(localized: "Open the island right after launch"),
                 detail: String(localized: "Hover over the notch as soon as NotchIsland starts. You no longer have to wait for Settings to finish loading.")),
            Item(symbol: "keyboard.fill", tint: .gray, title: String(localized: "Fewer delays while typing"),
                 detail: String(localized: "NotchIsland waits for a pause in typing, pointer movement and media key presses before preparing Settings.")),
            Item(symbol: "sparkles", tint: .purple, title: String(localized: "Smooth transitions with blur"),
                 detail: String(localized: "macOS now animates the blur as the island opens and closes, keeping the widgets in step with the edges.")),
        ],
        fixed: [
            Item(symbol: "switch.2", tint: .green, title: String(localized: "Switches show their state immediately"),
                 detail: String(localized: "Enabled switches in Settings now appear in color as soon as the window opens, even before your first click.")),
            Item(symbol: "align.horizontal.left.fill", tint: .gray, title: String(localized: "Sliders line up in Settings"),
                 detail: String(localized: "Slider tracks now start and end at the same positions, with their values aligned on the right.")),
            Item(symbol: "ruler.fill", tint: .orange, title: String(localized: "Less clutter under sliders"),
                 detail: String(localized: "Sliders in Size and widget settings still move in steps, without the dense row of tick marks underneath.")),
            Item(symbol: "bolt.fill", tint: .yellow, title: String(localized: "Battery icon shows power status"),
                 detail: String(localized: "The top bar now matches the macOS battery icon. The lightning bolt stays visible when your Mac is plugged in at its charge limit.")),
        ],
        known: [
            Item(symbol: "escape", tint: .teal, title: String(localized: "Close a shelf preview"),
                 detail: String(localized: "Click Close on the shelf. With Accessibility access, you can also press Esc while the pointer is over the island.")),
            Item(symbol: "scissors", tint: .gray, title: String(localized: "Removed shelf tools"),
                 detail: String(localized: "The shelf menu no longer offers Compress, Convert to JPEG, Convert to PNG or Make Half Size.")),
            Item(symbol: "hand.tap.fill", tint: .cyan, title: String(localized: "Select multiple files"),
                 detail: String(localized: "Command-click individual files or Shift-click to select a range. A plain click now opens a preview.")),
            Item(symbol: "timer", tint: .yellow, title: String(localized: "Extra time for controls"),
                 detail: String(localized: "Moving the pointer over a volume or brightness card gives you three extra seconds to reach the slider.")),
            Item(symbol: "arrow.up.right", tint: .indigo, title: String(localized: "Bounce only affects opening"),
                 detail: String(localized: "Changing Bounce leaves the closing animation unchanged. The slider on the What’s New page is just a preview.")),
            Item(symbol: "speaker.wave.3.fill", tint: .pink, title: String(localized: "macOS volume overlay"),
                 detail: String(localized: "When NotchIsland covers the macOS volume display, it follows the system animation without adding a bounce.")),
        ])
}
