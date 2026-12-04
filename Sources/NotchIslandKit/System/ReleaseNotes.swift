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
        version: "0.9.3.1",
        summary: String(localized: "A larger new-track look with artist and album, no more song shown twice, and darker black blur."),
        highlights: [
            Highlight(title: String(localized: "Track details"), visual: .orbit(.init(symbol: "music.note.list", tint: .pink), around: [
                .init(symbol: "music.mic", tint: .purple),
                .init(symbol: "square.stack.fill", tint: .orange),
                .init(symbol: "paintpalette.fill", tint: .teal),
            ])),
            Highlight(title: String(localized: "Song shown once"), visual: .bubbles([
                .init(symbol: "bell.slash.fill", tint: .orange),
                .init(symbol: "music.note", tint: .pink),
            ])),
            Highlight(title: String(localized: "New Track, your way"), visual: .bubbles([
                .init(symbol: "music.note.list", tint: .pink),
                .init(symbol: "bell.slash.fill", tint: .orange),
                .init(symbol: "safari.fill", tint: .blue),
                .init(symbol: "circle.lefthalf.filled", tint: .gray),
            ])),
            Highlight(title: String(localized: "Browsers optional"), visual: .bubbles([
                .init(symbol: "safari.fill", tint: .blue),
                .init(symbol: "play.rectangle.fill", tint: .red),
            ])),
            Highlight(title: String(localized: "Darker black"), visual: .gauge(value: "60", unit: "%", fraction: 0.6, tint: .gray,
                                                                              note: String(localized: "was 30 %"))),
            Highlight(title: String(localized: "Title in cover color"), visual: .bubbles([
                .init(symbol: "paintpalette.fill", tint: .teal),
                .init(symbol: "music.note", tint: .pink),
            ])),
            Highlight(title: String(localized: "Music's setting kept"), visual: .bubbles([
                .init(symbol: "arrow.uturn.backward", tint: .gray),
                .init(symbol: "gearshape.fill", tint: .gray),
            ])),
        ],
        stats: [],
        new: [
            Item(symbol: "music.note.list", tint: .pink, title: String(localized: "Track details"),
                 detail: String(localized: "New Track has a second, larger look. Pick it beside the first one in Live Activities.")),
            Item(symbol: "music.mic", tint: .purple, title: String(localized: "Artist and album"),
                 detail: String(localized: "Details shows the whole title in the cover's color, with the artist and album under it.")),
            Item(symbol: "bell.slash.fill", tint: .orange, title: String(localized: "Song shown once"),
                 detail: String(localized: "While the island shows new titles, Music's own song pop-up is turned off.")),
            Item(symbol: "arrow.uturn.backward", tint: .gray, title: String(localized: "Music's setting kept"),
                 detail: String(localized: "Turn the switch or the new title off, and Music's pop-up comes back as it was.")),
            Item(symbol: "safari.fill", tint: .blue, title: String(localized: "Browsers optional"),
                 detail: String(localized: "Browser videos too: turn it off and YouTube changes no longer show a title.")),
            Item(symbol: "circle.lefthalf.filled", tint: .gray, title: String(localized: "Darker black blur"),
                 detail: String(localized: "A dark blur color lies stronger on Clear. Black now darkens twice as much.")),
        ],
        performance: [],
        fixed: [],
        known: [
            Item(symbol: "music.note", tint: .pink, title: String(localized: "Music may need a restart"),
                 detail: String(localized: "If Music's pop-up still shows, quit Music and open it again.")),
            Item(symbol: "bell.fill", tint: .green, title: String(localized: "Other players' pop-ups"),
                 detail: String(localized: "Only Music's pop-up is turned off. Spotify's is set in Spotify.")),
            Item(symbol: "contextualmenu.and.cursorarrow", tint: .gray, title: String(localized: "No Ask Siri row"),
                 detail: String(localized: "The island's menus don't have macOS's own Ask Siri row.")),
            Item(symbol: "keyboard", tint: .gray, title: String(localized: "Keys in menus"),
                 detail: String(localized: "Arrow keys and Return pick in a menu only while Spotlight is open.")),
            Item(symbol: "bolt.fill", tint: .yellow, title: String(localized: "Blur costs a little"),
                 detail: String(localized: "With Clear open, macOS works about 15 % more to blur behind the island.")),
            Item(symbol: "music.note.house.fill", tint: .pink, title: String(localized: "Listen Again: Music only"),
                 detail: String(localized: "Listen Again offers songs played in Music, not Spotify or videos.")),
        ])
}
