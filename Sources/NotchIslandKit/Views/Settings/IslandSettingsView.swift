import AppKit
import SwiftUI

/// Settings' pages, in sidebar order.
nonisolated enum IslandSettingsPane: String, CaseIterable, Identifiable, Sendable {
    case general, widgets, activities, siri, about

    nonisolated static let key = "ni2.settings.pane"

    var id: String { rawValue }

    /// Built ahead and kept while Settings is closed: General, the page Settings opens on. Every
    /// other page is built when the user goes to it, one by one, and let go a minute after they
    /// have left it (`SettingsPageDeckView.unkeptPagesLinger`, asked for, October 30).
    var isKept: Bool { self == .general }

    /// A pane by name, including the names of pages that were merged into others (Appearance is
    /// part of General, Permissions of About), so old links and the remembered pane still work.
    static func named(_ name: String) -> IslandSettingsPane? {
        switch name {
        case "appearance": .general
        case "permissions": .about
        default: IslandSettingsPane(rawValue: name)
        }
    }

    var title: String {
        switch self {
        case .general: "General"
        case .widgets: "Widgets"
        case .activities: "Live Activities"
        case .siri: "Spotlight"
        case .about: "About"
        }
    }

    /// Under the page's title.
    var subtitle: String {
        switch self {
        case .general: "How the island looks, opens and behaves."
        case .widgets: "Arrange the open island and choose what each widget shows."
        case .activities: "What appears in the notch by itself."
        case .siri: "Search and ask, right in the notch."
        case .about: "Version, permissions and data."
        }
    }

    var systemImage: String {
        switch self {
        case .general: "gearshape.fill"
        case .widgets: "square.grid.2x2.fill"
        case .activities: "waveform"
        case .siri: "magnifyingglass"
        case .about: "info.circle.fill"
        }
    }

    /// The sidebar tile's colour, as System Settings gives each pane one.
    var tint: Color {
        switch self {
        case .general: .gray
        case .widgets: .blue
        case .activities: .pink
        case .siri: .purple
        case .about: .indigo
        }
    }

    /// Sidebar groups.
    static let groups: [[IslandSettingsPane]] = [[.general, .widgets], [.activities, .siri], [.about]]
}

/// The colours Settings is drawn with. Settings is read, not glanced at, so it sits on solid
/// ground whatever the island's surface style: a dark window colour, a lighter sidebar, and
/// cards a step lighter again, with text at full contrast.
nonisolated enum SettingsPalette {
    static let window = Color(red: 0.09, green: 0.09, blue: 0.10)
    static let sidebar = Color(red: 0.13, green: 0.13, blue: 0.145)
    static let card = Color(red: 0.155, green: 0.155, blue: 0.17)
    static let cardStroke = Color.white.opacity(0.07)
    /// Secondary text, a little brighter than the system's on this dark ground.
    static let secondary = Color.white.opacity(0.62)

    /// Settings' panels (the sidebar; Customize's outline and inspector), top to bottom: the greys
    /// the smoked Liquid Glass they were drawn in showed over Settings' ground (measured on screen),
    /// now a plain material. The glass cost the window server a pass of its own over the whole
    /// panel whenever anything in Settings changed (~3 J per tour of the pages, measured).
    static let panel = LinearGradient(stops: [
        .init(color: Color(red: 17.4 / 255, green: 17.4 / 255, blue: 19.7 / 255), location: 0),
        .init(color: Color(red: 18.9 / 255, green: 18.9 / 255, blue: 20.5 / 255), location: 0.09),
        .init(color: Color(red: 21.2 / 255, green: 21.2 / 255, blue: 22.8 / 255), location: 0.23),
        .init(color: Color(red: 24.3 / 255, green: 24.3 / 255, blue: 26.6 / 255), location: 0.37),
        .init(color: Color(red: 26.6 / 255, green: 26.6 / 255, blue: 29.7 / 255), location: 0.5),
        .init(color: Color(red: 27.4 / 255, green: 28.2 / 255, blue: 31.2 / 255), location: 0.64),
        .init(color: Color(red: 28.9 / 255, green: 28.9 / 255, blue: 32.0 / 255), location: 0.92),
        .init(color: Color(red: 29.7 / 255, green: 28.9 / 255, blue: 32.8 / 255), location: 1),
    ], startPoint: .top, endPoint: .bottom)
}

