import AppKit
import SwiftUI

// Settings ▸ Spotlight's Window and App Gallery: each with a picture of what the setting gives. A
// slider has no steps to photograph, so the picture is laid out live, by `IslandLayout` at the very
// size Spotlight will take, with Spotlight's own field, rows, tiles and cells, and scaled down over
// the preview wallpaper. It shows what Spotlight shows today (Dec 14): a query's rows with the three
// tiles under them, and the gallery with its Recent row, or as the list.

/// Window: its width (a slider, in place of three named sizes) and its list's height.
struct SpotlightWindowSection: View {
    @Binding var settings: SiriSettings
    /// While the slider is dragged: the width it shows, written when let go.
    @State private var widthDraft: Double?

    var body: some View {
        Section("Window") {
            var shown = settings
            let _ = shown.widthFactor = widthDraft ?? settings.widthFactor
            SettingPictureRow { SpotlightPicture(settings: shown, kind: .search) }
            LabeledContent {
                ValueSlider(value: settings.widthFactor, range: SiriSettings.widthFactorRange, step: 0.01,
                            format: { "\(Int(($0 * 100).rounded())) %" }, draft: $widthDraft) { settings.widthFactor = $0 }
            } label: {
                InfoLabel("Width", "How wide Spotlight's window grows out of the notch, against the panel's width. The island's own size (General) scales it too.")
            }
            RowsStepper(title: "List height", detail: "How many results — and how much of an answer — show before the list scrolls.",
                        value: $settings.listRows, range: SiriSettings.listRowsRange, unit: "rows")
        }
    }
}

/// App Gallery: the order, the icons' size (a slider, in place of four named sizes) and how many.
struct SpotlightGallerySection: View {
    @Binding var settings: SiriSettings
    @State private var iconDraft: Double?

    var body: some View {
        Section("App Gallery") {
            var shown = settings
            let _ = shown.galleryIcon = iconDraft ?? settings.galleryIcon
            SettingPictureRow { SpotlightPicture(settings: shown, kind: .gallery) }
            Picker(selection: $settings.galleryLayout) {
                ForEach(SiriGalleryLayout.allCases) { Text($0.title).tag($0) }
            } label: {
                InfoLabel("View as", "A grid of icons, or a list: categories on top, the apps you used last in a row, then every app with its name. Also in Spotlight's … menu.")
            }
            .choiceBar()
            Picker(selection: $settings.gallerySort) {
                ForEach(SiriGallerySort.allCases) { Text($0.title).tag($0) }
            } label: {
                InfoLabel("Order", "The apps in the gallery (⌘1): with the ones you used last in a row on top, or only alphabetically.")
            }
            .choiceBar()
            LabeledContent {
                ValueSlider(value: settings.galleryIcon, range: SiriSettings.galleryIconRange, step: 1,
                            format: { "\(Int($0)) pt" }, draft: $iconDraft) { settings.galleryIcon = $0 }
            } label: {
                InfoLabel("Icon size", "How large the apps are in the gallery (⌘1). Its window grows with them, so the same number of apps fits in a row.")
            }
            RowsStepper(title: "Columns", detail: "Apps in a row. The gallery's window widens with them.",
                        value: $settings.galleryColumns, range: SiriSettings.galleryColumnsRange, unit: "apps")
            RowsStepper(title: "Rows", detail: "Rows of apps shown before the gallery scrolls: the gallery's height.",
                        value: $settings.galleryRows, range: SiriSettings.galleryRowsRange, unit: "rows")
        }
    }
}

/// The notch screen with Spotlight open at these settings, as large as it will really be on it.
private struct SpotlightPicture: View {
    let settings: SiriSettings
    let kind: SpotlightPictureKind

    @Environment(AppModel.self) private var model
    @AppStorage(DesktopBackdropStyle.key) private var backdrop: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle
    /// Siri AI answers on this Mac: read off the main thread (it loads the model catalogue), not
    /// taken from Spotlight, which knows only after its first opening.
    @State private var intelligence = false
    @State private var apps = SpotlightPictureApps.shared()

    /// The picture's width; its height follows the screen's.
    private static let width: CGFloat = 520

