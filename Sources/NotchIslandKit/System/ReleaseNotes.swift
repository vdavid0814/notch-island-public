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

        /// What a `.widget` tile shows (`WidgetPictureView`).
        enum WidgetPicture: Sendable { case sizes, gallery, titles, textSize, kept, layouts, labels }

        /// What the tile draws. Only from what is true of the version: its numbers measured, its symbols
        /// those of its cards.
        enum Visual: Sendable {
            /// 0.9.3.1's New Track pictures: the island's real photographs, macOS's own controls and icons.
            case track(TrackPicture)
            /// 0.9.4's pictures: the island's opening as Settings shows it, the app's own controls, and the
            /// island's real photographs.
            case island(IslandPicture)
            /// 0.9.5's pictures: the widgets themselves.
            case widget(WidgetPicture)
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

    static let current = ReleaseNotes(
        version: "0.9.5",
        summary: String(localized: "Widgets fit every size, song titles show in full, and you can preview each size before adding."),
        highlights: [
            Highlight(title: String(localized: "Preview every size"), visual: .widget(.gallery),
                      caption: String(localized: "In Settings → Widgets, swipe a card with two fingers, then add the size you see.")),
            Highlight(title: String(localized: "One size slider for text"), visual: .widget(.textSize),
                      caption: String(localized: "Pick a text in Customize and drag Size. The letters always stay inside their box.")),
            Highlight(title: String(localized: "Widgets that fit every size"), visual: .widget(.sizes),
                      caption: String(localized: "Drag a corner and the widget rearranges itself. Larger sizes add graphs, names and more detail.")),
            Highlight(title: String(localized: "New layouts all around"), visual: .widget(.layouts),
                      caption: String(localized: "Battery, Disk Space, calendars and clocks, made for each size.")),
            Highlight(title: String(localized: "Names on every graph"), visual: .widget(.labels),
                      caption: String(localized: "CPU, GPU and RAM stay labeled, even on small widgets.")),
            Highlight(title: String(localized: "Full song titles"), visual: .widget(.titles),
                      caption: String(localized: "Long titles get smaller or take another line instead of being cut off.")),
            Highlight(title: String(localized: "Each size keeps its layout"), visual: .widget(.kept),
                      caption: String(localized: "Arrange each size your way. Resize back and everything is where you left it.")),
        ],
        new: [
            Item(symbol: "rectangle.expand.diagonal", tint: .blue, title: String(localized: "Widgets that fit every size"),
                 detail: String(localized: "Drag a corner in Settings → Widgets. Text, buttons and graphs rearrange to fill the space, from a single row to the largest size.")),
            Item(symbol: "square.grid.2x2.fill", tint: .cyan, title: String(localized: "Preview sizes in the gallery"),
                 detail: String(localized: "Swipe a widget’s card with two fingers, or use its dots and arrows. Add places the widget at the size you see.")),
            Item(symbol: "music.note", tint: .pink, title: String(localized: "Full song titles"),
                 detail: String(localized: "On Now Playing, a long title gets smaller or takes another line. Title and artist now have matching text sizes.")),
            Item(symbol: "rectangle.3.group.fill", tint: .mint, title: String(localized: "Each size keeps its layout"),
                 detail: String(localized: "Move parts around at one size without changing the others. When you return to a size, your arrangement is still there.")),
            Item(symbol: "chart.bar.fill", tint: .green, title: String(localized: "More detail at larger sizes"),
                 detail: String(localized: "Disk Space, Memory and Battery Health add a bar and a second fact. Clock Face adds the time in digits.")),
            Item(symbol: "textformat.size", tint: .purple, title: String(localized: "Simpler text settings"),
                 detail: String(localized: "Each text has one Size and a number of Lines. Choose Shrink to keep long text whole, or Cut to keep its size.")),
            Item(symbol: "text.magnifyingglass", tint: .indigo, title: String(localized: "Test short and long titles"),
                 detail: String(localized: "While you customize Now Playing, see a short title, the current one and a long one side by side.")),
            Item(symbol: "square.dashed", tint: .orange, title: String(localized: "Widgets fit the free space"),
                 detail: String(localized: "Add or drop a widget where space is tight and it takes the largest size that fits there.")),
            Item(symbol: "capsule.fill", tint: .teal, title: String(localized: "Glass buttons on widgets"),
                 detail: String(localized: "Buttons on widgets now use Liquid Glass by default. The main one, such as Play or Start, is tinted.")),
        ],
        fixed: [
            Item(symbol: "chart.xyaxis.line", tint: .green, title: String(localized: "Graph names stay visible"),
                 detail: String(localized: "CPU, GPU and RAM no longer disappear from small graphs. The time labels get shorter first to make room.")),
            Item(symbol: "scissors", tint: .pink, title: String(localized: "Captions show in full"),
                 detail: String(localized: "When space is tight, widgets use shorter wording or smaller letters instead of ending in the middle of a word.")),
            Item(symbol: "align.horizontal.center.fill", tint: .indigo, title: String(localized: "Aligned parts line up exactly"),
                 detail: String(localized: "Parts you center or align in Customize now share the same line. Before, they could be up to a point apart.")),
            Item(symbol: "bolt.fill", tint: .yellow, title: String(localized: "One unit for app energy"),
                 detail: String(localized: "Usage by App shows every app’s energy in the same unit, so you can compare the numbers at a glance.")),
            Item(symbol: "macwindow", tint: .blue, title: String(localized: "Page pop-ups stay in place"),
                 detail: String(localized: "The pop-ups for adding, editing and removing a page no longer drift from their button when Settings scrolls.")),
            Item(symbol: "battery.75percent", tint: .teal, title: String(localized: "Steady battery number"),
                 detail: String(localized: "The battery percentage in the top bar keeps the same digit style when you plug in or unplug your Mac.")),
        ],
        known: [
            Item(symbol: "hand.draw.fill", tint: .orange, title: String(localized: "Your arrangements stay"),
                 detail: String(localized: "Widgets you arranged by hand look the same after the update. Widgets you never customized use the new layouts.")),
            Item(symbol: "arrow.counterclockwise", tint: .blue, title: String(localized: "Try the new layout"),
                 detail: String(localized: "To give a customized widget the new layout, open it in Customize and click Reset Widget. This clears your changes to it.")),
            Item(symbol: "paintpalette.fill", tint: .purple, title: String(localized: "Shared by all sizes"),
                 detail: String(localized: "Colors and fonts apply to every size of a widget. Only positions and sizes of its parts belong to one size.")),
            Item(symbol: "textformat", tint: .teal, title: String(localized: "One size for each text"),
                 detail: String(localized: "One Size setting replaces Largest and Smallest. Sizes you set in earlier versions are converted automatically.")),
            Item(symbol: "play.fill", tint: .pink, title: String(localized: "Now Playing at small sizes"),
                 detail: String(localized: "The smallest sizes show only the title and Play. Make the widget larger for the cover, artist and other buttons.")),
            Item(symbol: "scissors", tint: .gray, title: String(localized: "When titles still get cut"),
                 detail: String(localized: "A text set to Cut keeps its size and ends in “…” when it’s too long. Choose Shrink to see it whole.")),
        ])
}