extension View {
    /// Puts a Settings panel on its plain material, edged like Settings' cards.
    func settingsPanel(in shape: some InsettableShape) -> some View {
        background(SettingsPalette.panel, in: shape)
            .overlay { shape.strokeBorder(SettingsPalette.cardStroke) }
    }
}

/// Settings, grown out of the notch over most of the screen: laid out like System Settings — a
/// sidebar of pages and one grouped form per page, as wide as the pages' room — with only the
/// system's own controls.
///
/// It lives only while open (the island's content is torn down on close), so it costs nothing the
/// rest of the time. Esc, the close button or a click outside close it.
struct IslandSettingsView: View {
    /// Between the sidebar and the island's edge, at the side and at the bottom alike.
    static let sidebarGap: CGFloat = 8
    /// How long the pages take to fade in.
    static let pagesFadeIn: TimeInterval = 0.16
    /// When the pages join the growing island, as a share of the growth's length: at once, small
    /// and blurred, growing with it out of the notch as the island's own content does (asked for,
    /// Dec 14; `SettingsWindow.reveal`).
    static let pagesJoinShare: Double = 0
    /// From Settings' top to the sidebar's top edge; a page's title is level with it.
    static let sidebarTop: CGFloat = 4

    @Environment(AppModel.self) private var model
    /// The pages join once the island has grown. Laid out during the growth they were re-laid out
    /// every frame (their AppKit controls included: ~0.45 s of main thread per open, measured) and
    /// the growth stuttered; the empty window colour grows in smoothly instead.
    @State private var showsPages = false

    static func placement(_ layout: IslandLayout) -> SettingsPlacement {
        let gap = sidebarGap
        return SettingsPlacement(
            outerRadius: max(16, layout.bottomRadius(for: .settings) - gap),
            leading: layout.shoulderRadius(for: .settings) + gap,
            gap: gap
        )
    }

    /// Settings' window: the whole island, from the screen's top, so a page scrolls on under its
    /// title up to there.
    static func surfaceSize(_ layout: IslandLayout) -> CGSize {
        layout.size(for: .settings)
    }

    static func split(_ layout: IslandLayout) -> NotchSplit {
        NotchSplit(layout: layout, presentation: .settings, outerInset: Metrics.Expanded.horizontalInset,
                   clearance: Metrics.notchClearance)
    }

    var body: some View {
        let layout = model.layout
        ZStack(alignment: .top) {
            NotchSplitBand(split: Self.split(layout), height: layout.notch.height) {
                // Only the window's name: the app's mark and version head the sidebar below.
                Text("Settings")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            } trailing: {
                Button {
                    model.controller.closeSettings()
                } label: {
                    Label("Close", systemImage: "xmark")
                }
                .islandButton(.circle)
                .controlSize(Metrics.Control.size(fittingBand: layout.notch.height))
                .help("Close (esc)")
                // Settings' window, over this band, has its own once it is in (`SettingsCloseBand`).
                .opacity(showsPages ? 0 : 1)
            }
            .background(.black)
            .frame(maxHeight: .infinity, alignment: .top)
            // Gone from sight as soon as Settings starts to close (the same fade the removal had);
            // torn down with the rest of Settings once it has closed, on the efficiency cores
            // (`IslandController`), not in the turn the shrink starts in.
            if showsPages {
                // The sidebar floats as far from the island's side as from its bottom, its lower
                // outer corner concentric with the island's (radius = the island's minus the gap).
                let placement = Self.placement(layout)
                // In a view graph of its own, dropped with it when Settings closes: in the island's
                // graph, the pages' caches outlived them (measured: ~70 MB kept after one visit).
                // Faded in by the render server: faded by SwiftUI, every frame of the fade updated
                // the island's graph around it. A widget's Customize editor takes the pages' place
                // there, the widget flying between them (`SettingsSurface`).
                SettingsSurface(placement: placement, model: model, isClosing: !model.island.presentation.isSettings)
            } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background { SettingsBackdrop() }
        .environment(\.colorScheme, .dark)
        .onDisappear {
            WallpaperLibrary.shared.purge()
            MemoryRelief.afterLargeSurfaceClosed()
            SettingsWindow.current?.endPrestage()
        }
        .task {
            // Settings' kept window comes on screen (invisible) while the island grows: a moment
            // after the growth has been handed to the render server.
            try? await Task.sleep(for: .milliseconds(40))
            guard !Task.isCancelled, model.island.presentation.isSettings else { return }
            SettingsWindow.current?.prestage()
            // In while the island still grows, cut by its outline (`SettingsWindow.joinFlight`):
            // shown once the growth was nearly over, the island stood empty and black for a
            // quarter of a second before the pages came (seen on video, Dec 11). At full speed:
            // built unseen on the efficiency cores it took up to a second longer to appear, and
            // held the panel's fading widgets still while it ran (tried, seen on video).
            if Self.pagesJoinShare > 0 {
                try? await Task.sleep(for: .seconds(model.preferences.animationDuration * Self.pagesJoinShare))
            }
            guard !Task.isCancelled else { return }
            showsPages = true
            // Synchronous system queries (Login Items alone took ~20 ms): after the pages are in.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            model.permissions.refresh()
            model.launchAtLogin.refresh()
            // The pages' fade is over by now.
            SettingsWindow.verifyShown(model: model)
        }
    }
}

/// The ⓘ beside About's title: grows into how NotchIsland works, over the whole page, and back into
/// the button when closed, as Open Notch Styles does (`NotchStylesMenu`). The drive beside it, the
/// same way into what fills the disk (`StoragePage`).
struct AppInfoMenu: View {
    static let space = "appInfo"
    /// From the page's edge to its bar and cards: with the shell's inset, the sidebar's gap (8).
    static let pagePadding: CGFloat = 4