    var body: some View {
        var layout = model.layout
        let _ = layout.siri = settings.layout
        let screen = layout.screen == .zero ? IslandLayout.fallbackScreen : layout.screen
        let k = Self.width / screen.width
        let tiles = SpotlightPictureApps.tiles(settings, intelligence: intelligence)
        let hits = apps.found.queryHits.prefix(settings.listRows)
        // Its size does not wait for the apps: a full list until they are read.
        let rows = apps.isRead ? hits.count : settings.listRows
        // The island's room as Spotlight takes it: the query's rows (up to the list's), or the gallery.
        let room: AssistantRoom = kind == .gallery ? .gallery : .search(rows)
        let presentation = IslandPresentation.assistant(room)
        let size = layout.size(for: presentation)
        let shape = IslandShape(bottomRadius: layout.bottomRadius(for: presentation), shoulderRadius: layout.shoulderRadius(for: presentation))
        let style = model.effectiveGlassStyle
        ZStack(alignment: .top) {
            DesktopBackdrop(style: backdrop, detail: .miniature)
            PreviewMenuBar(height: layout.notch.height * k, notchWidth: size.width * k, darkText: backdrop.prefersDarkMenuBar,
                           backing: backdrop.menuBarBacking)
            // The island as it wears its style, with the island's own glass (as Widgets' stage):
            // Clear's lightly blurred, nearly see-through body and the black band at the notch,
            // Black's black, Fade's black clearing into glass. (Until Dec 14 the picture drew the
            // old smoked glass: the desktop blurred and darkened, which the island no longer is.)
            GlassEffectContainer {
                SpotlightPictureContent(settings: settings, room: room, layout: layout, apps: apps.found, hits: Array(hits), rows: rows, tiles: tiles)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipShape(shape)
                    .background(alignment: .top) {
                        if style == .liquidGlass {
                            IslandNotchBand(width: size.width, notchWidth: layout.notch.width,
                                            depth: IslandLayout.overdraw + layout.notch.height, notchHeight: layout.notch.height)
                                .frame(width: size.width, height: IslandLayout.overdraw + layout.notch.height, alignment: .top)
                                .padding(.top, -IslandLayout.overdraw)
                                .frame(width: size.width, height: size.height, alignment: .top)
                                .clipShape(shape)
                        }
                    }
                    .islandSurfaceShade(style, solidDepth: layout.notch.height, in: shape)
                    .islandGlass(in: shape)
                    .overlay(alignment: .top) {
                        // The camera housing.
                        UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8, style: .continuous)
                            .fill(.black)
                            .frame(width: layout.notch.width, height: layout.notch.height)
                    }
            }
            .environment(\.islandGlassStyle, style)
            .environment(\.islandBlurAmount, model.preferences.islandBlur)
            .environment(\.islandBlurColor, model.preferences.islandBlurColor?.color)
            .environment(\.colorScheme, style.appearsLight(isDark: SystemAppearance.shared.glassIsDark) ? .light : .dark)
            .frame(width: size.width, height: size.height, alignment: .top)
            .scaleEffect(k, anchor: .top)
            .frame(width: size.width * k, height: size.height * k, alignment: .top)
        }
        // The whole screen in both pictures, so the window's size reads against the desktop's (asked
        // for, Dec 2; the Window picture showed only the screen's top until then).
        .frame(width: screen.width * k, height: screen.height * k)
        .clipShape(.rect(cornerRadius: 10, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.white.opacity(0.12)) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { intelligence = await AssistantModel.readIntelligence() }
    }
}

/// Which of Spotlight's windows a picture shows.
private enum SpotlightPictureKind { case search, gallery }

/// What Spotlight shows in the room, in its real sizes and with its own views (`AssistantView`):
/// the field with its … , then a query's rows and tiles, or the gallery.
private struct SpotlightPictureContent: View {
    let settings: SiriSettings
    let room: AssistantRoom
    let layout: IslandLayout
    let apps: SpotlightPictureApps.Found
    let hits: [AssistantHit]
    /// The rows there is room for: `hits`, or as many as there will be once they are read.
    let rows: Int
    let tiles: [AssistantRow]

