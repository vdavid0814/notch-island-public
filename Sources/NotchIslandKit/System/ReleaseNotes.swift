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
        /// What the tile draws. Only from what is true of the version: its numbers measured, its symbols
        /// those of its cards.
        enum Visual: Sendable {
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

    /// The first page's tiles, in the order they are laid out: the left column's two, the wide one over
    /// the title, the two under it, the right column's two (`WhatsNewHighlights`).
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
        version: "0.9.3",
        summary: String(localized: "The island's menus keep up with the pointer, the blur takes a color, and RAM reads true."),
        highlights: [
            Highlight(title: String(localized: "Menus keep up"), visual: .gauge(value: "0.05", unit: "s", fraction: 0.95, tint: .blue,
                                                                               note: String(localized: "was over 1 s"))),
            Highlight(title: String(localized: "Blur in any color"), visual: .orbit(.init(symbol: "paintpalette.fill", tint: .purple), around: [
                .init(symbol: "drop.fill", tint: .cyan),
                .init(symbol: "slider.horizontal.3", tint: .gray),
                .init(symbol: "photo.on.rectangle", tint: .teal),
            ])),
            Highlight(title: String(localized: "Settings shows Clear"), visual: .bubbles([
                .init(symbol: "square.grid.2x2.fill", tint: .blue),
                .init(symbol: "photo.on.rectangle", tint: .teal),
                .init(symbol: "drop.fill", tint: .cyan),
                .init(symbol: "macwindow.on.rectangle", tint: .gray),
            ])),
            Highlight(title: String(localized: "RAM reads true"), visual: .bars([
                .init(label: "0.9.2", value: "10.21 GB", amount: 10.21, tint: .gray),
                .init(label: String(localized: "Monitor"), value: "10.94 GB", amount: 10.94, tint: .gray),
                .init(label: "0.9.3", value: "10.81 GB", amount: 10.81, tint: .orange),
            ])),
            Highlight(title: String(localized: "Swap on the dial"), visual: .bubbles([
                .init(symbol: "memorychip.fill", tint: .orange),
                .init(symbol: "externaldrive.fill", tint: .yellow),
                .init(symbol: "exclamationmark.triangle.fill", tint: .red),
            ])),
            Highlight(title: String(localized: "The island's own menus"), visual: .orbit(.init(symbol: "contextualmenu.and.cursorarrow", tint: .blue), around: [
                .init(symbol: "cursorarrow.motionlines", tint: .blue),
                .init(symbol: "drop.fill", tint: .cyan),
                .init(symbol: "cursorarrow.click", tint: .gray),
            ])),
            Highlight(title: String(localized: "Listen Again in gray"), visual: .bubbles([
                .init(symbol: "music.note", tint: .pink),
                .init(symbol: "capsule.fill", tint: .gray),
            ])),
        ],
        stats: [],
        new: [
            Item(symbol: "contextualmenu.and.cursorarrow", tint: .blue, title: String(localized: "The island's own menus"),
                 detail: String(localized: "Right-click menus on the island are glass and light the row under the pointer at once.")),
            Item(symbol: "paintpalette.fill", tint: .purple, title: String(localized: "Blur in any color"),
                 detail: String(localized: "Background blur takes a color too, in Appearance and a widget's background.")),
            Item(symbol: "photo.on.rectangle", tint: .teal, title: String(localized: "Clear picture follows"),
                 detail: String(localized: "General's Clear picture shows your blur and its color as you change them.")),
            Item(symbol: "square.grid.2x2.fill", tint: .blue, title: String(localized: "Widgets page on glass"),
                 detail: String(localized: "On Clear, Settings ▸ Widgets shows the island as it is: blur and glass tiles.")),
            Item(symbol: "memorychip.fill", tint: .orange, title: String(localized: "Memory pressure colors"),
                 detail: String(localized: "The swap line turns yellow or red as memory runs short, as in Activity Monitor.")),
            Item(symbol: "macwindow.on.rectangle", tint: .gray, title: String(localized: "Whole-screen pictures"),
                 detail: String(localized: "Spotlight's size pictures show the whole screen, so the window's size reads better.")),
        ],
        performance: [],
        fixed: [
            Item(symbol: "cursorarrow.motionlines", tint: .blue, title: String(localized: "Menus keep up"),
                 detail: String(localized: "A menu's highlight no longer trails the pointer by a second or more.")),
            Item(symbol: "memorychip", tint: .orange, title: String(localized: "RAM reads true"),
                 detail: String(localized: "The RAM reading matches Activity Monitor. It was about 0.7 GB low.")),
            Item(symbol: "externaldrive.fill", tint: .yellow, title: String(localized: "Swap stays shown"),
                 detail: String(localized: "Swap no longer goes missing from the RAM dial when memory runs out.")),
            Item(symbol: "music.note", tint: .pink, title: String(localized: "Listen Again in gray"),
                 detail: String(localized: "On Clear, Listen Again is gray glass, not the cover's color.")),
        ],
        known: [
            Item(symbol: "contextualmenu.and.cursorarrow", tint: .gray, title: String(localized: "No Ask Siri row"),
                 detail: String(localized: "The island's menus don't have macOS's own Ask Siri row.")),
            Item(symbol: "keyboard", tint: .gray, title: String(localized: "Keys in menus"),
                 detail: String(localized: "Arrow keys and Return pick in a menu only while Spotlight is open.")),
            Item(symbol: "bolt.fill", tint: .yellow, title: String(localized: "Blur costs a little"),
                 detail: String(localized: "With Clear open, macOS works about 15 % more to blur behind the island.")),
            Item(symbol: "music.note", tint: .pink, title: String(localized: "Music only"),
                 detail: String(localized: "Listen Again offers songs played in Music, not Spotify or videos.")),
        ])
}