    var page: SettingsInfoPage = .howItWorks

    @Environment(AppModel.self) private var model
    @State private var isOpen = false
    /// The page built only while it is open or on its way.
    @State private var isBuilt = false
    @State private var contentIn = false
    @State private var buttonFrame: CGRect = .zero
    /// The page's width, the title's bar being as wide.
    @State private var pageWidth: CGFloat = 0

    var body: some View {
        let layout = model.layout
        let top = layout.notch.height + IslandSettingsView.sidebarTop
        let room = CGSize(width: pageWidth,
                          height: layout.size(for: .settings).height - top - IslandSettingsView.sidebarGap)
        // Open, rounded as the room's foot (the deck's, `SettingsSurface`), its cards concentric
        // inside it (asked for: the corners did not line up).
        let outer = IslandSettingsView.placement(layout).outerRadius
        let radius = isOpen ? outer : buttonFrame.height / 2
        Button(page == .storage ? "Storage" : "How NotchIsland Works",
               systemImage: page == .storage ? "internaldrive" : "info.circle", action: toggle)
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .font(.system(size: 15))
            .foregroundStyle(SettingsPalette.secondary)
            .help(page == .storage ? "What fills your disk, and clearing it" : "How it works, what it costs and what it does")
            .opacity(isOpen ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { buttonFrame = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.bounds(of: .named(Self.space))?.width ?? 0 } action: { pageWidth = $0 }
            .overlay(alignment: .topLeading) {
                Group {
                    if isBuilt {
                        Group {
                            if page == .storage { StoragePage(close: toggle) } else { AppInfoPage(close: toggle) }
                        }
                            .padding(Self.pagePadding)
                            .environment(\.infoCardRadius, max(8, outer - Self.pagePadding - InfoPageMetrics.inset))
                            .frame(width: room.width, height: room.height)
                            .opacity(contentIn ? 1 : 0)
                            .blur(radius: contentIn ? 0 : 6)
                            .offset(y: contentIn ? 0 : -10)
                    }
                }
                .frame(width: isOpen ? room.width : buttonFrame.width, height: isOpen ? room.height : buttonFrame.height,
                       alignment: .topLeading)
                .background { SettingsBackdrop() }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                }
                .shadow(color: .black.opacity(isOpen ? 0.5 : 0), radius: 18, y: 8)
                .offset(x: isOpen ? -buttonFrame.minX : 0, y: isOpen ? top - buttonFrame.minY : 0)
                .opacity(isOpen ? 1 : 0)
                .allowsHitTesting(isOpen)
            }
            // Another page, or Settings closed: it does not wait there.
            .onSettingsPageVisit(shown: {}, hidden: {
                isOpen = false
                contentIn = false
                isBuilt = false
                if model.settingsInfo == page { model.settingsHistory.withoutRecording { model.settingsInfo = nil } }
            })
            // Also by two fingers, a place in Settings' history of its own.
            .onChange(of: model.settingsInfo) { _, open in follow(open == page) }
            .onAppear { follow(model.settingsInfo == page) }
    }

    private func toggle() { model.settingsInfo = model.settingsInfo == page ? nil : page }