    var body: some View {
        let split = NotchSplit(layout: layout, presentation: .assistant(room), outerInset: Metrics.Expanded.horizontalInset,
                               clearance: Metrics.notchClearance)
        let extraInset = layout.assistantRowInset - Metrics.Expanded.horizontalInset
        let plateRadius = layout.assistantGalleryPlateRadius
        VStack(spacing: IslandLayout.assistantTopInset) {
            field
            if room.isGallery {
                if settings.galleryLayout == .list {
                    SpotlightPictureAppList(settings: settings, apps: apps, plateRadius: plateRadius)
                } else {
                    SpotlightPictureGallery(settings: settings, apps: apps, plateRadius: plateRadius)
                }
            } else {
                VStack(spacing: IslandLayout.assistantTilesGap) {
                    if rows > 0 {
                        VStack(spacing: IslandLayout.assistantRowSpacing) {
                            ForEach(hits) { hit in
                                RowView(row: .hit(hit), leadingInset: max(Metrics.Spacing.small, Metrics.Spacing.large - extraInset))
                            }
                        }
                        .padding(.horizontal, extraInset)
                        .frame(height: layout.assistantSearchRowsHeight(rows), alignment: .top)
                        .clipped()
                    }
                    HStack(spacing: QuickPicks.spacing) {
                        ForEach(tiles, id: \.self) { row in
                            PickBox(title: SearchTiles.title(row),
                                    radius: layout.bottomRadius(for: .assistant(.picks)) - IslandLayout.assistantPicksGap,
                                    action: {}) { SearchTiles.icon(row) }
                        }
                    }
                    .frame(height: IslandLayout.assistantPicksHeight)
                    .padding(.top, rows == 0 ? IslandLayout.assistantPicksGap - IslandLayout.assistantTopInset : 0)
                    .padding(.horizontal, IslandLayout.assistantPicksGap - split.outerInset)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, layout.notch.height + IslandLayout.assistantTopInset)
        .padding(.bottom, Metrics.Expanded.pageBottomInset)
        .padding(.horizontal, split.contentInset)
    }

    /// The field as Spotlight's: its mark and the query, or Applications' tile and name; the … menu.
    private var field: some View {
        HStack(spacing: Metrics.Spacing.medium) {
            if room.isGallery {
                AssistantCategory.applications.tile
                Text(AssistantCategory.applications.title)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            } else {
                SpotlightMark()
                    .fill(.secondary)
                    .frame(width: 17, height: 17)
                Text(SpotlightPictureApps.query)
                    .font(.title3)
            }
            Spacer(minLength: 0)
            Image(systemName: "ellipsis").foregroundStyle(.secondary)
        }
        .padding(.horizontal, Metrics.Spacing.large)
        .frame(height: IslandLayout.assistantFieldHeight)
        .background(.white.opacity(0.08), in: Capsule())
    }
}

/// The gallery as a grid, at the icon size set, with this Mac's own apps: the Recent row first
/// (ordered by last use), then every app, as `AppGallery` lays them out.
private struct SpotlightPictureGallery: View {
    let settings: SiriSettings
    let apps: SpotlightPictureApps.Found
    let plateRadius: CGFloat

    var body: some View {
        let columnCount = settings.galleryColumns
        let columns = Array(repeating: GridItem(.flexible(), spacing: IslandLayout.galleryRowSpacing), count: columnCount)
        let recent = settings.gallerySort == .recent ? Array(apps.recent.prefix(columnCount)) : []
        VStack(alignment: .leading, spacing: 8) {
            if !recent.isEmpty {
                title("Recent")
                grid(recent, columns: columns)
                Divider().overlay(Color.white.opacity(0.15))
                title("Apps")
            }
            grid(Array(apps.all.prefix(columnCount * settings.galleryRows)), columns: columns)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .clipped()
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.headline).padding(.horizontal, 4)
    }

    private func grid(_ apps: [AssistantHit], columns: [GridItem]) -> some View {
        LazyVGrid(columns: columns, spacing: IslandLayout.galleryRowSpacing) {
            ForEach(apps) { hit in
                GalleryCell(hit: hit, plateRadius: plateRadius, iconSize: CGFloat(settings.galleryIcon),
                            iconFrom: SpotlightPictureApps.iconPoints)
            }
        }
    }
}

/// The gallery as the list (`AppList`): the category chips, the last used in a row, then a row an app.
private struct SpotlightPictureAppList: View {
    let settings: SiriSettings
    let apps: SpotlightPictureApps.Found
    let plateRadius: CGFloat

    var body: some View {
        // In scroll views, as `AppList` has them: the chips and rows wider and taller than the
        // window are cut off at its edges, not laid out past them.
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ScrollView(.horizontal) {
                    HStack(spacing: Metrics.Spacing.small) {
                        ForEach(apps.groups, id: \.self) { group in
                            Text(group)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .background(Capsule().fill(.white.opacity(0.08)))
                        }
                    }
                }
                .scrollIndicators(.never)
                if settings.gallerySort == .recent {
                    HStack(spacing: 0) {
                        ForEach(apps.recent.prefix(AssistantModel.listRecentCount)) { hit in
                            GalleryCell(hit: hit, plateRadius: plateRadius, iconSize: CGFloat(settings.galleryIcon),
                                        iconFrom: SpotlightPictureApps.iconPoints)
                        }
                    }
                    Divider().overlay(Color.white.opacity(0.15))
                }
                VStack(spacing: 2) {
                    ForEach(apps.all.prefix(12)) { AppListRow(hit: $0, plateRadius: plateRadius) }
                }
            }
        }
        .scrollIndicators(.never)
        .scrollDisabled(true)
    }
}

