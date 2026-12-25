import CoreGraphics

/// The user's size preference. Only the expanded panel scales: compact and
/// banner shapes must hug the physical notch whatever the preference says.
nonisolated enum IslandScale: String, Sendable, CaseIterable, Identifiable, Codable {
    case extraSmall
    case small
    case compact
    case standard
    case large

    var id: String { rawValue }

    var factor: CGFloat {
        switch self {
        case .extraSmall: 0.72
        case .small: 0.8
        case .compact: 0.9
        case .standard: 1.0
        case .large: 1.15
        }
    }

    var title: String {
        switch self {
        // Named from the middle out (the user's wish): the stored names stay, so saved choices keep
        // their size — `compact` is shown as Standard, `standard` as Large, `large` as Extra Large.
        case .extraSmall: "Extra Small"
        case .small: "Small"
        case .compact: "Standard"
        case .standard: "Large"
        case .large: "Extra Large"
        }
    }
}

/// Island geometry as a pure function of the notch size and the scale.
///
/// This is the single source of truth for sizes: the views draw with it, the
/// window controller stages frames with it and the pointer monitor hit-tests
/// with it, so the three can never drift apart (legacy recomputed the same
/// geometry in four places).
nonisolated struct IslandLayout: Sendable, Equatable {
    let notch: CGSize
    let scale: IslandScale
    /// The screen the island is on (zero when unknown): Settings takes most of it.
    var screen: CGSize = .zero
    /// Siri's window proportions (Settings ▸ Siri ▸ Window).
    var siri = SiriLayout()
    /// The Now Playing pill's ears, as a part of their usual width (Live Activities ▸ Now Playing).
    var nowPlayingWidth: CGFloat = 1
    /// The new track's title under the notch, as a part of its usual size (Live Activities ▸ New Track).
    var trackTitleSize: CGFloat = 1
    /// The new track in its larger look (`TrackTitleStyle.details`): the whole title in the cover's
    /// colour over the artist and the album, in a taller, wider row.
    var trackTitleDetailed = false
    /// What's New's rows on the topic it shows: its window is as high as they are.
    var whatsNewRows = 2
    /// The open panel's width and board height (Settings ▸ Widgets ▸ Size).
    var panel = PanelLayout()
    /// The shelf shows a file's preview under its files (Space on one): the panel is taller by
    /// `shelfPreviewGap` + `shelfPreviewHeight` on the shelf page.
    var shelfPreview = false
    /// What a coding agent asks, under the notch (`AgentCardMetrics`): as high as it is long.
    var agentCardHeight: CGFloat = 0
    /// What is going on under the open panel's widgets, a row each (`LiveStrip`).
    var liveRows = 0
    /// The MacBook screen's own factor (`DisplayProfile`): 1 on the reference Mac and on any
    /// screen that is not a known MacBook panel.
    var display: CGFloat = 1

    /// The screen is a known MacBook panel: Settings grows with it (see `size(for: .settings)`).
    var settingsFillsLikeReference = false

    /// Everything the open island scales by: the user's size times the screen's.
    var factor: CGFloat { scale.factor * display }

    /// The same island with other panel proportions: a draft the Size editor shows while dragging.
    func replacing(panel: PanelLayout) -> IslandLayout {
        var layout = self
        layout.panel = panel
        return layout
    }

    /// The same island at another ready-made size (Settings ▸ Widgets ▸ Size).
    func replacing(scale: IslandScale) -> IslandLayout {
        IslandLayout(notch: notch, scale: scale, screen: screen, siri: siri, panel: panel, display: display,
                     settingsFillsLikeReference: settingsFillsLikeReference)
    }

    /// The widest the panel may be on this screen, and the tallest.
    var maximumExpandedSize: CGSize {
        let screen = screen == .zero ? Self.fallbackScreen : screen
        return CGSize(width: screen.width - 2 * Self.settingsSideMargin,
                      height: (Self.expandedMaximumScreenShare * screen.height).rounded(.down))
    }

    /// The panel's own size, as the board's cells and the insets round them make it.
    private var panelSize: CGSize {
        // Exactly as large as its cells (`PanelLayout`'s pitch) and the insets round them, rounded
        // so glass edges stay on the pixel grid; within the screen (`maximumExpandedSize`).
        // At the reference gap: another gap changes the cells inside, not the panel.
        let limit = maximumExpandedSize
        let span = CGSize(width: CGFloat(panel.columns) * pitch - Self.referenceGap,
                          height: CGFloat(panel.rows) * pitch - Self.referenceGap)
        let width = (span.width + 2 * Self.boardSideInset).rounded()
        let page = (Self.boardTopInset + span.height + Self.boardBottomInset).rounded()
        return CGSize(width: min(width, limit.width),
                      // The header band stays exactly the notch height.
                      height: notch.height + min(page, limit.height - notch.height))
    }

    /// The strip's line, the gap under it (over it is the page's own bottom inset), and the room round the rows in their tile;
    /// under the tile it is as under the widgets.
    static let liveLine: CGFloat = 1
    static let liveGap: CGFloat = 7
    static let liveInset: CGFloat = 3
    var liveRowHeight: CGFloat { max(34, (40 * factor).rounded()) }
    /// How much taller the panel is for what is going on; its widgets stay as they are.
    var liveStripHeight: CGFloat {
        liveRows == 0 ? 0 : Self.liveLine + Self.liveGap + 2 * Self.liveInset + CGFloat(liveRows) * liveRowHeight + Self.boardBottomInset
    }

    /// Between the shelf's buttons and the preview under them (the page's spacing).
    static let shelfPreviewGap: CGFloat = 8

    /// The shelf's preview (Space on a file): about three fifths of the panel's width high, as much
    /// as the screen leaves under the panel.
    var shelfPreviewHeight: CGFloat {
        let panel = panelSize
        let wanted = (panel.width * 0.6).rounded()
        return max(0, min(wanted, maximumExpandedSize.height - panel.height - Self.shelfPreviewGap))
    }

    // MARK: The board

    /// From the panel's sides to its board: the shoulder and the page's inset (`NotchSplit`'s
    /// `contentInset` with `Metrics.Expanded.horizontalInset`); above it the header and the page's
    /// top inset, under it its bottom inset (`Metrics.Expanded`).
    static let boardSideInset: CGFloat = 18
    static let boardTopInset: CGFloat = 8
    static let boardBottomInset: CGFloat = 8
    /// Beside the notch, on each side, at least this much of the panel: the header's picker and
    /// buttons.
    static let headerEar: CGFloat = 130

    /// The gap the panel's insets are drawn for: a board with another gap is that much smaller or
    /// larger inside the same panel (`boardInset`), so the gap never changes the panel's size.
    static let referenceGap: CGFloat = 8

    /// From one cell to the next at this island's scale: a cell and the gap after it (whole points:
    /// the board is too, and its cells stay square). The panel is so many of these.
    var pitch: CGFloat { ((panel.cell + panel.gap) * factor).rounded() }
    /// A cell's side as drawn: the pitch less the gap.
    var cell: CGFloat { pitch - cellGap }
    /// Between two cells, in points at any scale (as the board draws it: `WidgetBoardGeometry`).
    var cellGap: CGFloat { panel.gap }

    /// The board the panel's cells make (`PanelLayout`): exactly `columns` × `rows` cells.
    var board: CGSize { board(columns: panel.columns, rows: panel.rows) }

    func board(columns: Int, rows: Int) -> CGSize {
        CGSize(width: CGFloat(columns) * pitch - cellGap, height: CGFloat(rows) * pitch - cellGap)
    }

    /// How far the board sits inside the page's area (the panel less its insets) on each side: half
    /// the gap's difference from the reference one — the gap carves the widgets' room out of the
    /// cells, it does not make the panel larger or smaller.
    var boardInset: CGFloat { (cellGap - Self.referenceGap) / 2 }

    /// The columns the panel may have with its cells: enough for the header beside the notch, no
    /// more than the screen takes.
    var columnRange: ClosedRange<Int> {
        let narrowest = notch.width + 2 * Self.headerEar - 2 * Self.boardSideInset + Self.referenceGap
        let widest = maximumExpandedSize.width - 2 * Self.boardSideInset + Self.referenceGap
        let fewest = Int((narrowest / pitch).rounded(.up))
        let most = Int((widest / pitch).rounded(.down))
        return Self.clamped(fewest...max(fewest, most), within: PanelSettings.columnRange)
    }

    /// The rows the panel may have with its cells: no more than the screen takes.
    var rowRange: ClosedRange<Int> {
        let tallest = maximumExpandedSize.height - notch.height - Self.boardTopInset - Self.boardBottomInset + Self.referenceGap
        let most = Int((tallest / pitch).rounded(.down))
        return Self.clamped(1...max(1, most), within: PanelSettings.rowRange)
    }

    private static func clamped(_ range: ClosedRange<Int>, within bounds: ClosedRange<Int>) -> ClosedRange<Int> {
        let lower = bounds.clamp(range.lowerBound), upper = bounds.clamp(range.upperBound)
        return lower...max(lower, upper)
    }

    /// Glass extends this far above the window top, where it is clipped, so its
    /// top edge never shows a rim against the bezel.
    static let overdraw: CGFloat = 24
    /// Transparent slack around the island while animating: room for spring
    /// overshoot and the glass shadow.
    static let stageMargin: CGFloat = 28
    /// Slack kept after settling, so the glass shadow is not clipped.
    static let restingMargin: CGFloat = 10

    /// Banners need room for a symbol, a native slider and a value on one row.
    static let bannerMinimumWidth: CGFloat = 380
    /// The AirPods card (see `size(for: .banner(.airPods))`).
    static let airPodsBannerWidth: CGFloat = 400
    static let airPodsDetailHeight: CGFloat = 112
    /// Over macOS's volume card: its outline exactly (below the menu bar's height, a point, the
    /// card's top offset and its height), so where the fade clears the island's edge is the card's.
    static let coveringDetailHeight: CGFloat = 1 + SystemVolumeCard.Kind.volume.top + SystemVolumeCard.Kind.volume.size.height
    static let coveringBodyWidth: CGFloat = SystemVolumeCard.Kind.volume.size.width
    static let coveringBottomRadius: CGFloat = SystemVolumeCard.Kind.volume.radius
    static let coveringShoulder: CGFloat = 10
    /// The same over macOS's AirPods card, when the island covers it.
    static let airPodsCoveringDetailHeight: CGFloat = 1 + SystemVolumeCard.Kind.airPods.top + SystemVolumeCard.Kind.airPods.size.height

    /// The AirPods card lies on macOS's own (Settings ▸ Live Activities ▸ With macOS's own card).
    static var coversAirPodsCard: Bool { AirPodsSystemCard.current == .cover }
    /// Each ear of the minimal level pill: the symbol on one side, a small slider on the other.
    static let levelPillEar: CGFloat = 92
    /// The detail row a banner adds below the header band.
    static let bannerDetailHeight: CGFloat = 48
    /// The displays notice: a line saying what it is for, and the screens' bar under it.
    static let displayDetailHeight: CGFloat = 78
    static let displaySegmentWidth: CGFloat = 150
    static let displayBarInset: CGFloat = 28
    /// The new track's title: the row it adds under the pill, how much wider than the pill it is
    /// at each side, and the title's size — each times `trackTitleSize`.
    static let trackTitleRowHeight: CGFloat = 30
    static let trackTitleWidening: CGFloat = 36
    static let trackTitleFontSize: CGFloat = 14
    /// From the title's row to the island's sides, past the round lower corners.
    static let trackTitleSideInset: CGFloat = 16

    /// The larger look's two lines: its row, its widening at each side and the two lines' sizes.
    static let trackDetailRowHeight: CGFloat = 52
    static let trackDetailWidening: CGFloat = 64
    static let trackDetailFontSize: CGFloat = 15
    static let trackDetailSubtitleFontSize: CGFloat = 12.5

    /// The title's row and font at the size in use.
    var trackTitleRow: CGFloat {
        ((trackTitleDetailed ? Self.trackDetailRowHeight : Self.trackTitleRowHeight) * trackTitleSize).rounded()
    }
    var trackTitleFont: CGFloat {
        ((trackTitleDetailed ? Self.trackDetailFontSize : Self.trackTitleFontSize) * trackTitleSize * 2).rounded() / 2
    }
    /// The larger look's artist and album line.
    var trackSubtitleFont: CGFloat { (Self.trackDetailSubtitleFontSize * trackTitleSize * 2).rounded() / 2 }
    /// The larger look's lines, each a little taller than its letters.
    var trackTitleLine: CGFloat { (trackTitleFont * 1.4).rounded() }
    var trackSubtitleLine: CGFloat { (trackSubtitleFont * 1.4).rounded() }
    var trackTitleWidening: CGFloat {
        (trackTitleDetailed ? Self.trackDetailWidening : Self.trackTitleWidening) * trackTitleSize
    }
    /// The open panel is no taller than this share of the screen (and no wider than Settings may
    /// be): past it, its cells are drawn smaller to fit.
    static let expandedMaximumScreenShare: CGFloat = 0.62
    /// The assistant below its header band: the search field, a list of hits and actions, or an
    /// answer. As wide as the expanded panel, so from the header's Siri button it grows downward.
    static let assistantPageHeight: CGFloat = 280
    /// How much wider than the panel the camera's island grows (`ExpandedPage.camera`).
    static let cameraGrowth: CGFloat = 1.3
    static let settingsSideMargin: CGFloat = 50
    static let settingsBottomMargin: CGFloat = 64
    static let settingsMaximum = CGSize(width: 1180, height: 740)
    static let settingsMinimum = CGSize(width: 820, height: 520)
    /// The screen Settings was designed on (the reference Mac, 13.6-inch Air at 1280 × 832).
    static let referenceScreen = CGSize(width: 1280, height: 832)
    /// Standing in for the screen before one is known (a 14-inch MacBook's default resolution).
    static let fallbackScreen = CGSize(width: 1512, height: 982)
    /// The app gallery (Applications ⌘1): wider than the list, for nine columns of apps.
    static let assistantGalleryWidth: CGFloat = 820
    /// One app in the gallery (`GalleryCell`: 6 + 48-pt icon + 4 + caption line + 6) and the space
    /// between rows: the gallery is exactly the user's number of rows tall, never a cut-off row.
    static let galleryCellHeight: CGFloat = 77
    /// The gallery as a list: the system's Apps list's width (measured from its window, ~560 pt).
    static let galleryListWidth: CGFloat = 560
    static let galleryRowSpacing: CGFloat = 4
    /// What's New's width against Settings'.
    static let whatsNewWidthShare: CGFloat = 0.8
    /// Its height beside the notch and the cards: the bar over them and the insets.
    static let whatsNewAround: CGFloat = 50

    /// The gallery page for `rows` rows: the field above them, the insets around.
    static func galleryPageHeight(rows: Int, icon: CGFloat = SiriGalleryIconSize.medium.points) -> CGFloat {
        let rows = CGFloat(max(1, rows))
        return assistantTopInset * 2 + assistantFieldHeight + Metrics.Expanded.pageBottomInset
            + rows * galleryCellHeight(icon: icon) + (rows - 1) * galleryRowSpacing
    }

    /// A cell for icons of `icon` points: the icon with the cell's insets and caption around it
    /// (77 for the 48-pt icons the gallery had before their size could be set).
    static func galleryCellHeight(icon: CGFloat) -> CGFloat { galleryCellHeight - 48 + icon }

    /// A column for icons of `icon` points: as much wider as the icon is (91 pt for 48-pt icons).
    static func galleryColumnWidth(icon: CGFloat) -> CGFloat { assistantGalleryWidth / 9 - 48 + icon }
    /// The assistant's field and rows (`AssistantView`), which are not scaled.
    static let assistantFieldHeight: CGFloat = 40
    static let assistantRowHeight: CGFloat = 32
    static let assistantRowSpacing: CGFloat = 2
    /// Above the field (`Metrics.Spacing.medium`), between it and the rows (the same), and below
    /// the last thing showing: a little less than the panel's bottom inset, so the field alone
    /// reads as one bar.
    static let assistantTopInset: CGFloat = 8
    static let assistantBottomInset: CGFloat = 12
    /// Only the field.
    static var assistantFieldPageHeight: CGFloat { assistantTopInset + assistantFieldHeight + assistantBottomInset }
    /// The field and the three suggestions under it.
    static var assistantSuggestionsPageHeight: CGFloat { assistantRowsPageHeight(3) }

    /// The quick picks' boxes (`QuickPicks`): 2 pt from the field above them and from the panel's
    /// sides and bottom, their corners concentric with the panel's. The icon and caption centred
    /// in them, so the icon is as far under the field as the caption is above the bottom.
    static let assistantPicksGap: CGFloat = 2
    static let assistantPicksHeight: CGFloat = 84
    static var assistantPicksPageHeight: CGFloat {
        assistantTopInset + assistantFieldHeight + assistantPicksGap + assistantPicksHeight + assistantPicksGap
    }

    /// Between a query's last row and the tiles under it (`AssistantRoom.search`).
    static let assistantTilesGap: CGFloat = 4

    /// A query's rows above its tiles (`AssistantRoom.search`): as tall as `count` rows, at most the
    /// list's room under the field (past that they scroll).
    func assistantSearchRowsHeight(_ count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        let rows = CGFloat(count)
        let list = max((Self.assistantPageHeight * factor * CGFloat(siri.listRows) / 7).rounded(),
                       Self.assistantSuggestionsPageHeight)
        return min(rows * Self.assistantRowHeight + (rows - 1) * Self.assistantRowSpacing,
                   list - Self.assistantFieldPageHeight - Self.assistantTopInset)
    }

    /// The most an answer takes under the field: more than a list (pictures, cards), never past
    /// half the screen; past it, it scrolls.
    func assistantAnswerMaximum(list: CGFloat, screen: CGSize) -> CGFloat {
        let fieldPart = Self.assistantTopInset * 2 + Self.assistantFieldHeight + Metrics.Expanded.pageBottomInset
        return max(list - fieldPart, min(screen.height * 0.55 - notch.height - fieldPart, 520))
    }

    /// The field and `count` rows under it.
    static func assistantRowsPageHeight(_ count: Int) -> CGFloat {
        let rows = CGFloat(max(count, 1))
        return assistantFieldPageHeight + assistantTopInset + rows * assistantRowHeight + (rows - 1) * assistantRowSpacing
    }

    /// How far a list row's selection capsule sits in from the panel's side and bottom: this far in,
    /// its ends are concentric with the panel's lower corners (a 32-pt row rounds 16 pt at most, the
    /// panel 30 pt at the standard size, so 14 pt); never nearer than the page's own inset.
    var assistantRowInset: CGFloat {
        max(Metrics.Expanded.horizontalInset, bottomRadius(for: .assistant(.list)) - Self.assistantRowHeight / 2)
    }

    /// A gallery cell's selection plate: concentric with the panel's lower corners from the page's
    /// inset, where the last row's cells sit.
    var assistantGalleryPlateRadius: CGFloat {
        bottomRadius(for: .assistant(.gallery)) - Metrics.Expanded.pageBottomInset
    }

    /// Each ear of the recording pill: room for the time ("12:34") at a small size beside the notch.
    var recordingEar: CGFloat { ear + 16 }
    /// Each ear of the update pill: "update / available" on two small lines.
    var updateEar: CGFloat { ear + 34 }
    /// The recording card under the notch (`RecordingCard`): the time and Stop on one row.
    /// The update card (`UpdateCard`) takes the same height.
    static let recordingCardDetailHeight: CGFloat = 58
    static let recordingCardMinimumWidth: CGFloat = 320
    /// The update card: its title, ✕ and Update on one row (wider than its two-line pill).
    static let updateCardMinimumWidth: CGFloat = 380
    /// An event's notice and a call's card, one like the other (`MeetingRow`): its title, ✕ and Join on one row.
    static let meetingWidth: CGFloat = 420

    /// Width of each ear beside the notch in compact and banner: as narrow as the
    /// glyph allows — the compact shoulder (6), the glyph's outer inset (4), the
    /// glyph itself (notch height − 2 × 4) and the clearance from the notch (4).
    var ear: CGFloat { notch.height + 6 }

    /// Visible island size, without the overdraw.
    func size(for p: IslandPresentation) -> CGSize {
        switch p {
        case .idle:
            return notch
        case .compact(.recording), .compact(.meeting):
            return CGSize(width: notch.width + 2 * recordingEar, height: notch.height)
        case .compact(.update):
            return CGSize(width: notch.width + 2 * updateEar, height: notch.height)
        case .compact(.nowPlaying):
            // The cover and the bars keep their size: wider, they move out with the ears' ends.
            return CGSize(width: notch.width + 2 * (ear * nowPlayingWidth).rounded(), height: notch.height)
        case .compact(.lyrics):
            return lyricsSize
        case .compact:
            // Never taller than the notch: a taller pill reads as a window stuck to the screen.
            return CGSize(width: notch.width + 2 * ear, height: notch.height)
        case .banner(.levelCovering):
            // macOS's volume card (293 × 64 pt, 11 pt below the menu bar's height, measured from its
            // image): its body is exactly the card, with the shoulders beside it (asked for: the
            // card's shape, lying over it, edge on edge).
            return CGSize(width: Self.coveringBodyWidth + 2 * Self.coveringShoulder,
                          height: notch.height + Self.coveringDetailHeight)
        case .banner(.airPods) where Self.coversAirPodsCard:
            return CGSize(width: SystemVolumeCard.Kind.airPods.size.width + 2 * Self.coveringShoulder,
                          height: notch.height + Self.airPodsCoveringDetailHeight)
        case .banner(.airPods):
            // Large enough to lie over macOS's own AirPods card (about 300 × 60 pt under the
            // notch, in a 352 × 148 window with its shadow), which the island covers.
            return CGSize(width: max(notch.width + 2 * ear, Self.airPodsBannerWidth),
                          height: notch.height + Self.airPodsDetailHeight)
        case .banner(.displays(let count)):
            // The screens' bar, centred under the notch: each segment a symbol and a short name.
            let bar = CGFloat(max(count, 2)) * Self.displaySegmentWidth + 2 * Self.displayBarInset
            let widest = screen == .zero ? CGFloat.greatestFiniteMagnitude : screen.width - 2 * Self.settingsSideMargin
            return CGSize(width: min(max(notch.width + 2 * ear, Self.bannerMinimumWidth, bar.rounded()), widest),
                          height: notch.height + Self.displayDetailHeight)
        case .banner(.trackTitle):
            // The Now Playing pill, a little lower and wider: its title in one row under it.
            let pill = size(for: .compact(.nowPlaying))
            let widest = screen == .zero ? CGFloat.greatestFiniteMagnitude : screen.width - 2 * Self.settingsSideMargin
            return CGSize(width: min((pill.width + 2 * trackTitleWidening).rounded(), widest),
                          height: notch.height + trackTitleRow)
        case .banner(.meeting), .expanded(.meeting):
            return CGSize(width: max(notch.width + 2 * recordingEar, Self.meetingWidth),
                          height: notch.height + Self.recordingCardDetailHeight)
        case .banner(.agentRequest), .expanded(.agent):
            return CGSize(width: max(notch.width + 2 * recordingEar, AgentCardMetrics.width), height: notch.height + agentCardHeight)
        case .banner(.agentNotice):
            return CGSize(width: max(notch.width + 2 * recordingEar, Self.meetingWidth), height: notch.height + Self.recordingCardDetailHeight)
        case .banner(.levelPill):
            // Pill height; the trailing ear holds a small slider, so both ears are that wide.
            return CGSize(width: notch.width + 2 * Self.levelPillEar, height: notch.height)
        case .banner:
            return CGSize(
                width: max(notch.width + 2 * ear, Self.bannerMinimumWidth),
                height: notch.height + Self.bannerDetailHeight
            )
        case .expanded(.recording):
            return CGSize(width: max(notch.width + 2 * recordingEar, Self.recordingCardMinimumWidth),
                          height: notch.height + Self.recordingCardDetailHeight)
        case .expanded(.update):
            return CGSize(width: max(notch.width + 2 * updateEar, Self.updateCardMinimumWidth),
                          height: notch.height + Self.recordingCardDetailHeight)
        case .expanded(.camera):
            // The camera's picture filling the island: larger than the panel it grew from, in the
            // camera's 16:9, within the screen as Settings is.
            let screen = screen == .zero ? Self.fallbackScreen : screen
            let panel = size(for: .expanded(.home))
            let width = min((panel.width * Self.cameraGrowth).rounded(), screen.width - 2 * Self.settingsSideMargin)
            let height = min((width * 9 / 16).rounded(), screen.height - Self.settingsBottomMargin)
            return CGSize(width: width, height: max(height, panel.height))
        case .expanded(.cameraFull):
            // Almost the whole screen: a margin round it as wide as the window's stage margin, so
            // the window is exactly the screen's width while it grows.
            let screen = screen == .zero ? Self.fallbackScreen : screen
            return CGSize(width: screen.width - 2 * Self.stageMargin, height: screen.height - Self.stageMargin)
        case .expanded(.appInfo):
            // How it works and what it costs: a display as large as Settings.
            return size(for: .settings)
        case .expanded(.whatsNew):
            // In the look of How NotchIsland Works, narrower than Settings and as high as its rows.
            return CGSize(width: (size(for: .settings).width * Self.whatsNewWidthShare).rounded(),
                          height: (notch.height + Self.whatsNewAround + ReleaseNotes.cardsHeight(rows: whatsNewRows)).rounded())
        case .expanded(.shelf) where shelfPreview:
            let panel = panelSize
            return CGSize(width: panel.width, height: panel.height + Self.shelfPreviewGap + shelfPreviewHeight + liveStripHeight)
        case .expanded:
            let panel = panelSize
            return CGSize(width: panel.width, height: panel.height + liveStripHeight)
        case .settings:
            // On a known MacBook (`DisplayProfile`) Settings takes the share of the screen it takes
            // on the reference Mac (1180 × 740 of 1280 × 832): the same size on the screen, with
            // more room for the pages. Elsewhere at most `settingsMaximum`, as before.
            let screen = screen == .zero ? Self.fallbackScreen : screen
            let maximum = settingsFillsLikeReference
                ? CGSize(width: Self.settingsMaximum.width * max(1, screen.width / Self.referenceScreen.width),
                         height: Self.settingsMaximum.height * max(1, screen.height / Self.referenceScreen.height))
                : Self.settingsMaximum
            let width = min(max(screen.width - 2 * Self.settingsSideMargin, Self.settingsMinimum.width), maximum.width)
            let page = min(max(screen.height - notch.height - Self.settingsBottomMargin, Self.settingsMinimum.height),
                           maximum.height)
            return CGSize(width: width.rounded(), height: notch.height + page.rounded())
        case .assistant(let room):
            let f = factor
            let screen = screen == .zero ? Self.fallbackScreen : screen
            // The user's rows and columns scale the defaults (7 list rows, a 9 × 4 gallery).
            let list = (Self.assistantPageHeight * f * CGFloat(siri.listRows) / 7).rounded()
            let page: CGFloat = switch room {
            case .field: Self.assistantFieldPageHeight
            case .picks: Self.assistantPicksPageHeight
            // The last row as far above the bottom as the rows are in from the side
            // (`assistantRowInset`), instead of the field's bottom inset.
            case .rows(let count): min(Self.assistantRowsPageHeight(count) - Self.assistantBottomInset + assistantRowInset,
                                       max(list, Self.assistantSuggestionsPageHeight))
            case .list: max(list, Self.assistantSuggestionsPageHeight)
            // The rows, then the tiles 2 pt from the panel's sides and bottom, as the quick picks are
            // (right under the field when there are no rows).
            case .answer(let height):
                Self.assistantTopInset * 2 + Self.assistantFieldHeight + Metrics.Expanded.pageBottomInset
                    + min(CGFloat(height > 0 ? height : 72), assistantAnswerMaximum(list: max(list, Self.assistantSuggestionsPageHeight), screen: screen))
            case .search(let count):
                Self.assistantTopInset + Self.assistantFieldHeight
                    + (count > 0 ? Self.assistantTopInset + assistantSearchRowsHeight(count) + Self.assistantTilesGap : Self.assistantPicksGap)
                    + Self.assistantPicksHeight + Self.assistantPicksGap
            case .gallery: Self.galleryPageHeight(rows: siri.galleryRows, icon: siri.galleryIcon)
            case .galleryRows(let count): Self.galleryPageHeight(rows: min(count, siri.galleryRows), icon: siri.galleryIcon)
            }
            // The panel's width times Siri's own factor, so Siri grows out of the header as wide.
            let panel = (size(for: .expanded(.home)).width * siri.widthFactor).rounded()
            let gallery = (Self.galleryColumnWidth(icon: siri.galleryIcon) * f * CGFloat(siri.galleryColumns)).rounded()
            // The list: as narrow as the system's Apps list, whatever the grid's columns.
            if room.isGallery, siri.galleryIsList {
                return CGSize(width: min((Self.galleryListWidth * f).rounded(), screen.width - 2 * Self.settingsSideMargin),
                              height: notch.height + page)
            }
            return CGSize(
                width: min(room.isGallery ? max(panel, gallery) : panel, screen.width - 2 * Self.settingsSideMargin),
                height: notch.height + page
            )
        }
    }

    /// The island's outline in a presentation: its size and radii.
    func outline(for p: IslandPresentation) -> IslandOutline {
        IslandOutline(size: size(for: p), bottomRadius: bottomRadius(for: p), shoulderRadius: shoulderRadius(for: p),
                      shoulderDrop: Self.liesOnSystemCard(p) ? notch.height : 0)
    }

    /// Lies on macOS's own card, in its outline.
    static func liesOnSystemCard(_ p: IslandPresentation) -> Bool {
        switch p {
        case .banner(.levelCovering(.volume)): true
        case .banner(.airPods): coversAirPodsCard
        default: false
        }
    }

    func bottomRadius(for p: IslandPresentation) -> CGFloat {
        switch p {
        case .idle: min(8, notch.height / 2)
        case .compact(.lyrics): (min(notch.height, lyricsRow) * 0.7).rounded()
        case .compact, .banner(.levelPill): notch.height / 2
        // A little rounder than macOS's volume card under it.
        case .banner(.levelCovering): Self.coveringBottomRadius
        case .banner(.airPods) where Self.coversAirPodsCard: SystemVolumeCard.Kind.airPods.radius
        // Round as the pill's ends, scaled with its title.
        case .banner(.trackTitle): (min(notch.height, trackTitleRow) * 0.7).rounded()
        case .banner, .expanded(.recording), .expanded(.update), .expanded(.meeting), .expanded(.agent): 24
        // The widgets' corners (`WidgetMetrics.cornerRadius`) and the page's inset under them, so
        // the board's bottom corners are concentric with the panel's and as round as every widget's.
        case .expanded, .assistant, .settings: 28 * factor
        }
    }

    /// Radius of the concave fillet where the island meets the top bezel.
    func shoulderRadius(for p: IslandPresentation) -> CGFloat {
        switch p {
        case .idle: 0
        // As with a new track's title, which it changes with in place.
        case .compact(.lyrics): 8
        case .compact, .banner(.levelPill): 6
        case .banner(.levelCovering): Self.coveringShoulder
        case .banner(.airPods) where Self.coversAirPodsCard: Self.coveringShoulder
        case .banner, .expanded(.recording), .expanded(.update): 8
        case .expanded, .assistant, .settings: 10
        }
    }

    /// Island rect in window-local AppKit coordinates (bottom-left origin) for a
    /// window of `stageSize`: centred horizontally, flush with the top.
    func islandRect(for p: IslandPresentation, inStage stageSize: CGSize) -> CGRect {
        let size = size(for: p)
        return CGRect(
            x: (stageSize.width - size.width) / 2,
            y: stageSize.height - size.height,
            width: size.width,
            height: size.height
        )
    }
}