    private func follow(_ open: Bool) {
        guard open != isOpen else { return }
        if isOpen {
            withAnimation(.easeIn(duration: 0.12)) { contentIn = false }
            withAnimation(.spring(duration: 0.38, bounce: 0.08).delay(0.06)) { isOpen = false }
            Task {
                try? await Task.sleep(for: .seconds(0.5))
                if !isOpen { isBuilt = false }
            }
        } else {
            isBuilt = true
            withAnimation(WidgetVersionsMenu.unfold) { isOpen = true }
            withAnimation(.spring(duration: 0.45, bounce: 0.1).delay(0.1)) { contentIn = true }
        }
    }
}

/// The close button at the notch's height, in Settings' own window: the window lies over the
/// island's band, whose button it would take the clicks of. A volume or brightness change made
/// while Settings is open shows here too, beside the notch (asked for): Settings holds the island,
/// so its level banner has nowhere else to appear.
struct SettingsCloseBand: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let layout = model.layout
        // Only while Settings is on screen: its window is kept closed, and each volume or brightness
        // key built this slider (a native one) in it, unseen, under the island's own card.
        let level = SettingsPresence.shared.isShown ? model.banners.current?.levelKind : nil
        NotchSplitBand(split: IslandSettingsView.split(layout), height: layout.notch.height,
                       leadingAlignment: .trailing) {
            if let level {
                SettingsLevelSymbol(kind: level)
                    .font(.system(size: layout.notch.height * 0.42, weight: .semibold))
                    .transition(.opacity)
            }
        } trailing: {
            HStack(spacing: 8) {
                if let level {
                    SettingsLevelReadout(kind: level)
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                Button {
                    model.controller.closeSettings()
                } label: {
                    Label("Close", systemImage: "xmark")
                }
                .islandButton(.circle)
                .controlSize(Metrics.Control.size(fittingBand: layout.notch.height))
                .help("Close (esc)")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: level)
    }
}

/// Left of the notch while Settings is open: the level's symbol (for volume, the mute button). Its
/// own view, so a key press redraws only it, not the band.
private struct SettingsLevelSymbol: View {
    let kind: LevelKind

    @Environment(AppModel.self) private var model

    var body: some View {
        LevelLeadingSymbol(kind: kind, reading: model.levels.reading(kind))
    }
}

/// Right of the notch while Settings is open: the level pill's small slider and the percentage.
private struct SettingsLevelReadout: View {
    static let sliderWidth: CGFloat = 120

    let kind: LevelKind

    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 8) {
            LevelSlider(kind: kind)
                .controlSize(.mini)
                .frame(width: Self.sliderWidth)
            LevelValue(reading: model.levels.reading(kind))
                .font(.caption.weight(.semibold).monospacedDigit())
                .frame(minWidth: 40, alignment: .leading)
        }
    }
}

/// Where Settings' sidebar floats (and the Customize editor's outline, in its place): all the pages
/// take from outside their graph.
nonisolated struct SettingsPlacement: Equatable, Sendable {
    /// The sidebar's lower outer corner.
    var outerRadius: CGFloat
    /// From the island's side to the sidebar.
    var leading: CGFloat
    /// Under the sidebar.
    var gap: CGFloat

    /// The sidebar's (and the outline's) width.
    static let sidebarWidth: CGFloat = 236
}

/// The sidebar and the page beside it.
struct SettingsPages: View {
    let placement: SettingsPlacement

    @Environment(AppModel.self) private var model

    var body: some View {
        let sidebarShape = UnevenRoundedRectangle(
            topLeadingRadius: 16,
            bottomLeadingRadius: placement.outerRadius,
            bottomTrailingRadius: 16,
            topTrailingRadius: 16,
            style: .continuous
        )
        HStack(spacing: 0) {
            SettingsSidebar(selection: Binding(get: { model.settingsPane }, set: { model.settingsPane = $0 }))
                .frame(width: SettingsPlacement.sidebarWidth)
                .settingsPanel(in: sidebarShape)
                .padding(.leading, placement.leading)
                .padding(.bottom, placement.gap)
                .padding(.top, IslandSettingsView.sidebarTop)
            // The pages themselves are kept beside it, each in a graph of its own
            // (`SettingsPageDeckView`, laid over this room by `SettingsSurfaceView`).
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // The tour's headlines are centred in it.
                .tourAnchor(spot: .pages)
        }
    }
}

/// Settings' ground: black where it hangs from the notch, easing over most of the page
/// into the window's grey. A plain, opaque material: text keeps its contrast whatever is on the
/// desktop.
struct SettingsBackdrop: View {
    /// Where the fade reaches the window's grey: most of the page, so it reads as light falling
    /// off rather than a band.
    static let fadeLength = 0.7

