import AppKit
import FoundationModels
import SwiftUI

// Settings' pages. Grouped forms of the system's own controls: switches with their explanation
// under the title, sliders and pop-up menus in labelled rows, buttons that open System Settings.

// MARK: - General

/// General and appearance on one page: startup and behaviour first, then how the island looks and
/// opens; its colour and the pictures' wallpaper last.
struct GeneralSettingsPage: View {
    @Environment(AppModel.self) private var model
    /// Background blur while its slider is dragged (written when let go).
    @State private var blurDraft: Double?
    @AppStorage(DesktopBackdropStyle.key) private var previewWallpaper: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    var body: some View {
        @Bindable var preferences = model.preferences
        @Bindable var launchAtLogin = model.launchAtLogin
        Form {
            Section("Startup") {
                Toggle(isOn: $launchAtLogin.isEnabled) {
                    InfoLabel("Open at login", "NotchIsland starts when you log in.")
                }
                if launchAtLogin.requiresApproval {
                    LabeledContent {
                        Button("Open Login Items") { launchAtLogin.openLoginItemsSettings() }
                    } label: {
                        Text("Waiting for approval")
                        Text("Allow NotchIsland in Login Items.")
                    }
                }
                if let error = launchAtLogin.lastError {
                    Text(error).font(.callout).foregroundStyle(SettingsPalette.secondary)
                }
                Toggle(isOn: $preferences.showMenuBarIcon) {
                    InfoLabel("Show in menu bar", "The NotchIsland menu in the menu bar. Hidden, open NotchIsland from Finder or Spotlight to come back here.")
                }
            }

            Section("Behavior") {
                Toggle(isOn: $preferences.hideInFullscreen) {
                    InfoLabel("Hide during full-screen video",
                              preferences.showNowPlaying && preferences.showWebMedia
                              ? "While a video plays in full screen nothing appears by itself, except permission requests. Hovering the notch still opens the island."
                              : "Needs Now Playing and browser playback in Live Activities, which tell the island that a video is playing.")
                }
                .disabled(!preferences.showNowPlaying)
                Toggle(isOn: $preferences.hapticsEnabled) {
                    InfoLabel("Haptic feedback", "A light tap on the trackpad when the island opens, snaps or changes a value.")
                }
                Toggle(isOn: $preferences.listenAgain) {
                    InfoLabel("Listen Again when nothing plays", "Instead of Nothing Playing, Now Playing shows the song last played in Music: its cover, title and artist. Listen Again opens Music at that song, without playing it.")
                }
            }

            Section {
                // Clear picked: its own defaults first (`AppModel.pickClear`).
                SurfacePicker(selection: Binding(get: { preferences.glassStyle }, set: { style in
                    if style == .liquidGlass, preferences.glassStyle != .liquidGlass { model.pickClear() }
                    preferences.glassStyle = style
                }), scale: preferences.scale, desktop: previewWallpaper, blur: blurDraft ?? preferences.islandBlur)
                    .tourAnchor(.appearance)
                // With Clear picked: how blurred what is behind the island shows (asked for, Dec 1).
                // The same setting as beside a widget's background (`BackgroundSettings`).
                LabeledContent {
                    ValueSlider(value: preferences.islandBlur, range: Preferences.islandBlurRange, step: 0.01,
                                format: { $0.formatted(.percent.precision(.fractionLength(0))) }, draft: $blurDraft) {
                        preferences.islandBlur = $0
                    }
                } label: {
                    InfoLabel("Background blur", "How blurred what is behind the island shows through Clear: from not at all to so blurred it is almost a solid colour.")
                }
                .settingsFolded(!preferences.glassStyle.widgetsOnCenterGlass(isDark: SystemAppearance.shared.glassIsDark,
                                                                             tint: SystemAppearance.shared.glassTint))
                // Its colour (asked for, Dec 2).
                BlurColorRow()
                    .settingsFolded(!preferences.glassStyle.widgetsOnCenterGlass(isDark: SystemAppearance.shared.glassIsDark,
                                                                                 tint: SystemAppearance.shared.glassTint))
                if model.activity.isLowPowerMode {
                    Label("Low Power Mode is on: the island is drawn plain black to save battery.",
                          systemImage: "leaf.fill")
                        .font(.callout)
                        .foregroundStyle(SettingsPalette.secondary)
                }
            } header: {
                InfoLabel("Appearance", "What the island is made of: Clear glass that follows the system's Liquid Glass, solid black like the hardware island, or black at the notch fading into the glass below it.")
            }

            Section {
                // Every page's, those sized by themselves too.
                SizePicker(selection: Binding(get: { preferences.scale }, set: { model.setScaleEverywhere($0) }),
                           style: preferences.glassStyle, desktop: previewWallpaper)
                    .tourAnchor(.size)
            } header: {
                InfoLabel("Size when open", "How large the island opens: the panel, its widgets and its controls. The pill beside the notch always matches the notch.")
            }

            Section("Opening and Animation") {
                // The switch, its picture, then what it changes (asked for, on every page).
                Toggle(isOn: $preferences.openOnHover) {
                    InfoLabel("Open on hover", "The island opens when the pointer rests on the notch. Off: it opens with a click.")
                }
                // A fifth larger than each of Appearance's pictures, centred (asked for).
                SettingPictureRow {
                    CenteredColumn(columns: 3, gap: SettingsForm.inset, enlarged: 1.2,
                                   aspect: IslandPhoto.size.width / IslandPhoto.size.height) {
                        FittedPicture(drawn: IslandPhoto.size) {
                            GrowthPicture(duration: preferences.animationDuration, bounce: preferences.openBounce)
                        }
                    }
                }
                    .tourAnchor(.animation)
                // What the picture shows first, then the delays (asked for).
                LabeledContent {
                    DurationSlider(value: preferences.animationDuration, range: Motion.durationRange) {
                        preferences.animationDuration = $0
                    }
                } label: {
                    InfoLabel("Animation length", "How long the island takes to grow out of the notch and to shrink back into it. The picture shows it at this speed.")
                }
                LabeledContent {
                    PercentSlider(value: preferences.openBounce, range: Motion.bounceLevelRange) {
                        preferences.openBounce = $0
                    }
                } label: {
                    InfoLabel("Bounce", "How far the island springs past its size as it opens, then settles back. 80 % is the standard bounce; 0 % none. The picture shows it.")
                }
                LabeledContent {
                    DurationSlider(value: preferences.hoverDelay, range: Preferences.hoverDelayRange) {
                        preferences.hoverDelay = $0
                    }
                } label: {
                    InfoLabel("Hover delay", "How long the pointer has to rest on the notch before the island opens. Shorter opens faster; longer avoids opening it by accident.")
                }
                .settingsFolded(!preferences.openOnHover)
                LabeledContent {
                    DurationSlider(value: preferences.closeDelay, range: Preferences.closeDelayRange) {
                        preferences.closeDelay = $0
                    }
                } label: {
                    InfoLabel("Close delay", "How long the island stays open after the pointer leaves it.")
                }
            }

            Section {
                ThemePicker(theme: $preferences.theme)
                    .tourAnchor(.theme)
                    .settingsCornerElement(radius: ThemePicker.swatch / 2)
            } header: {
                InfoLabel("Theme", "The island's colour, where the system's blue was: sliders, selections, active controls and the widgets' glow. A colour of its own, or Mix: two colours of your choice blended.")
            }

            Section {
                WallpaperRow(selection: $previewWallpaper)
            } header: {
                InfoLabel("Preview Wallpaper", "The desktop behind the island in Settings' pictures and in the widget studio: the macOS default wallpaper (dark or light), or a black and white test pattern that shows exactly what the glass lets through.")
            }
        }
    }
}