/// The apps in the pictures: this Mac's, by name (two folders nothing asks permission for). Read off
/// the main thread as the page is built, once for both pictures, and let go with it. Read by the
/// page's first body, they held the main thread, and each app's `Bundle` is kept for good once it is
/// made: 77 apps 36 ms and 4.5 MB, 9 ms and nothing kept with their Info.plist alone (measured).
@Observable final class SpotlightPictureApps {
    /// The icons are drawn once at this size and scaled: a slider's every step would draw 72 of them.
    static let iconPoints = CGFloat(SiriGalleryIconSize.medium.points)

    nonisolated struct Found: Equatable, Sendable {
        var all: [AssistantHit] = []
        /// The apps `query` finds (by the start of a word, as Spotlight matches), then those with it
        /// inside their name, then with its letters in order, so the list fills its rows.
        var queryHits: [AssistantHit] = []
        /// The Recent row: Apple's own apps (the same on every Mac), never what this Mac really used.
        var recent: [AssistantHit] = []
        /// The list's category chips, the fullest first.
        var groups: [String] = []

        init() {}

        init(_ apps: [AssistantHit]) {
            let query = SpotlightPictureApps.query
            all = apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            let starts = all.filter { AssistantMatch.matches($0.name, query) }
            let inside = all.filter { !starts.contains($0) && $0.name.localizedCaseInsensitiveContains(query) }
            let loose = all.filter { !starts.contains($0) && !inside.contains($0) && AssistantMatch.isSubsequence(query, of: $0.name.lowercased()) }
            queryHits = starts + inside + loose
            let names = ["Safari", "Music", "Photos", "System Settings", "Notes", "Calendar", "Mail", "Maps",
                         "Messages", "FaceTime", "Reminders", "App Store"]
            recent = names.compactMap { [all] name in all.first { $0.name == name } }
            groups = AssistantGallery.groups(of: all)
        }
    }

    /// Nothing until they are read (`isRead`): a frame or two into the page's fade.
    private(set) var found = Found()
    private(set) var isRead = false

    /// The ones the page on the screen shows: held by its pictures alone.
    private static weak var inUse: SpotlightPictureApps?

    static func shared() -> SpotlightPictureApps {
        if let inUse { return inUse }
        let apps = SpotlightPictureApps()
        inUse = apps
        Task { [weak apps] in
            let found = await read()
            apps?.found = found
            apps?.isRead = true
        }
        return apps
    }

    @concurrent nonisolated static func read() async -> Found {
        Found(["/Applications", "/System/Applications"].flatMap { folder -> [AssistantHit] in
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
            return names.filter { $0.hasSuffix(".app") && AssistantGallery.isListed(folder + "/" + $0) }.map { name in
                let url = URL(fileURLWithPath: folder).appendingPathComponent(name)
                let info = CFBundleCopyInfoDictionaryForURL(url as CFURL) as? [String: Any]
                return AssistantHit(kind: .app, url: url, name: String(name.dropLast(4)), contentType: nil, lastUsed: nil,
                                    category: info?["LSApplicationCategoryType"] as? String)
            }
        })
    }

    /// The query the Window picture shows typed.
    nonisolated static let query = "ma"

    /// A query's tiles, as Spotlight shows them: Use Siri AI (when it answers here), Search the Web,
    /// Ask ChatGPT (when offered).
    static func tiles(_ settings: SiriSettings, intelligence: Bool) -> [AssistantRow] {
        (intelligence && settings.usesIntelligence ? [AssistantRow.askIntelligence] : []) + [.searchWeb]
            + (settings.offersChatGPT ? [.askChatGPT] : [])
    }
}