    /// What the gradient's last few percent of see-through showed: the desktop through the system's
    /// behind-window blur (`NSVisualEffectView`, `.hudWindow`), a light grey on average. Solid now,
    /// so the grey of the page stays as it was without the window server blurring the desktop
    /// behind Settings.
    static let ground = Color(red: 60 / 255, green: 60 / 255, blue: 64 / 255)

    var body: some View {
        ZStack {
            Self.ground
            LinearGradient(stops: Self.stops, startPoint: .top, endPoint: .bottom)
        }
    }

    /// Black to the window colour along a smoothstep curve (twelve stops, so no step shows), the
    /// opacity easing from solid to the faint see-through of the glass behind.
    static let stops: [Gradient.Stop] = (0...12).map { index in
        let x = Double(index) / 12
        let t = x * x * (3 - 2 * x)
        let grey = 0.09 * t
        return Gradient.Stop(
            color: Color(red: grey, green: grey, blue: grey + 0.01 * t).opacity(1 - 0.06 * t),
            location: x * fadeLength
        )
    } + [Gradient.Stop(color: SettingsPalette.window.opacity(0.94), location: 1)]
}

private struct SettingsSidebar: View {
    @Binding var selection: IslandSettingsPane

    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                AppMark(side: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text("NotchIsland").font(.headline)
                    Text(SettingsFormat.version(Bundle.main.infoDictionary))
                        .font(.caption)
                        .foregroundStyle(SettingsPalette.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            // The selected page on a plate in the theme's colour (the list's own selection is the
            // system's grey or blue): ↑ and ↓ still move it.
            List {
                ForEach(Array(IslandSettingsPane.groups.enumerated()), id: \.offset) { _, group in
                    Section {
                        ForEach(group) { pane in
                            HStack(spacing: 0) {
                                Label {
                                    Text(pane.title).font(.system(size: 13.5, weight: .medium))
                                } icon: {
                                    PaneTile(pane: pane, side: 24)
                                }
                            }
                            .padding(.vertical, 3)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 3)
                            .background {
                                if pane == selection {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.islandAccent.opacity(Self.plateOpacity))
                                }
                            }
                            .tourAnchor(pane: pane)
                            .contentShape(.rect)
                            .onTapGesture { selection = pane }
                            .accessibilityAddTraits(pane == selection ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .focusable()
            .focusEffectDisabled()
            .onKeyPress(.upArrow) { move(by: -1) }
            .onKeyPress(.downArrow) { move(by: 1) }
        }
    }
}

extension SettingsSidebar {
    /// The plate is the theme's colour this faint (white gives the grey of the system's plate).
    static let plateOpacity = 0.2

    private func move(by step: Int) -> KeyPress.Result {
        let panes = IslandSettingsPane.groups.flatMap { $0 }
        guard let index = panes.firstIndex(of: selection) else { return .ignored }
        selection = panes[min(max(index + step, 0), panes.count - 1)]
        return .handled
    }
}

/// A symbol on a small coloured squircle, like System Settings' sidebar icons.
/// A page's tile in the sidebar and over the page: Spotlight's is NotchIsland's Spotlight icon.
struct PaneTile: View {
    let pane: IslandSettingsPane
    let side: CGFloat

    var body: some View {
        if pane == .siri {
            SpotlightIcon(side: side)
        } else {
            SettingsTile(systemImage: pane.systemImage, tint: pane.tint, side: side)
        }
    }
}

struct SettingsTile: View {
    let systemImage: String
    let tint: Color
    var side: CGFloat = 20

    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.26, style: .continuous)
            .fill(tint.gradient)
            .frame(width: side, height: side)
            .overlay {
                Image(systemName: systemImage)
                    .font(.system(size: side * 0.52, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

struct SettingsDetail: View {
    let pane: IslandSettingsPane

    @Environment(AppModel.self) private var model
    /// The page's width as laid out; until then, what Settings' size gives it (`roomWidth`).
    @State private var pageWidth: CGFloat = 0

    /// The pages' room beside the sidebar (`SettingsSurfaceView.layout`): Settings' width less the
    /// sidebar and the gaps on either side of it and beside the room.
    static func roomWidth(_ layout: IslandLayout) -> CGFloat {
        max(0, layout.size(for: .settings).width - SettingsPlacement.sidebarWidth - 3 * IslandSettingsView.sidebarGap)
    }

    var body: some View {
        // The pages' pictures as large as the page's width has room for (Widgets' are its own).
        let pictureScale = pane == .widgets ? 1 : MiniMetrics.pictureScale(pageWidth: pageWidth > 0 ? pageWidth : Self.roomWidth(model.layout))
        Group {
            switch pane {
            case .general: GeneralSettingsPage()
            case .widgets: WidgetsSettingsPage()
            case .activities: ActivitiesSettingsPage()
            case .siri: SiriSettingsPage()
            case .about: AboutSettingsPage()
            }
        }
        .formStyle(.settingsPage)
        // Switches and sliders in the theme's colour, where the system's blue was.
        .toggleStyle(.islandSwitch)
        // Every button the system's own, in its capsule (as the pickers are): the square-ish
        // push button and flat tiles stood out (asked for).
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        // Every page as wide as the pages' room, as Widgets' is.
        .frame(maxWidth: .infinity)
        .environment(\.settingsPictureScale, pictureScale)
        .environment(\.settingsPageFillsRoom, pane == .about)
        // The page scrolls on under its title and fades out there, as in the system's own apps
        // (asked for, with System Settings' picture). Its saved notch styles open over the page.
        .safeAreaBar(edge: .top, spacing: 0) { SettingsPageHeader(pane: pane) }
        .scrollEdgeEffectStyle(.soft, for: .top)
        // The width the page is given, whatever is in it: measured on the page itself, a row of
        // pictures too wide for it would count as the page's width.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded() } action: { width in
            if pane != .widgets, width > 0, width != pageWidth { pageWidth = width }
        }
        .notchStylesDismissal(model, if: pane == .widgets)
        .headerMenuDismissal(isOpen: pane == .general && model.studio.showsAppSettings, frame: model.studio.appSettingsFrame) {
            model.studio.showsAppSettings = false
        }
        // Over the page, not in its header: what stands out of the page's bar takes no clicks.
        .overlay(alignment: .topLeading) {
            @Bindable var studio = model.studio
            if pane == .widgets {
                HeaderMenuBox(width: NotchStylesMenu.width, isOpen: $studio.showsNotchStyles, buttonFrame: studio.notchStylesButton,
                              frame: $studio.notchStylesFrame) { close in NotchStylesPanel(close: close) }
            } else if pane == .general {
                HeaderMenuBox(width: NotchStylesMenu.width, isOpen: $studio.showsAppSettings, buttonFrame: studio.appSettingsButton,
                              frame: $studio.appSettingsFrame) { close in AppSettingsPanel(close: close) }
            }
        }
        .coordinateSpace(.named(NotchStylesMenu.space))
    }
}

/// The page's title and one line on what it is for (its tile is the sidebar's alone).
struct SettingsPageHeader: View {
    let pane: IslandSettingsPane

    @Environment(AppModel.self) private var model

    /// From the top of the title's line to the top of its capitals (measured on screen): taken off,
    /// the letters are level with the sidebar's top edge, not the empty line over them.
    private static let overCapitals: CGFloat = 4.5

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(pane.title).font(.system(size: 22, weight: .bold))
                    if pane == .about {
                        AppInfoMenu()
                        AppInfoMenu(page: .storage)
                    }
                }
                // What it opens lies over the line under it.
                .zIndex(1)
                Text(pane.subtitle).font(.system(size: 13)).foregroundStyle(SettingsPalette.secondary)
            }
            .padding(.top, -Self.overCapitals)
            Spacer(minLength: 0)
            if pane == .widgets { NotchStyleButtons() }
            if pane == .general { AppSettingsButtons() }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .padding(.top, model.layout.notch.height + IslandSettingsView.sidebarTop)
        // As far from the bar's foot as from its side.
        .padding(.bottom, 6)
        // A faint black along the blur's top and sides, so it melts into the black around it.
        .background {
            let edge = Color.black.opacity(0.55)
            ZStack {
                LinearGradient(colors: [edge, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 14)
                    .frame(maxHeight: .infinity, alignment: .top)
                LinearGradient(colors: [edge, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                LinearGradient(colors: [.clear, edge], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 14)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .allowsHitTesting(false)
        }
        .coordinateSpace(.named(AppInfoMenu.space))
        // What has scrolled under the title is not clicked through it. A ground that takes the
        // clicks, not the header's shape: that one cut off the pages About's buttons open below it
        // (Storage's buttons took no clicks).
        .background { Color.clear.contentShape(.rect) }
    }
}