/// The surface styles as picture cards, like System Settings' Appearance: each shows the island
/// drawn in that style over a desktop.
/// The theme: the colour in use, and Mix, which opens the paint palette.
private struct ThemePicker: View {
    @Binding var theme: IslandTheme
    @State private var isMixing = false
    /// The Mix button's height, for its gap from the card's side (`MixButton`).
    @State private var mixHeight: CGFloat = 2 * SettingsForm.controlRadius

    /// The colour's circle, the row's tallest part: the card is rounded concentric with it.
    static let swatch: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Circle()
                    .fill(theme.color)
                    .overlay { Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1) }
                    .frame(width: Self.swatch, height: Self.swatch)
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.preset == .custom ? "Mixed" : theme.preset.title)
                        .font(.system(size: 13, weight: .semibold))
                    Text("The island's sliders, selections and glow")
                        .font(.system(size: 11))
                        .foregroundStyle(SettingsPalette.secondary)
                }
                Spacer()
                MixButton(isOpen: isMixing) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { isMixing.toggle() }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { mixHeight = $0 }
                // As far in from the side as the row's height puts it from the top: its capsule
                // concentric with the card's corner too.
                .padding(.trailing, max((Self.swatch - mixHeight) / 2, 0))
            }
            .frame(minHeight: Self.swatch)
            if isMixing {
                ColorMixer(theme: $theme)
                    .padding(18)
                    .background(Color.white.opacity(0.04), in: .rect(cornerRadius: 16, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1) }
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.15, anchor: .topTrailing).combined(with: .opacity),
                        removal: .scale(scale: 0.3, anchor: .topTrailing).combined(with: .opacity)))
            }
        }
    }
}

/// The sizes as picture cards: each the island photographed at it in the style in use; drawn where
/// there are no photographs.
struct SizePicker: View {
    @Binding var selection: IslandScale
    let style: IslandGlassStyle
    let desktop: DesktopBackdropStyle

    var body: some View {
        let photographed = IslandPhoto.image(desktop: desktop, style: style, scale: selection) != nil
        PictureChoice(options: IslandScale.allCases, selection: $selection, title: \.title,
                      filling: photographed ? IslandPhoto.size : MiniMetrics.sizePicture) { scale in
            if let photo = IslandPhoto.image(desktop: desktop, style: style, scale: scale) {
                IslandPhoto(image: photo)
            } else {
                IslandSizePicture(scale: scale)
            }
        }
    }
}

struct SurfacePicker: View {
    @Binding var selection: IslandGlassStyle
    /// The island's size in use: each style is shown at it.
    let scale: IslandScale
    /// The preview wallpaper: the style is shown over it.
    let desktop: DesktopBackdropStyle
    /// Background blur as its slider stands, while it is dragged too (`ClearBodyLive`).
    var blur = Preferences.defaultIslandBlur

