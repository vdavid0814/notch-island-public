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

        /// What an `.activity` tile shows (`ActivityPictureView`).
        enum ActivityPicture: Sendable, CaseIterable { case join, lyrics, agent, lockScreen, live, icon, nowPlaying }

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
            /// 0.9.6's pictures: the notch's new activities, photographed or drawn by the app's own views.
            case activity(ActivityPicture)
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
        version: "0.9.6",
        summary: String(localized: "Join calls, follow lyrics and answer coding agents, all from the notch."),
        highlights: [
            Highlight(title: String(localized: "Sing along with lyrics"), visual: .activity(.lyrics),
                      caption: String(localized: "Turn on lyrics to see each line as it’s sung, on a widget or under the notch.")),
            Highlight(title: String(localized: "Music on the Lock Screen"), visual: .activity(.lockScreen),
                      caption: String(localized: "Point at the cover to play, pause or skip without unlocking. Off until you turn it on.")),
            Highlight(title: String(localized: "Join calls from the notch"), visual: .activity(.join),
                      caption: String(localized: "Shortly before an event, the notch shows its title and the time left. If it’s a call, click Join.")),
            Highlight(title: String(localized: "A new app icon"), visual: .activity(.icon),
                      caption: String(localized: "It follows your light, dark, clear or tinted icon style.")),
            Highlight(title: String(localized: "Lyrics beside your music"), visual: .activity(.nowPlaying),
                      caption: String(localized: "Turn on Lyrics in a wide Now Playing widget’s settings.")),
            Highlight(title: String(localized: "Answer coding agents"), visual: .activity(.agent),
                      caption: String(localized: "Read what Claude Code or Codex wants to do, then click Allow or Deny.")),
            Highlight(title: String(localized: "See what’s going on"), visual: .activity(.live),
                      caption: String(localized: "Recordings, calls, updates and agents get a row and a button under your widgets.")),
        ],
        new: [
            Item(symbol: "video.fill", tint: .green, title: String(localized: "Join calls"),
                 detail: String(localized: "A few minutes before an event, see its title and the time left. Zoom, Meet, Teams and other calls get a Join button.")),
            Item(symbol: "calendar", tint: .blue, title: String(localized: "Up Next widget"),
                 detail: String(localized: "See your coming events with their times and calendar colors. Click one to open it in Calendar, or join its call.")),
            Item(symbol: "calendar.badge.checkmark", tint: .cyan, title: String(localized: "Your calendars"),
                 detail: String(localized: "Pick which calendars count, how early the notice comes, and whether to show only events held in a call.")),
            Item(symbol: "quote.bubble.fill", tint: .pink, title: String(localized: "Live lyrics"),
                 detail: String(localized: "While a song plays, the line being sung appears under the closed notch. Turn it on in Settings → Live Activities.")),
            Item(symbol: "music.note.list", tint: .purple, title: String(localized: "Lyrics widget"),
                 detail: String(localized: "Scroll through all the words, or click a line to play from there. It returns to the line being sung after 5 seconds.")),
            Item(symbol: "music.note", tint: .orange, title: String(localized: "Words and music"),
                 detail: String(localized: "Now Playing can show lyrics from 8 × 2 on. Double-click the song’s title to hide them or bring them back.")),
            Item(symbol: "hand.raised.fill", tint: .orange, title: String(localized: "Allow or Deny"),
                 detail: String(localized: "Claude Code’s and Codex’s permission requests come to the notch in full. Only your click allows anything.")),
            Item(symbol: "apple.terminal.fill", tint: .indigo, title: String(localized: "Agents at work"),
                 detail: String(localized: "A small terminal beside the notch shows that an agent is working. A notice tells you when it’s done.")),
            Item(symbol: "macwindow.badge.plus", tint: .yellow, title: String(localized: "Hidden questions"),
                 detail: String(localized: "When an app asks something in a window behind others, the notch tells you and takes you there.")),
            Item(symbol: "lock.fill", tint: .teal, title: String(localized: "On the Lock Screen"),
                 detail: String(localized: "Choose what to show while your Mac is locked: the song and its controls, a timer, or the battery while charging.")),
            Item(symbol: "list.bullet.rectangle.fill", tint: .red, title: String(localized: "What’s going on"),
                 detail: String(localized: "Open the island to stop a recording, join a call, install an update or go to an agent, right under your widgets.")),
            Item(symbol: "app.fill", tint: .blue, title: String(localized: "New app icon"),
                 detail: String(localized: "NotchIsland has a new icon with light, dark, clear and tinted versions. It changes with your macOS icon style.")),
        ],
        performance: [
            Item(symbol: "menubar.rectangle", tint: .blue, title: String(localized: "Lighter openings"),
                 detail: String(localized: "Opening Siri or Settings no longer makes the whole app update for its menu bar icon.")),
            Item(symbol: "cursorarrow.rays", tint: .purple, title: String(localized: "Ready at any delay"),
                 detail: String(localized: "The island now prepares while you hover at every delay you can set, including the shortest one.")),
            Item(symbol: "hand.draw.fill", tint: .cyan, title: String(localized: "Lighter page turns"),
                 detail: String(localized: "Turning pages with two fingers takes less work, because everything on a page now moves as one.")),
            Item(symbol: "bolt.fill", tint: .green, title: String(localized: "Nothing moves unseen"),
                 detail: String(localized: "The closed island no longer animates its hidden widgets, for example while the charging card is showing.")),
        ],
        fixed: [
            Item(symbol: "hand.tap.fill", tint: .blue, title: String(localized: "One click, one tap"),
                 detail: String(localized: "Clicks and slider presses are felt once on the trackpad. They used to be felt twice.")),
            Item(symbol: "timer", tint: .pink, title: String(localized: "Exact place in the song"),
                 detail: String(localized: "With some players the time was up to a second ahead. The progress bar and its times now move together.")),
            Item(symbol: "switch.2", tint: .green, title: String(localized: "Switches stay put"),
                 detail: String(localized: "Bluetooth and other switches no longer jump back for a moment after you click them.")),
            Item(symbol: "cursorarrow", tint: .purple, title: String(localized: "No surprise closing"),
                 detail: String(localized: "The island no longer closes when it gets smaller under your pointer.")),
            Item(symbol: "arrow.counterclockwise", tint: .orange, title: String(localized: "Newer settings are kept"),
                 detail: String(localized: "If you return to 0.9.6 from a later version, it keeps the pages, widgets and styles it doesn’t know.")),
            Item(symbol: "rectangle.on.rectangle", tint: .teal, title: String(localized: "Anchored windows recover"),
                 detail: String(localized: "If macOS stops the live view of an anchored window, it starts again by itself.")),
        ],
        known: [
            Item(symbol: "switch.2", tint: .orange, title: String(localized: "Off until you want them"),
                 detail: String(localized: "Lyrics, the Lock Screen and Permission Requests are off. Turn them on in Settings → Live Activities.")),
            Item(symbol: "calendar", tint: .blue, title: String(localized: "Calendar access"),
                 detail: String(localized: "Event notices need access to your calendars. Your events are read only on your Mac.")),
            Item(symbol: "network", tint: .purple, title: String(localized: "Where lyrics come from"),
                 detail: String(localized: "To find lyrics, each song’s title, artist and length are sent to lrclib.net. Music in browsers has its own switch.")),
            Item(symbol: "lock.open.fill", tint: .teal, title: String(localized: "Visible while locked"),
                 detail: String(localized: "Anyone at your Mac can see what you show on the Lock Screen and use the song’s controls.")),
            Item(symbol: "apple.terminal.fill", tint: .indigo, title: String(localized: "Agents’ settings"),
                 detail: String(localized: "Permission Requests adds hooks to Claude Code’s or Codex’s settings. Turning it off removes them. Codex asks you to trust them once.")),
            Item(symbol: "hand.draw.fill", tint: .cyan, title: String(localized: "Swiping over lyrics"),
                 detail: String(localized: "With the pointer over the words, a sideways swipe doesn’t turn the page. Swipe anywhere else on the island.")),
        ])
}
