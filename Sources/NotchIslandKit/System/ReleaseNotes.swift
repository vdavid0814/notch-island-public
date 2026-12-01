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
        version: "0.9.2",
        summary: String(localized: "Clear now looks like Control Center, the shelf and Clipboard do much more, and there's a Camera widget."),
        highlights: [
            Highlight(title: String(localized: "Like Control Center"), visual: .orbit(.init(symbol: "drop.fill", tint: .cyan), around: [
                .init(symbol: "wifi", tint: .blue),
                .init(symbol: "speaker.wave.2.fill", tint: .cyan),
                .init(symbol: "moon.fill", tint: .indigo),
            ])),
            Highlight(title: String(localized: "Widgets on glass"), visual: .bubbles([
                .init(symbol: "square.grid.2x2.fill", tint: .blue),
                .init(symbol: "paintpalette.fill", tint: .orange),
                .init(symbol: "drop.halffull", tint: .cyan),
            ])),
            Highlight(title: String(localized: "Out of the notch"), visual: .bubbles([
                .init(symbol: "capsule.fill", tint: .gray),
                .init(symbol: "arrow.down.circle.fill", tint: .teal),
                .init(symbol: "rectangle.expand.vertical", tint: .indigo),
                .init(symbol: "sparkles", tint: .yellow),
            ])),
            Highlight(title: String(localized: "Background blur"), visual: .flow([
                .init(symbol: "photo.fill", tint: .purple),
                .init(symbol: "drop.fill", tint: .cyan),
            ], into: .init(symbol: "slider.horizontal.3", tint: .gray))),
            Highlight(title: String(localized: "Icons follow macOS"), visual: .iconStyles("app.fill", tint: .blue)),
            Highlight(title: String(localized: "Camera widget"), visual: .orbit(.init(symbol: "video.fill", tint: .green), around: [
                .init(symbol: "camera.fill", tint: .gray),
                .init(symbol: "arrow.up.left.and.arrow.down.right", tint: .green),
                .init(symbol: "power", tint: .red),
            ])),
            Highlight(title: String(localized: "Shelf and Clipboard"), visual: .orbit(.init(symbol: "tray.full.fill", tint: .teal), around: [
                .init(symbol: "list.clipboard.fill", tint: .orange),
                .init(symbol: "pin.fill", tint: .red),
                .init(symbol: "photo.fill", tint: .purple),
                .init(symbol: "archivebox.fill", tint: .brown),
            ])),
        ],
        stats: [],
        new: [
            Item(symbol: "drop.fill", tint: .cyan, title: String(localized: "Like Control Center"),
                 detail: String(localized: "The island blurs what's behind it; widgets sit on glass tiles.")),
            Item(symbol: "list.clipboard.fill", tint: .orange, title: String(localized: "Richer Clipboard"),
                 detail: String(localized: "Pictures, files and formatting too. Pin the ones you reuse.")),
            Item(symbol: "tray.full.fill", tint: .teal, title: String(localized: "Shelf takes more"),
                 detail: String(localized: "Links, pictures and text too. Compress, convert, combine PDFs.")),
            Item(symbol: "number.circle.fill", tint: .blue, title: String(localized: "Shelf count"),
                 detail: String(localized: "A tray and a number by the notch while files wait.")),
            Item(symbol: "video.fill", tint: .green, title: String(localized: "Camera widget"),
                 detail: String(localized: "See yourself in a widget. The green button fills the island with it.")),
            Item(symbol: "arrow.down.circle.fill", tint: .teal, title: String(localized: "Out of the notch"),
                 detail: String(localized: "Opening, the content grows out of the notch; closing, it draws back in.")),
            Item(symbol: "slider.horizontal.3", tint: .gray, title: String(localized: "Background blur"),
                 detail: String(localized: "From none to almost solid, in Appearance and a widget's background.")),
            Item(symbol: "paintpalette.fill", tint: .orange, title: String(localized: "Glass in any color"),
                 detail: String(localized: "A widget's color and opacity go into its glass, shine kept.")),
            Item(symbol: "circle.fill", tint: .gray, title: String(localized: "Black by default"),
                 detail: String(localized: "Picking Clear makes Color backgrounds black at 20 %.")),
            Item(symbol: "sun.max.fill", tint: .yellow, title: String(localized: "Light Mode too"),
                 detail: String(localized: "Same glass in both modes. Spotlight and the shelf read black.")),
            Item(symbol: "capsule.fill", tint: .gray, title: String(localized: "Fade for volume"),
                 detail: String(localized: "On Clear, the volume, brightness and AirPods cards keep the Fade look.")),
            Item(symbol: "speaker.wave.2.fill", tint: .cyan, title: String(localized: "New volume card"),
                 detail: String(localized: "Covers macOS's new volume card, over full-screen apps too.")),
            Item(symbol: "app.fill", tint: .blue, title: String(localized: "Icons follow macOS"),
                 detail: String(localized: "App icons change at once when you change the icon style.")),
            Item(symbol: "graduationcap.fill", tint: .purple, title: String(localized: "Tour, in beta"),
                 detail: String(localized: "A step-by-step tour in About. It never starts by itself.")),
            Item(symbol: "eyedropper", tint: .pink, title: String(localized: "Recent colors"),
                 detail: String(localized: "The color mixer keeps your recent colors in one row under the hex code.")),
            manyMore,
        ],
        performance: [
            Item(symbol: "wand.and.rays", tint: .orange, title: String(localized: "macOS draws the opening"),
                 detail: String(localized: "The content growing in and out is drawn by macOS, so no frame is lost.")),
            Item(symbol: "video.fill", tint: .green, title: String(localized: "Camera only when shown"),
                 detail: String(localized: "The camera runs only while its picture is on screen, and stops right after.")),
            Item(symbol: "moon.fill", tint: .indigo, title: String(localized: "Blur only when open"),
                 detail: String(localized: "The background blur works only while the island is open. Closed, it costs nothing.")),
            Item(symbol: "arrow.clockwise", tint: .blue, title: String(localized: "Icons drawn once"),
                 detail: String(localized: "App icons are drawn again only when you change the icon style.")),
        ],
        fixed: [
            Item(symbol: "rectangle.split.3x1.fill", tint: .blue, title: String(localized: "Category bar"),
                 detail: String(localized: "All Widgets' categories could open shifted, with All cut off, until clicked.")),
            Item(symbol: "ellipsis", tint: .gray, title: String(localized: "Fewer dots"),
                 detail: String(localized: "Buttons that just open something lost their “…”.")),
            Item(symbol: "airpods", tint: .gray, title: String(localized: "AirPods card"),
                 detail: String(localized: "In full screen and Split View it closes a little later, with macOS's.")),
            Item(symbol: "speaker.slash.fill", tint: .cyan, title: String(localized: "macOS card hidden"),
                 detail: String(localized: "macOS's volume card no longer shows around or after the island's own.")),
            Item(symbol: "stopwatch.fill", tint: .orange, title: String(localized: "Noise-control card"),
                 detail: String(localized: "Its cover no longer leaves seconds before macOS's card does.")),
            Item(symbol: "arrow.uturn.backward", tint: .teal, title: String(localized: "Reset Size"),
                 detail: String(localized: "Reset Size puts a page back at the size every page shares.")),
            Item(symbol: "rectangle.topthird.inset.filled", tint: .indigo, title: String(localized: "Top Bar fits"),
                 detail: String(localized: "Top Bar's cards no longer slide below the window when a page is taller.")),
            Item(symbol: "graduationcap.fill", tint: .purple, title: String(localized: "No tour pop-up"),
                 detail: String(localized: "The tour no longer starts by itself after an update.")),
        ],
        known: [
            Item(symbol: "bolt.fill", tint: .yellow, title: String(localized: "Blur costs a little"),
                 detail: String(localized: "With Clear open, macOS works about 15 % more to blur behind the island.")),
            Item(symbol: "sun.max.fill", tint: .gray, title: String(localized: "Light Mode is new"),
                 detail: String(localized: "Clear's white Light Mode look is gone; it matches Dark Mode.")),
            Item(symbol: "graduationcap.fill", tint: .purple, title: String(localized: "Tour is a beta"),
                 detail: String(localized: "It may still have rough edges. Your settings come back when it ends.")),
            Item(symbol: "square.fill", tint: .gray, title: String(localized: "Thinner edges"),
                 detail: String(localized: "Widget corners stay, so the glass edge is thinner than Control Center's.")),
            Item(symbol: "gearshape.2.fill", tint: .gray, title: String(localized: "macOS reads low"),
                 detail: String(localized: "The window server and other system parts can't be measured, so macOS reads low.")),
            Item(symbol: "music.note", tint: .pink, title: String(localized: "Music only"),
                 detail: String(localized: "Listen Again offers songs played in Music, not Spotify or videos.")),
            Item(symbol: "magnifyingglass", tint: .gray, title: String(localized: "Not in your library?"),
                 detail: String(localized: "A song you only streamed opens as a search in Music.")),
            Item(symbol: "play.rectangle.fill", tint: .red, title: String(localized: "No full screen"),
                 detail: String(localized: "A new title doesn't appear while a video plays in full screen.")),
            Item(symbol: "display.2", tint: .indigo, title: String(localized: "After waking"),
                 detail: String(localized: "No monitor notice for 15 seconds after the Mac wakes.")),
            Item(symbol: "lock.fill", tint: .gray, title: String(localized: "Folder access"),
                 detail: String(localized: "Without Full Disk Access, your folders and apps' containers aren't measured.")),
            Item(symbol: "trash.fill", tint: .red, title: String(localized: "Empty Trash"),
                 detail: String(localized: "Everything else goes to the Trash first. Emptying it can't be undone.")),
            Item(symbol: "fan.fill", tint: .mint, title: String(localized: "Fan Control"),
                 detail: String(localized: "Only tried on an M5 MacBook Pro. With the fans stopped, the chip gets hot under load.")),
        ])
}