    var body: some View {
        // The three share the card's whole width, as far from one another as from its edges:
        // their corners concentric with the card's.
        HStack(alignment: .top, spacing: SettingsForm.inset) {
            ForEach(IslandGlassStyle.allCases) { style in
                Button {
                    withAnimation(.spring(duration: 0.25)) { selection = style }
                } label: {
                    VStack(spacing: 7) {
                        Group {
                            // The island photographed in this style; drawn where there is no photograph.
                            if let photo = IslandPhoto.image(desktop: desktop, style: style, scale: scale) {
                                FittedPicture(drawn: IslandPhoto.size) {
                                    IslandPhoto(image: photo)
                                        .overlay {
                                            // Clear's body as Background blur and its colour make it, at once.
                                            if style == .liquidGlass { ClearBodyLive(desktop: desktop, scale: scale, blur: blur) }
                                        }
                                }
                            } else {
                                FittedPicture(drawn: SurfaceThumbnail.size) { SurfaceThumbnail(style: style) }
                            }
                        }
                            .overlay {
                                RoundedRectangle(cornerRadius: SettingsForm.pictureRadius, style: .continuous)
                                    .strokeBorder(selection == style ? Color.islandAccent : .white.opacity(0.12),
                                                  lineWidth: selection == style ? 3 : 1)
                            }
                        Text(style.title)
                            .font(.system(size: 12, weight: selection == style ? .semibold : .regular))
                            .foregroundStyle(selection == style ? .primary : SettingsPalette.secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == style ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}

/// Clear's photographed island with its body drawn again live (asked for, Dec 2): the bare desktop's
/// photograph blurred as much as Background blur says and under its colour, cut to the island's
/// photographed outline, the notch's black band over it — what the island's body is on Clear
/// (`IslandGlassStyle.plainGlass`), so a change to either shows in the picture at once. Drawn at the
/// photographed screen's size (`DemoDirector.pictureSize`) and shrunk into the picture, so the band
/// is the island's own; the blur is as many points in the picture as on the island, so it shows.
private struct ClearBodyLive: View {
    let desktop: DesktopBackdropStyle
    let scale: IslandScale
    /// Background blur (0…1), the slider's value while it is dragged.
    let blur: Double

    @Environment(AppModel.self) private var model
    @Environment(\.settingsPictureScale) private var k
    @Environment(\.settingsPictureRadius) private var radius

    var body: some View {
        if let idle = IslandPhoto.idle(desktop: desktop), let geometry = IslandPhoto.geometry[scale.rawValue] {
            let screen = DemoDirector.pictureSize
            let f = IslandPhoto.size.width * k / screen.width
            let preferences = model.preferences
            let tint = SystemAppearance.shared.glassTint
            let under = IslandGlassStyle.blurUnder(preferences.islandBlurColor?.color, tint: tint)
                ?? IslandGlassStyle.plainGlass(isDark: SystemAppearance.shared.glassIsDark, tint: tint).under
            let shape = IslandShape(bottomRadius: geometry.radius, shoulderRadius: geometry.shoulder)
            ZStack(alignment: .top) {
                ZStack {
                    Image(nsImage: idle)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: screen.width, height: screen.height)
                        // As many points in the picture as on the island (asked for, Dec 2): shrunk with
                        // the picture, 15 % (1.4 pt) was under a pixel and no change showed.
                        .blur(radius: IslandGlassStyle.backdropBlur(isDark: true, tint: tint, amount: blur) / f, opaque: true)
                    under
                }
                .frame(width: screen.width, height: screen.height, alignment: .top)
                .mask(alignment: .top) { shape.frame(width: geometry.width, height: geometry.height) }
                IslandNotchBand(width: geometry.width, notchWidth: geometry.notchWidth,
                                depth: IslandLayout.overdraw + geometry.notchHeight, notchHeight: geometry.notchHeight)
                    .frame(width: geometry.width, height: IslandLayout.overdraw + geometry.notchHeight, alignment: .top)
                    .padding(.top, -IslandLayout.overdraw)
                    .frame(width: geometry.width, height: geometry.height, alignment: .top)
                    .clipShape(shape)
            }
            .frame(width: screen.width, height: screen.height, alignment: .top)
            .scaleEffect(f, anchor: .topLeading)
            .frame(width: screen.width * f, height: screen.height * f, alignment: .topLeading)
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// The open island in one surface style over a desktop, with its widgets: glass the desktop shows
/// through, solid black, or black that clears into glass towards its foot.
private struct SurfaceThumbnail: View {
    let style: IslandGlassStyle

    @AppStorage(DesktopBackdropStyle.key) private var backdrop: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle
    /// As the other pictures (`MiniDesktop`): drawn `k` times as large as its numbers say.
    @Environment(\.settingsPictureScale) private var k
    @Environment(\.settingsPictureRadius) private var radius

    // As drawn.
    static let size = CGSize(width: 150, height: 80)
    private static let island = CGSize(width: 108, height: 40)
    private static let menuBar: CGFloat = MiniMetrics.menuBar

    var body: some View {
        let shape = IslandShape(bottomRadius: MiniMetrics.islandRadius * k, shoulderRadius: 3 * k)
        let inset = MiniMetrics.widgetInset
        let size = MiniMetrics.size(Self.size.width, Self.size.height, scale: k)
        let island = MiniMetrics.size(Self.island.width, Self.island.height, scale: k)
        ZStack(alignment: .top) {
            // The miniature (960 px) fills a picture up to 480 pt wide at 2×.
            DesktopBackdrop(style: backdrop, detail: size.width <= 480 ? .miniature : .full)
            PreviewMenuBar(height: Self.menuBar * k, notchWidth: island.width, darkText: backdrop.prefersDarkMenuBar,
                           backing: backdrop.menuBarBacking)
            if style.hasGlassSurface {
                // What the glass lets through: the same desktop, blurred, inside the island.
                DesktopBackdrop(style: backdrop, detail: .miniature)
                    .blur(radius: 5 * k)
                    .frame(width: size.width, height: size.height)
                    .mask(alignment: .top) { shape.frame(width: island.width, height: island.height) }
            }
            // As far from the island's sides and foot as from each other, their corners concentric
            // with the island's.
            MiniWidgets(width: Self.island.width - 2 * inset, height: Self.island.height - Self.menuBar - 2 * inset)
                .padding(.top, (Self.menuBar + inset) * k)
                .frame(width: island.width, height: island.height, alignment: .top)
                // A drawn stand-in for the glass: three live glass surfaces here kept ~130 MB of
                // graphics memory while General was open (measured), for a picture this small.
                .background { ThumbnailSurface(style: style, shape: shape, scale: k) }
                // The island floats over the desktop like the real one, with its soft shadow.
                .shadow(color: .black.opacity(0.35), radius: 3 * k, y: 1.5 * k)
            // The camera housing: whatever the island shows, the notch itself stays black.
            UnevenRoundedRectangle(bottomLeadingRadius: 3 * k, bottomTrailingRadius: 3 * k, style: .continuous)
                .fill(.black)
                .frame(width: MiniMetrics.notchWidth * k, height: Self.menuBar * k)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// The island's surface in a thumbnail, without live glass.
///
/// - Liquid Glass: a clear pane the (blurred) desktop shows through, with the glass's bright rim
///   all round.
/// - Black: solid, no rim.
/// - Fade: black down to about two thirds of the island, as the island wears it, clearing into
///   clear glass towards its foot, where alone the rim shows. (The island's own shade,
///   `islandSurfaceShade`, keeps its 12 pt soft edge at any size: in a picture a sixth the island's
///   size that edge was most of the island, and Fade read as a darker Liquid Glass.)
private struct ThumbnailSurface<S: Shape>: View {
    let style: IslandGlassStyle
    let shape: S
    let scale: CGFloat

    var body: some View {
        switch style {
        case .black:
            shape.fill(.black)
        case .liquidGlass:
            shape.fill(.black.opacity(0.08))
                .overlay { shape.fill(.white.opacity(0.05)) }
                .overlay { shape.stroke(.white.opacity(0.45), lineWidth: 0.6 * scale) }
        case .fade:
            shape.fill(.black.opacity(0.08))
                .overlay { shape.fill(.white.opacity(0.05)) }
                .overlay {
                    shape.stroke(.white.opacity(0.45), lineWidth: 0.6 * scale)
                        .mask { LinearGradient(stops: Self.rim, startPoint: .top, endPoint: .bottom) }
                }
                .overlay { shape.fill(LinearGradient(stops: Self.shade, startPoint: .top, endPoint: .bottom)) }
        }
    }

    /// The fade's black: whole to about two thirds of the way down, then easing out to clear at
    /// the foot (smoothstep, in steps small enough that none shows).
    private static var shade: [Gradient.Stop] {
        let start = 0.6
        return [Gradient.Stop(color: .black, location: 0)] + (0...8).map { index in
            let t = Double(index) / 8
            return Gradient.Stop(color: .black.opacity(1 - t * t * (3 - 2 * t)), location: start + (1 - start) * t)
        }
    }

    /// The rim only where the glass is clear.
    private static var rim: [Gradient.Stop] {
        [Gradient.Stop(color: .clear, location: 0.62), Gradient.Stop(color: .black, location: 1)]
    }
}

/// How long a notice stays up, 0.5–10 s in half seconds (or another range, in other steps).
struct NoticeDuration: View {
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double> = Preferences.noticeDurationRange
    var step: Double = 0.5

    var body: some View {
        LabeledContent {
            SliderValueRow(format(value), fitting: [format(range.lowerBound), format(range.upperBound)]) {
                StepSlider(Binding(get: { value }, set: { new in
                    let snapped = min(max((new / step).rounded() * step, range.lowerBound), range.upperBound)
                    if snapped != value { value = snapped }
                }), in: range, step: step)
            }
        } label: {
            InfoLabel(title, "How long the notice stays in the island before it goes (it stays while the pointer is on it).")
        }
    }

    private func format(_ seconds: Double) -> String {
        seconds.formatted(.number.precision(.fractionLength(step < 1 ? 1 : 0))) + " s"
    }
}

/// A number chosen with the system's stepper, its value beside it.
struct RowsStepper: View {
    let title: String
    let detail: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let unit: String

    var body: some View {
        LabeledContent {
            HStack(spacing: 10) {
                // The stepper stays put while the number beside it changes length.
                ReservedWidthText(label(value), fitting: [label(range.lowerBound), label(range.upperBound)])
                    .foregroundStyle(SettingsPalette.secondary)
                Stepper(title, value: $value, in: range).labelsHidden()
            }
        } label: {
            InfoLabel(title, detail)
        }
    }

    private func label(_ count: Int) -> String {
        unit.isEmpty ? "\(count)" : "\(count) \(unit)"
    }
}

/// A slider with its value in milliseconds beside it, snapped to 10 ms (a slow drag does not
/// rewrite the same default dozens of times).
struct DurationSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let set: (Double) -> Void

    var body: some View {
        SliderValueRow(SettingsFormat.hoverDelay(value),
                       fitting: [SettingsFormat.hoverDelay(range.lowerBound), SettingsFormat.hoverDelay(range.upperBound)]) {
            StepSlider(Binding(get: { value }, set: { new in
                let snapped = (new * 100).rounded() / 100
                if snapped != value { set(snapped) }
            }), in: range, step: 0.01)
        }
    }
}

/// One picture centred in a row, `enlarged` times as wide as each of `columns` pictures sharing
/// the row `gap` apart would be (General's opening picture against Appearance's three), at its
/// aspect ratio.
struct CenteredColumn: Layout {
    let columns: CGFloat
    let gap: CGFloat
    let enlarged: CGFloat
    let aspect: CGFloat

    private func size(_ width: CGFloat) -> CGSize {
        let w = min(width, (width - (columns - 1) * gap) / columns * enlarged)
        return CGSize(width: w, height: w / aspect)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 480
        return CGSize(width: width, height: size(width).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let shown = size(bounds.width)
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX - shown.width / 2, y: bounds.minY), proposal: ProposedViewSize(shown))
        }
    }
}

/// A 0…1 setting's slider shown in whole percents, written at every step (as `DurationSlider`), so
/// the picture above it follows.
struct PercentSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let set: (Double) -> Void

    private static func text(_ value: Double) -> String { value.formatted(.percent.precision(.fractionLength(0))) }

    var body: some View {
        SliderValueRow(Self.text(value), fitting: [Self.text(range.lowerBound), Self.text(range.upperBound)]) {
            StepSlider(Binding(get: { value }, set: { new in
                let snapped = min(max((new * 100).rounded() / 100, range.lowerBound), range.upperBound)
                if snapped != value { set(snapped) }
            }), in: range, step: 0.01)
        }
    }
}

/// A slider with its value beside it, written when let go: while it is dragged only `draft` moves
/// (a picture can follow that), so a drag does not rewrite the setting and everything that observes
/// it at every step. Clicks and keys write at once.
struct ValueSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String
    @Binding var draft: Double?
    let set: (Double) -> Void

    @State private var isSliding = false

    var body: some View {
        let shown = draft ?? value
        SliderValueRow(format(shown), fitting: [format(range.lowerBound), format(range.upperBound), format(1)]) {
            StepSlider(Binding(get: { shown }, set: { new in
                let snapped = min(max((new / step).rounded() * step, range.lowerBound), range.upperBound)
                guard snapped != shown else { return }
                if isSliding { draft = snapped } else { set(snapped) }
            }), in: range, step: step) { editing in
                isSliding = editing
                if !editing, let draft {
                    set(draft)
                    self.draft = nil
                }
            }
        }
    }
}

/// A Settings row's slider with its value beside it, laid out alike on every row (asked for, Dec
/// 14: Hover delay's track started further right than Close delay's, its "800 ms" being narrower
/// than "1,000 ms"): the track always `trackWidth` wide, then the value in its column
/// (`ReservedWidthText`), as wide on every row and against its right edge — so every track of a
/// page starts and ends at the same place.
struct SliderValueRow<Track: View>: View {
    let text: String
    let fitting: [String]
    let track: Track

    init(_ text: String, fitting: [String], @ViewBuilder track: () -> Track) {
        self.text = text
        self.fitting = fitting
        self.track = track()
    }

    var body: some View {
        HStack(spacing: SettingsSliderMetrics.valueGap) {
            track
                .labelsHidden()
                .tint(Color.islandAccent)
                .frame(width: SettingsSliderMetrics.trackWidth)
            ReservedWidthText(text, fitting: fitting)
                .foregroundStyle(SettingsPalette.secondary)
        }
    }
}

nonisolated enum SettingsSliderMetrics {
    /// Every Settings row's track.
    static let trackWidth: CGFloat = 240
    /// Between a track and its value.
    static let valueGap: CGFloat = 10
    /// The value column holds at least this, the widest a row usually reads ("1,500 ms"), so rows
    /// whose values are shorter keep the same column.
    static let columnSample = "1,500 ms"
}

/// A value beside a slider or a stepper, as wide as the widest it can read: sized by the text on
/// show, "1,500 ms" pushed the slider shorter than "120 ms" did, so the slider changed length
/// under the pointer while it was being dragged.
struct ReservedWidthText: View {
    let text: String
    let fitting: [String]

    init(_ text: String, fitting: [String]) {
        self.text = text
        self.fitting = fitting
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            // The column: as wide on every row (`SliderValueRow`), whatever this row's values.
            Text(SettingsSliderMetrics.columnSample).hidden()
            ForEach(Array(fitting.enumerated()), id: \.offset) { _, sample in
                Text(sample).hidden()
            }
            Text(text)
        }
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
    }
}

// MARK: - Activities

struct ActivitiesSettingsPage: View {
    @Environment(AppModel.self) private var model
    @State private var nowPlayingWidthDraft: Double?
    @State private var trackTitleSizeDraft: Double?

    /// "−10 %", "Usual", "+20 %".
    private static func widthChange(_ value: Double) -> String {
        let percent = Int(((value - 1) * 100).rounded())
        return percent == 0 ? String(localized: "Usual") : percent < 0 ? "−\(-percent) %" : "+\(percent) %"
    }

    var body: some View {
        @Bindable var preferences = model.preferences
        Form {
            Section("Now Playing") {
                // The switch, its picture, then its options, folded away while it is off.
                let nowPlaying = preferences.showNowPlaying
                Toggle(isOn: $preferences.showNowPlaying) {
                    InfoLabel("Show what's playing", "The cover beside the notch and moving level bars while something plays, with the playback controls when the island opens.")
                }
                SettingPictureRow { NowPlayingPicture(width: nowPlayingWidthDraft ?? preferences.nowPlayingWidth) }
                Toggle(isOn: $preferences.showWebMedia) {
                    InfoLabel("Browser and video playback", "YouTube and other videos in Safari and other browsers, and video apps like QuickTime or IINA. Read only while one of them is open, to save battery; Music and Spotify always report on their own.")
                }
                .settingsFolded(!nowPlaying)
                LabeledContent {
                    ValueSlider(value: preferences.nowPlayingWidth, range: Preferences.nowPlayingWidthRange, step: 0.01,
                                format: Self.widthChange, draft: $nowPlayingWidthDraft) { preferences.nowPlayingWidth = $0 }
                } label: {
                    InfoLabel("Width", "How far the cover and the music bars sit from the notch: from a tenth closer to a fifth further out than usual.")
                }
                .settingsFolded(!nowPlaying)
                Picker(selection: $preferences.musicBars) {
                    ForEach(MusicBarsStyle.allCases) { Text($0.title).tag($0) }
                } label: {
                    InfoLabel("Music bars on battery", "Follow the Music: the bars move with what is playing — they listen to the Mac's sound (System Audio Recording; macOS shows a purple dot meanwhile). Nothing is recorded or kept. Animation: a set animation, nothing is listened to, the least energy.")
                }
                .choiceBar()
                .settingsFolded(!nowPlaying)
                Picker(selection: $preferences.musicBarsOnPower) {
                    ForEach(MusicBarsStyle.allCases) { Text($0.title).tag($0) }
                } label: {
                    InfoLabel("Music bars on the charger", "The same choice while the Mac is charging (a Mac without a battery always uses this one).")
                }
                .choiceBar()
                .settingsFolded(!nowPlaying)
                Toggle(isOn: $preferences.musicBarsContinuousOnPower) {
                    InfoLabel("Listen more often while charging", "On battery the bars listen 2 seconds in every 8 to save energy. On the charger they listen 0.8 seconds in every 1.8, so they follow the music closely.")
                }
                .disabled(preferences.musicBarsOnPower != .followMusic)
                .settingsFolded(!nowPlaying)
            }

            Section("New Track") {
                // The switch, its picture, then its options, folded away while it is off.
                let shown = preferences.showNowPlaying && preferences.trackTitle
                Toggle(isOn: $preferences.trackTitle) {
                    InfoLabel("Show the new title", "When the next song or video starts, the pill drops a little lower and wider with its title in the colour of its cover. Title: the title alone, in one line. Details: a little larger, the whole title over the artist and the album. A line too long for it stands still for half a second, then glides through.")
                }
                .disabled(!preferences.showNowPlaying)
                Text("Needs Now Playing in Live Activities, which tells the island what is playing.")
                    .font(.caption)
                    .foregroundStyle(SettingsPalette.secondary)
                    .settingsFolded(preferences.showNowPlaying)
                PictureChoice(options: TrackTitleStyle.allCases, selection: $preferences.trackTitleStyle, title: \.title,
                              filling: IslandPhoto.activitySize) { style in
                    TrackTitlePicture(size: trackTitleSizeDraft ?? preferences.trackTitleSize,
                                      duration: preferences.trackTitleDuration, style: style)
                }
                .padding(.vertical, SettingsForm.cardRadius - SettingsForm.inset - 10)
                .disabled(!shown)
                .opacity(shown ? 1 : 0.5)
                LabeledContent {
                    ValueSlider(value: preferences.trackTitleSize, range: Preferences.trackTitleSizeRange, step: 0.01,
                                format: Self.widthChange, draft: $trackTitleSizeDraft) { preferences.trackTitleSize = $0 }
                } label: {
                    InfoLabel("Size", "How large the title and the room round it are: from a fifth smaller to a third larger than usual.")
                }
                .settingsFolded(!shown)
                NoticeDuration(title: "Shown for", value: $preferences.trackTitleDuration)
                    .settingsFolded(!shown)
                Toggle(isOn: $preferences.trackTitleBrowsers) {
                    InfoLabel("Browser videos too", "Also for YouTube and other videos and music playing in Safari, Chrome and other browsers. Off: only apps like Music and Spotify show the new title.")
                }
                .settingsFolded(!shown)
                Toggle(isOn: $preferences.trackTitleQuietsMusic) {
                    InfoLabel("Turn off Music's song notification", "While the island shows new titles, the notification Music shows itself at every song change is turned off (Music ▸ Settings ▸ General ▸ When song changes), so the song does not appear twice. Turning this or the new title off puts Music's own setting back as it was.")
                }
                .settingsFolded(!shown)
            }

            LyricsSettingsSection()

            Section("AirPods") {
                Toggle(isOn: $preferences.showAirPods) {
                    InfoLabel("Show AirPods connecting", "When AirPods (or other Bluetooth headphones) connect: their picture, name and the batteries of each earbud and the case.")
                }
                SettingPictureRow { ActivityPicture(activity: .airPods) { AirPodsPicture() } }
            }

            Section("Volume and Brightness") {
                Toggle(isOn: $preferences.showLevelHUD) {
                    InfoLabel("Show volume and brightness changes", "Changing the volume or the brightness shows it in the island.")
                }
                PictureChoice(options: LevelHUDStyle.allCases, selection: $preferences.levelStyle, title: \.title) { style in
                    ActivityPicture(activity: style == .banner ? .volumeBanner : .volumePill) { LevelStylePicture(style: style) }
                }
                .padding(.vertical, SettingsForm.cardRadius - SettingsForm.inset - 10)
                .disabled(!preferences.showLevelHUD)
                .opacity(preferences.showLevelHUD ? 1 : 0.5)
                NoticeDuration(title: "Shown for", value: $preferences.levelDuration)
                    .settingsFolded(!preferences.showLevelHUD)
                if preferences.showLevelHUD, !model.permissions.accessibilityTrusted {
                    LabeledContent {
                        Button("Open System Settings") { model.permissions.promptOrOpenAccessibilitySettings() }
                    } label: {
                        StatusLabel(title: "Accessibility access needed", tone: .attention)
                    }
                }
            }

            // Desktop Macs have no battery, so there is nothing to alert about. (Read on its own:
            // the whole power state changed at every percent and redrew this page, kept unseen.)
            if model.power.hasBattery {
                Section("Battery") {
                    Toggle(isOn: $preferences.showPowerAlerts) {
                        InfoLabel("Power alerts", "Charger connected or removed, fully charged, and low battery at 20, 10 and 5 %.")
                    }
                    SettingPictureRow { ActivityPicture(activity: .power) { PowerPicture() } }
                    NoticeDuration(title: "Shown for", value: $preferences.powerDuration)
                        .settingsFolded(!preferences.showPowerAlerts)
                }
            }

            lowerSections(preferences: preferences)
        }
    }

    /// Displays and the sections under it.
    @ViewBuilder private func lowerSections(@Bindable preferences: Preferences) -> some View {
        CalendarSettingsSection()
        AgentSettingsSection()
        LockScreenSettingsSection()
        DisplaysSettingsSection()

        Section("Shelf and Timer") {
            Toggle(isOn: $preferences.shelfEnabled) {
                InfoLabel("Shelf", "Drag files, links, pictures or text onto the notch to keep them at hand, then drag them out or AirDrop them. Right-click a file for Quick Look, Show in Finder, Copy and Move To Folder. Pick two or more PDFs with ⌘-click to combine them.")
            }
            Toggle(isOn: $preferences.shelfShowsCount) {
                InfoLabel("Show count in the closed notch", "While files wait on the shelf, a tray and how many sit beside the notch. Point at it to open the shelf.")
            }
            .settingsFolded(!preferences.shelfEnabled)
            Picker(selection: $preferences.shelfClearing) {
                ForEach(ShelfClearing.allCases) { Text($0.title).tag($0) }
            } label: {
                InfoLabel("Remove files", "When files leave the shelf by themselves. The files stay where they are; only those made from dropped text, links and pictures are deleted.")
            }
            .settingsFolded(!preferences.shelfEnabled)
            .onChange(of: preferences.shelfClearing) { model.clearExpiredShelfFiles() }
            Toggle(isOn: $preferences.timerSound) {
                InfoLabel("Play a sound when a timer ends", "The timer's alert sound plays with the notice in the island.")
            }
        }

        Section("Window Anchor") {
            Toggle(isOn: $preferences.anchorEnabled) {
                InfoLabel("Anchor a window under the notch", "Holds another app's window centred under the notch: moved, it goes back; resized, it stays centred at its new size; dragged well away, zoomed or closed, it is let go. From the menu bar item, Spotlight (\u{201C}Anchor Front Window\u{201D}) or by dragging it just under the notch. On the window, the pointer at its top brings a tab: drag it up to take the window up to the screen's top. Needs Accessibility and Screen Recording.")
            }
            AnchorSizeEditor(size: $preferences.anchorSize, screen: model.anchorScreenForSettings, onTop: preferences.anchorMirror,
                             isRaised: preferences.anchorRaised)
                .disabled(!preferences.anchorEnabled)
                .opacity(preferences.anchorEnabled ? 1 : 0.5)
            if preferences.anchorEnabled, !model.permissions.accessibilityTrusted {
                LabeledContent {
                    Button("Open System Settings") { model.permissions.promptOrOpenAccessibilitySettings() }
                } label: {
                    StatusLabel(title: "Accessibility access needed", tone: .attention)
                }
            }
            if preferences.anchorEnabled, preferences.anchorMirror, !model.anchorMirror.isAllowed {
                LabeledContent {
                    Button("Open System Settings") { AnchorMirror.openSettings() }
                } label: {
                    StatusLabel(title: "Screen Recording access needed", tone: .attention)
                }
            }
        }
    }
}

/// Live Activities ▸ Displays: which screen the island lives on and the notice a monitor plugged in
/// brings; ▸ Screens Without a Notch: the line that stands for the island at rest there.
private struct DisplaysSettingsSection: View {
    @Environment(AppModel.self) private var model
    @State private var lengthDraft: Double?
    @State private var thicknessDraft: Double?
    @State private var opacityDraft: Double?

    var body: some View {
        @Bindable var preferences = model.preferences
        let choices = model.displayChoices(includesAutomatic: true)
        Section("Displays") {
            Picker(selection: Binding {
                IslandScreenPicker.selection(in: choices, current: preferences.islandScreen)
            } set: { preferences.islandScreen = $0 }) {
                ForEach(choices, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            } label: {
                InfoLabel("Show the island on", "Automatic: the MacBook's screen with its notch, or the screen with the menu bar. MacBook: the Mac's own screen while it is open. A monitor: that one while it is connected, else any monitor. Kept until changed here or in the notice. Changed here, the island moves once Settings closes.")
            }
            // Up to four fit side by side; more monitors make a menu.
            .modifier(ChoiceBarUpTo(count: choices.count, limit: 4))
            Toggle(isOn: $preferences.displayNotice) {
                InfoLabel("Ask when a display connects", "Plugging the Mac into a monitor brings a notice in the notch with the screens in a bar: pick where the island lives.")
            }
            NoticeDuration(title: "Shown for", value: $preferences.displayNoticeDuration,
                           range: Preferences.displayNoticeRange, step: 1)
                .settingsFolded(!preferences.displayNotice)
        }
        Section("Screens Without a Notch") {
            Toggle(isOn: $preferences.restLine.isShown) {
                InfoLabel("Line where the island rests", "On a monitor or a MacBook without a notch (MacBook Air M1, MacBook Neo), a faint grey line at the top of the screen shows where the island comes out while nothing plays. Off: nothing at all.")
            }
            // The line as the sliders below have it, while they are dragged too.
            SettingPictureRow {
                RestLinePicture(line: RestLine(isShown: preferences.restLine.isShown,
                                               length: lengthDraft ?? preferences.restLine.length,
                                               thickness: thicknessDraft ?? preferences.restLine.thickness,
                                               opacity: opacityDraft ?? preferences.restLine.opacity))
            }
            LabeledContent {
                ValueSlider(value: preferences.restLine.length, range: RestLine.lengthRange, step: 2,
                            format: { "\(Int($0)) pt" }, draft: $lengthDraft) { preferences.restLine.length = $0 }
            } label: {
                InfoLabel("Length", "How long the line is, in points.")
            }
            .settingsFolded(!preferences.restLine.isShown)
            LabeledContent {
                ValueSlider(value: preferences.restLine.thickness, range: RestLine.thicknessRange, step: 0.5,
                            format: { $0.formatted(.number.precision(.fractionLength(1))) + " pt" },
                            draft: $thicknessDraft) { preferences.restLine.thickness = $0 }
            } label: {
                InfoLabel("Thickness", "How thick the line is; its ends are round.")
            }
            .settingsFolded(!preferences.restLine.isShown)
            LabeledContent {
                ValueSlider(value: preferences.restLine.opacity, range: RestLine.opacityRange, step: 0.05,
                            format: { IslandFormat.percent($0) }, draft: $opacityDraft) { preferences.restLine.opacity = $0 }
            } label: {
                InfoLabel("Visibility", "How much of the grey shows: low, it is barely there.")
            }
            .settingsFolded(!preferences.restLine.isShown)
        }
    }
}

/// The choice bar while the choices fit in one, else the system's menu.
private struct ChoiceBarUpTo: ViewModifier {
    let count: Int
    let limit: Int

    func body(content: Content) -> some View {
        if count <= limit {
            content.choiceBar()
        } else {
            content.pickerStyle(.menu)
        }
    }
}

// MARK: - Spotlight (the assistant, called Siri in the code)

/// The switch that puts NotchIsland's Spotlight in place of macOS's, said plainly beside it: which
/// one the keys open now, and that switching it off brings macOS's back.
private struct SpotlightChoiceLabel: View {
    let isOn: Bool
    let shortcut: SiriShortcut

    private var replaces: Bool { shortcut == .commandSpace }

    private var title: String {
        replaces ? "Replace macOS Spotlight" : "Open Spotlight with \(shortcut.title)"
    }

    private var summary: String {
        switch (isOn, replaces) {
        case (true, true):
            "On: \(shortcut.title) opens NotchIsland's Spotlight in the notch instead of macOS's. Switch it off to have \(shortcut.title) open macOS's Spotlight again."
        case (false, true):
            "Off: \(shortcut.title) opens macOS's own Spotlight. Switch it on to open NotchIsland's Spotlight in the notch instead."
        case (true, false):
            "On: \(shortcut.title) opens NotchIsland's Spotlight in the notch; ⌘ Space still opens macOS's. Switch it off to leave only macOS's."
        case (false, false):
            "Off: only macOS's Spotlight, on ⌘ Space. Switch it on to open NotchIsland's Spotlight with \(shortcut.title)."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            InfoLabel(title, "Needs Accessibility and Input Monitoring, which let NotchIsland see the shortcut before the system does (About ▸ Permissions).")
                .font(.headline)
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(SettingsPalette.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}

struct SiriSettingsPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var preferences = model.preferences
        let siri = preferences.siri
        let intelligence = Self.intelligenceStatus
        let intelligenceAvailable = if case .available = SystemLanguageModel.default.availability { true } else { false }
        Form {
            // Which Spotlight the keys open, first and set apart: this switch is how macOS's own
            // comes back (asked for: it read as one setting among the others).
            Section {
                Toggle(isOn: $preferences.commandSpaceOpensSiri) {
                    SpotlightChoiceLabel(isOn: preferences.commandSpaceOpensSiri, shortcut: siri.shortcut)
                }
                if preferences.commandSpaceOpensSiri, case .failed(let reason) = model.commandSpaceState {
                    LabeledContent {
                        Button("Show Permissions") { model.settingsPane = .about }
                    } label: {
                        StatusLabel(title: reason, tone: .attention)
                    }
                } else if preferences.commandSpaceOpensSiri, case .needsPermission = model.commandSpaceState {
                    LabeledContent {
                        Button("Show Permissions") { model.settingsPane = .about }
                    } label: {
                        StatusLabel(title: String(localized: "Accessibility access needed"), tone: .attention)
                    }
                }
                Picker(selection: $preferences.siri.shortcut) {
                    ForEach(SiriShortcut.allCases) { Text($0.title).tag($0) }
                } label: {
                    InfoLabel("Shortcut", "The keys that open Spotlight: Space with Command, Option or Control. ⌘Space replaces the system's search; the others leave it where it is.")
                }
                .choiceBar()
                .settingsFolded(!preferences.commandSpaceOpensSiri)
            } header: {
                Text("Spotlight in the Notch")
            }

            SpotlightWindowSection(settings: $preferences.siri)

            SpotlightGallerySection(settings: $preferences.siri)

            Section {
                LabeledContent {
                    DurationSlider(value: siri.searchDelay, range: SiriSettings.searchDelayRange) {
                        preferences.siri.searchDelay = $0
                    }
                } label: {
                    InfoLabel("Search after typing", "How long Spotlight waits after a key before it searches. 0 ms searches on every key; a longer wait searches once you pause, which is lighter on the Mac.")
                }
                Picker(selection: $preferences.siri.matching) {
                    ForEach(SiriMatching.allCases) { Text($0.title).tag($0) }
                } label: {
                    InfoLabel("Matching", Self.matchingDetail(siri.matching))
                }
                .choiceBar()
                RowsStepper(title: "Results of each kind", detail: "How many apps and how many files a search lists. Commands, System Settings panes, windows and emoji: up to two of each.",
                            value: $preferences.siri.resultsPerKind, range: SiriSettings.resultsRange, unit: "")
            } header: {
                Text("Search")
            }

            ClipboardSettingsSection(settings: $preferences.siri)

            Section("Answers") {
                LabeledContent {
                    StatusLabel(title: intelligence.title, tone: intelligence.tone)
                } label: {
                    InfoLabel("Apple Intelligence", intelligence.detail)
                }
                Toggle(isOn: $preferences.siri.usesIntelligence) {
                    InfoLabel("Answer with Apple Intelligence", "Questions are answered right in the notch, on this Mac. Off, they go to the web or ChatGPT.")
                }
                .disabled(!intelligenceAvailable)
                Picker(selection: $preferences.siri.answerLength) {
                    ForEach(SiriAnswerLength.allCases) { Text($0.title).tag($0) }
                } label: {
                    InfoLabel("Answer length", "Brief: a few sentences. Detailed: a fuller answer, in paragraphs or a list where it helps.")
                }
                .choiceBar()
                .disabled(!intelligenceAvailable)
                .settingsFolded(!siri.usesIntelligence)
                Picker(selection: $preferences.siri.searchEngine) {
                    ForEach(SiriSearchEngine.allCases) { Text($0.title).tag($0) }
                } label: {
                    InfoLabel("Search the web with", "Where \u{201C}Search the Web\u{201D} opens your question.")
                }
                Toggle(isOn: $preferences.siri.offersChatGPT) {
                    InfoLabel("Offer ChatGPT", "An \u{201C}Ask ChatGPT\u{201D} row that opens your question at chatgpt.com.")
                }
            }
        }
        .onChange(of: preferences.siri.shortcut) { _, shortcut in
            model.siriShortcutChanged(shortcut)
        }
    }

    private static func matchingDetail(_ matching: SiriMatching) -> String {
        switch matching {
        case .wordStart: "A word of the name starts with what you type: “saf” finds Safari."
        case .anywhere: "Anywhere in the name: “far” finds Safari."
        case .fuzzy: "The letters in order, gaps allowed: “sfr” finds Safari. Forgives typos and shorthand."
        }
    }

    private static var intelligenceStatus: SettingsFormat.Status {
        switch SystemLanguageModel.default.availability {
        case .available:
            SettingsFormat.Status(title: "Available", detail: "Questions are answered on this Mac, privately. Return asks when you type a question.", tone: .ok)
        case .unavailable(let reason):
            SettingsFormat.Status(title: "Unavailable",
                                  detail: "Questions go to ChatGPT or the web instead (\(String(describing: reason))).",
                                  tone: .neutral)
        }
    }
}

// MARK: - About

/// The app, what it may access (and why), and its data.
/// The newest version: looked up when About opens; one click downloads it, checks it, installs it
/// in place and reopens NotchIsland (`AppUpdater`).
private struct UpdateSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let updater = model.updater
        Section {
            if let from = updater.updatedFrom {
                Label("Updated from \(from) to \(updater.current). Your settings and permissions were kept.", systemImage: "sparkles")
                    .foregroundStyle(.primary)
            }
            if ReleaseNotes.current.version == updater.current {
                LabeledContent("What this version brought") {
                    Button("What's New") { model.openWhatsNewFromSettings() }
                }
            }
            LabeledContent {
                Button("Take the Tour") { model.startTour() }
            } label: {
                // A beta (Dec 1): it never comes by itself, only from here.
                HStack(spacing: 6) {
                    Text("A tour of the settings, step by step")
                    BetaBadge()
                }
            }
            switch updater.state {
            case .idle, .checking:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Looking for a new version…").foregroundStyle(SettingsPalette.secondary)
                }
            case .upToDate:
                LabeledContent {
                    Button("Check Again") { Task { await updater.check() } }
                } label: {
                    Label("NotchIsland \(updater.current) is the newest version", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.primary)
                }
            case .available(let release):
                HStack(alignment: .center, spacing: 14) {
                    AppMark(side: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("NotchIsland \(release.version) is available").font(.headline)
                        Text("You have \(updater.current). It installs itself and reopens in a few seconds; settings and permissions stay.")
                            .font(.callout)
                            .foregroundStyle(SettingsPalette.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    Button("Update Now") { Task { await updater.install(release) } }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.vertical, 4)
                notes(release)
            case .downloading(let release, let progress):
                progressRow(title: "Downloading \(release.version)…", progress: progress,
                            detail: progress.map { "\(Int(($0 * 100).rounded())) %" })
            case .installing(let release, let step):
                progressRow(title: "Installing \(release.version)", progress: nil, detail: step)
            case .relaunching(let release):
                progressRow(title: "\(release.version) is installed", progress: 1, detail: String(localized: "Reopening NotchIsland…"))
            case .differentSigner(let release, _):
                VStack(alignment: .leading, spacing: 8) {
                    Label("\(release.version) is signed differently from this copy", systemImage: "exclamationmark.shield.fill")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("It is intact and comes from NotchIsland's GitHub releases, but macOS will see it as a new app: Accessibility, Input Monitoring and the others have to be allowed again after it opens (About shows each one).")
                        .font(.callout)
                        .foregroundStyle(SettingsPalette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        Button("Cancel") { updater.cancel() }
                        Button("Install Anyway") { Task { await updater.installAnyway() } }
                            .buttonStyle(.glassProminent)
                    }
                }
            case .manual(let release, let file):
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(release.version) could not replace this copy, so it is open in Finder.").font(.headline)
                    Text("1. Quit NotchIsland.\n2. In the Finder window, drag NotchIsland onto Applications and choose Replace.\n3. Open NotchIsland from Applications.")
                        .foregroundStyle(SettingsPalette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                    Spacer()
                    Button("Quit NotchIsland") { NSApp.terminate(nil) }
                        .buttonStyle(.glassProminent)
                        .keyboardShortcut(.defaultAction)
                }
            case .failed(let message):
                LabeledContent {
                    Button("Try Again") { Task { await updater.check() } }
                } label: {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.primary)
                }
            }
        } header: {
            Text("Updates")
        } footer: {
            Text("Downloaded from NotchIsland's GitHub releases. Before installing, NotchIsland checks that the new copy is intact and signed exactly as this one, which is what lets macOS keep its permissions.")
        }
        .task { if updater.state == .idle { await updater.check() } }
    }

    private func progressRow(title: String, progress: Double?, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if let detail {
                    Text(detail)
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(SettingsPalette.secondary)
                }
            }
            if let progress {
                ProgressView(value: progress).progressViewStyle(.linear)
            } else {
                ProgressView().progressViewStyle(.linear)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private func notes(_ release: AppUpdater.Release) -> some View {
        if !release.notes.isEmpty {
            DisclosureGroup("What's New") {
                Text(Self.notes(release.notes))
                    .font(.callout)
                    .foregroundStyle(SettingsPalette.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
    }

    /// The release notes, Markdown as far as a text view shows it (bold, links), headings as bold
    /// lines; at most the first 40 lines.
    static func notes(_ markdown: String) -> AttributedString {
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false).prefix(40).map { line -> String in
            line.hasPrefix("## ") ? "**\(line.dropFirst(3))**" : String(line)
        }
        let text = lines.joined(separator: "\n")
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

struct AboutSettingsPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            UpdateSection()

            FeedbackSection()

            PermissionsSection()

            DiagnosticsSection()
        }
    }
}

// MARK: - Shared

/// A status word with a meaningful system colour on the symbol only; the text stays primary.
struct StatusLabel: View {
    let title: String
    let tone: SettingsFormat.Tone

    var body: some View {
        Label {
            Text(title)
        } icon: {
            switch tone {
            case .ok: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            case .attention: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            case .neutral: Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
            }
        }
    }
}

/// A small "Beta" mark beside a setting that is still being finished.
struct BetaBadge: View {
    var body: some View {
        Text("Beta")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(.quaternary, in: .capsule)
            .accessibilityLabel("Beta")
    }
}

/// Spotlight ▸ Clipboard: what it keeps, for how long, and the apps it leaves alone.
private struct ClipboardSettingsSection: View {
    @Binding var settings: SiriSettings

    var body: some View {
        Section {
            Toggle(isOn: $settings.showsClipboard) {
                InfoLabel("Clipboard history", "What you copy, in Spotlight's Clipboard (⌘4): text with its formatting, pictures and files. Return pastes, ⌥Return pastes plain text, ⌘P pins, ⌘O opens a link, ⌘S puts it on the shelf, ⌘⌫ forgets it. Password managers' copies are never kept.")
            }
            Group {
                Toggle(isOn: $settings.clipboardKeepsImages) {
                    InfoLabel("Keep pictures", "Copied pictures and screenshots too, the last \(ClipboardHistory.imageLimit).")
                }
                Picker(selection: $settings.clipboardForgetDays) {
                    ForEach(SiriSettings.clipboardForgetChoices, id: \.self) { days in
                        Text(Self.forgetTitle(days)).tag(days)
                    }
                } label: {
                    InfoLabel("Forget copies", "Older copies are removed. Pinned ones always stay.")
                }
                LabeledContent {
                    Button("Add App") { addApp() }
                } label: {
                    InfoLabel("Ignored apps", "Nothing copied in these apps is kept.")
                }
                ForEach(settings.clipboardIgnoredApps, id: \.self) { id in
                    LabeledContent {
                        Button("Remove", systemImage: "minus.circle") {
                            settings.clipboardIgnoredApps.removeAll { $0 == id }
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                    } label: {
                        IgnoredAppLabel(bundleID: id)
                    }
                }
            }
            .settingsFolded(!settings.showsClipboard)
        } header: {
            Text("Clipboard")
        }
    }

    static func forgetTitle(_ days: Int) -> String {
        switch days {
        case 0: String(localized: "Never")
        case 1: String(localized: "After a Day")
        case 7: String(localized: "After a Week")
        default: String(localized: "After \(days) Days")
        }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(filePath: "/Applications")
        panel.prompt = String(localized: "Ignore")
        // As high as Settings, which lies over the island: at an ordinary window's level it opened under it.
        panel.level = NSWindow.Level(rawValue: IslandPanel.restingLevel.rawValue + 1)
        let island = NSApp.keyWindow
        panel.begin { response in
            island?.makeKey()
            guard response == .OK else { return }
            let ids = panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
            for id in ids where !settings.clipboardIgnoredApps.contains(id) { settings.clipboardIgnoredApps.append(id) }
        }
    }
}

/// An ignored app: its icon and name (its bundle identifier when it is not installed).
private struct IgnoredAppLabel: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack(spacing: Metrics.Spacing.small) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
                    .resizable()
                    .frame(width: 18, height: 18)
            }
            Text(url.map { FileManager.default.displayName(atPath: $0.path(percentEncoded: false)) } ?? bundleID)
        }
    }
}
