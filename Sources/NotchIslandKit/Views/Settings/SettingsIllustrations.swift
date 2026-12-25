import SwiftUI

// Small pictures for the settings that change how the island looks (General, Live Activities),
// drawn like the Surface cards: a desktop with its menu bar and the island at the notch. And the
// ⓘ that explains a setting when the pointer rests on it.

// MARK: - Info

/// A setting's title with an ⓘ after it; resting the pointer on the ⓘ opens a small window that
/// explains the setting.
struct InfoLabel: View {
    let title: String
    let info: String

    init(_ title: String, _ info: String) {
        self.title = title
        self.info = info
    }

    var body: some View {
        HStack(spacing: 5) {
            Text(title)
            InfoHint(info)
        }
    }
}

/// The ⓘ itself. The explanation opens after a short rest (a pointer passing by does not flash
/// it) and stays while the pointer is on the ⓘ or on the explanation.
struct InfoHint: View {
    let text: String

    init(_ text: String) { self.text = text }

    @State private var overIcon = false
    @State private var overPopover = false
    @State private var isShown = false

    var body: some View {
        Image(systemName: "info.circle")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isShown ? AnyShapeStyle(Color.islandAccent) : AnyShapeStyle(SettingsPalette.secondary))
            .contentShape(.circle)
            .onHover { overIcon = $0 }
            // Only shown by a click, never taken away: the pointer coming to it has opened it by then, and the
            // click meant to open it closed it.
            .onTapGesture { isShown = true }
            .popover(isPresented: $isShown, arrowEdge: .top) {
                Text(text)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 260, alignment: .leading)
                    .padding(12)
                    .onHover { overPopover = $0 }
            }
            .task(id: overIcon || overPopover) {
                let hovering = overIcon || overPopover
                try? await Task.sleep(for: .milliseconds(hovering ? 250 : 200))
                guard !Task.isCancelled else { return }
                if isShown != hovering { isShown = hovering }
            }
            .accessibilityLabel(Text("About \(text)"))
    }
}

// MARK: - Pictures

/// A desktop in miniature, as this Mac shows it: the preview wallpaper the user chose (General ▸
/// Preview Wallpaper, their own desktop unless they picked another), the menu bar with its menus,
/// status items and clock, the camera housing, and whatever hangs from the notch.
///
/// Its sizes, and everything drawn in it, are given as drawn at a 150 pt wide desktop and shown
/// `settingsPictureScale` times as large: the page takes the pictures as large as its width has
/// room for. Drawn at that size, not enlarged: an enlarged picture's text is a blurred bitmap.
struct MiniDesktop<Content: View>: View {
    var width: CGFloat = 150
    var height: CGFloat = 94
    @ViewBuilder var content: Content

    @AppStorage(DesktopBackdropStyle.key) private var style: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle
    @Environment(\.settingsPictureScale) private var k
    @Environment(\.settingsPictureRadius) private var radius

    var body: some View {
        let size = MiniMetrics.size(width, height, scale: k)
        ZStack(alignment: .top) {
            // A picture this small needs no more than the miniature (960 px: up to 480 pt wide at 2×).
            DesktopBackdrop(style: style, detail: size.width <= 480 && size.height <= 480 ? .miniature : .full)
            PreviewMenuBar(height: MiniMetrics.menuBar * k, notchWidth: (MiniMetrics.notchWidth + 14) * k,
                           darkText: style.prefersDarkMenuBar,
                           backing: style.menuBarBacking)
            content
                // The island floats over the desktop like the real one, with its soft shadow.
                .shadow(color: .black.opacity(0.35), radius: 3 * k, y: 1.5 * k)
            // The camera housing: whatever the island shows, the notch itself stays black.
            UnevenRoundedRectangle(bottomLeadingRadius: 3 * k, bottomTrailingRadius: 3 * k, style: .continuous)
                .fill(.black)
                .frame(width: MiniMetrics.notchWidth * k, height: MiniMetrics.menuBar * k)
        }
        .frame(width: size.width, height: size.height)
        // Its corners stay as they are at any size: concentric with the card's.
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

nonisolated enum MiniMetrics {
    static let menuBar: CGFloat = 12
    static let notchWidth: CGFloat = 34
    /// Real island points to picture points.
    static let scale: CGFloat = 0.17
    /// The open island's lower corners in a picture, and how far its widgets sit in from its
    /// sides and its foot (and from one another): the widgets' corners are the island's less
    /// that inset, concentric with them, as on the island itself (28 pt, 20 pt and 8 pt there).
    static let islandRadius: CGFloat = 8
    static let widgetInset: CGFloat = 4

    /// A picture's size on the page.
    static func size(_ width: CGFloat, _ height: CGFloat, scale: CGFloat) -> CGSize {
        CGSize(width: width * scale, height: height * scale)
    }

    /// A row of five pictures as drawn (`sizePicture`, `PictureChoice`): what the pictures' size
    /// on a page is measured by.
    static let widestRow: CGFloat = 5 * sizePicture.width + 4 * choiceSpacing
    /// The open island at one of its sizes (`IslandSizePicture`), as drawn.
    static let sizePicture = CGSize(width: 118, height: 74)
    /// Between the pictures of a row of choices, as drawn.
    static let choiceSpacing: CGFloat = 12
    /// The pictures at most this much larger than drawn, however wide the page.
    static let largestPictureScale: CGFloat = 1.4

    /// How large a page `pageWidth` wide shows the pictures that stand alone or in a pair
    /// (those that share a row's whole width take their size from it, `FittedPicture`): as large
    /// as five in a row would have room for in a card, in steps of a twentieth; smaller than
    /// drawn on a page too narrow even for that.
    static func pictureScale(pageWidth: CGFloat) -> CGFloat {
        let fit = (pageWidth - 2 * SettingsForm.inset) / widestRow
        return min(max((fit * 20).rounded(.down) / 20, 0.5), largestPictureScale)
    }
}

extension EnvironmentValues {
    /// How many times as large as drawn Settings' pictures are shown (`MiniDesktop`).
    @Entry var settingsPictureScale: CGFloat = 1
    /// A picture's corners: 10 pt where it stands in a row with room round it; a picture at the
    /// card's own inset is rounded concentric with the card (`SettingsForm.pictureRadius`).
    @Entry var settingsPictureRadius: CGFloat = 10
}

/// A picture as wide as it is given, drawn that many times as large as `drawn`: pictures in one
/// row share its whole width, the first and the last the card's inset from its sides, so their
/// corners are concentric with the card's.
struct FittedPicture<Content: View>: View {
    /// The picture's size as drawn.
    let drawn: CGSize
    @ViewBuilder var content: Content

    var body: some View {
        Color.clear
            .aspectRatio(drawn.width / drawn.height, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    if proxy.size.width > 0 {
                        content
                            .environment(\.settingsPictureScale, proxy.size.width / drawn.width)
                            .environment(\.settingsPictureRadius, SettingsForm.pictureRadius)
                    }
                }
            }
    }
}

/// The open island, empty, photographed in a surface style at a size over a drawn desktop: the
/// island as it is — its real proportions, corners and glass — where a drawing of it only came
/// near (asked for). The photographs are taken from the running app (`Scripts/settings-pictures.sh`,
/// `demo/picture`) over each drawn desktop of General ▸ Preview Wallpaper (the user's own desktop
/// shows the dark default's) and ship in the app's resources; where there are none (the tests, a
/// bare `swift run`), the drawn pictures stand in.
struct IslandPhoto: View {
    let image: NSImage
    var size = IslandPhoto.size

    @Environment(\.settingsPictureScale) private var k
    @Environment(\.settingsPictureRadius) private var radius

    /// As drawn: the photographs' 16:9 (`DemoDirector.pictureSize`).
    static let size = CGSize(width: 160, height: 90)
    /// A live activity's: the notch and a little desktop round it (`DemoDirector.activityPictureSize`).
    static let activitySize = CGSize(width: 216, height: 72)

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: size.width * k, height: size.height * k)
            .clipShape(.rect(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }

    /// Looked up once each (also the ones that are not there).
    private static var loaded: [String: NSImage?] = [:]

    /// Let go with the pages that show them (`SettingsPageDeckView.release`).
    static func forget() { loaded.removeAll() }

    static func image(desktop: DesktopBackdropStyle, style: IslandGlassStyle, scale: IslandScale) -> NSImage? {
        named("island-\(drawn(desktop).rawValue)-\(style.rawValue)-\(scale.rawValue)")
    }

    /// The open island with its widgets (what grows out of the notch in `GrowthPicture`).
    static func content(desktop: DesktopBackdropStyle, style: IslandGlassStyle, scale: IslandScale) -> NSImage? {
        named("content-\(drawn(desktop).rawValue)-\(style.rawValue)-\(scale.rawValue)")
    }

    /// A live activity in the notch.
    static func activity(_ activity: PictureActivity, desktop: DesktopBackdropStyle, style: IslandGlassStyle) -> NSImage? {
        named("activity-\(drawn(desktop).rawValue)-\(style.rawValue)-\(activity.rawValue)")
    }

    /// The desktop with the bare notch.
    static func idle(desktop: DesktopBackdropStyle) -> NSImage? {
        named("idle-\(drawn(desktop).rawValue)")
    }

    /// The open island's outline at each size, as photographed.
    static let geometry: [String: IslandPhotoGeometry] = Bundle.main
        .url(forResource: "geometry", withExtension: "json", subdirectory: "SettingsPictures")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? JSONDecoder().decode([String: IslandPhotoGeometry].self, from: $0) } ?? [:]

    /// The photographs are over the drawn desktops only.
    private static func drawn(_ desktop: DesktopBackdropStyle) -> DesktopBackdropStyle {
        desktop == .desktop ? .system : desktop
    }

    private static func named(_ name: String) -> NSImage? {
        if let known = loaded[name] { return known }
        let image = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "SettingsPictures")
            .flatMap { NSImage(contentsOf: $0) }
        loaded[name] = .some(image)
        return image
    }
}

/// A live activity's picture: the notch photographed with it, in the surface style in use over the
/// preview wallpaper; the drawn picture where there is no photograph.
struct ActivityPicture<Drawn: View>: View {
    let activity: PictureActivity
    @ViewBuilder var drawn: Drawn

    @Environment(AppModel.self) private var model
    @AppStorage(DesktopBackdropStyle.key) private var desktop: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    var body: some View {
        if let photo = IslandPhoto.activity(activity, desktop: desktop, style: model.preferences.glassStyle) {
            IslandPhoto(image: photo, size: IslandPhoto.activitySize)
        } else {
            drawn
        }
    }
}

/// The open island's outline at one size as it was photographed (points on the photographed
/// screen, of `DemoDirector.pictureSize`): what the picture of its opening grows it along.
nonisolated struct IslandPhotoGeometry: Codable, Sendable, Equatable {
    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat
    var shoulder: CGFloat
    var notchWidth: CGFloat
    var notchHeight: CGFloat
}

/// A black island in miniature, hanging from the top.
struct MiniIsland<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    /// Its lower corners (a banner's or a pill's: as round as its height lets them be).
    var radius: CGFloat?
    @ViewBuilder var content: Content

    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        IslandShape(bottomRadius: (radius ?? min(10, height / 2)) * k, shoulderRadius: 3 * k)
            .fill(.black)
            .frame(width: width * k, height: height * k)
            .overlay(alignment: .top) {
                content
                    .frame(width: width * k, height: height * k, alignment: .top)
            }
    }
}

/// Picture cards, like System Settings' Appearance: one per choice, the selected one ringed.
struct PictureChoice<Value: Hashable, Picture: View>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String
    var cardWidth: CGFloat = 150
    /// The pictures' size as drawn: given, they share the row's whole width (`FittedPicture`),
    /// as far from one another as from the card's edges.
    var filling: CGSize?
    @ViewBuilder let picture: (Value) -> Picture

    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        HStack(alignment: .top, spacing: filling == nil ? MiniMetrics.choiceSpacing * k : SettingsForm.inset) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(.spring(duration: 0.3, bounce: 0.15)) { selection = option }
                } label: {
                    VStack(spacing: 7) {
                        Group {
                            if let filling {
                                FittedPicture(drawn: filling) { picture(option) }
                            } else {
                                picture(option)
                            }
                        }
                            .overlay {
                                RoundedRectangle(cornerRadius: filling == nil ? 10 : SettingsForm.pictureRadius, style: .continuous)
                                    .strokeBorder(isSelected ? Color.islandAccent : .white.opacity(0.12),
                                                  lineWidth: isSelected ? 3 : 1)
                            }
                        Text(title(option))
                            .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? .primary : SettingsPalette.secondary)
                            .lineLimit(1)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Tiny widgets inside a pictured island: two in a row, as tall as their room, their corners
/// concentric with the island's (`radius`: the island's less the widgets' inset) and as far from
/// each other as from the island's sides (`gap`).
struct MiniWidgets: View {
    let width: CGFloat
    let height: CGFloat
    var radius: CGFloat = MiniMetrics.islandRadius - MiniMetrics.widgetInset
    var gap: CGFloat = MiniMetrics.widgetInset

    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        // The cover in the first widget: as far in as half the widget's corner, concentric with it.
        let inset = max(1.5, radius / 2)
        let side = width * 0.4
        HStack(spacing: gap * k) {
            RoundedRectangle(cornerRadius: radius * k, style: .continuous).fill(.white.opacity(0.22))
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: (radius - inset) * k, style: .continuous).fill(.pink.opacity(0.8))
                        .padding(inset * k).aspectRatio(1, contentMode: .fit)
                }
            RoundedRectangle(cornerRadius: radius * k, style: .continuous).fill(.white.opacity(0.16))
                .overlay(alignment: .leading) {
                    VStack(alignment: .leading, spacing: 2.5 * k) {
                        Capsule().fill(.orange.opacity(0.85)).frame(width: side * 0.55 * k, height: 2 * k)
                        Capsule().fill(.white.opacity(0.3)).frame(width: side * 0.35 * k, height: 2 * k)
                    }
                    .padding(.leading, (radius + 1) * k)
                }
                .frame(width: side * k)
        }
        .frame(width: width * k, height: height * k)
    }
}

/// The open island at one of the sizes (General ▸ Size when open).
struct IslandSizePicture: View {
    let scale: IslandScale

    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        let f = scale.factor
        let width = (600 * f * MiniMetrics.scale).rounded()
        let height = (MiniMetrics.menuBar + 160 * f * MiniMetrics.scale).rounded()
        // The island's corners and its widgets' inset grow with it, as they do on the island.
        let radius = MiniMetrics.islandRadius * f, inset = MiniMetrics.widgetInset * f
        MiniDesktop(width: MiniMetrics.sizePicture.width, height: MiniMetrics.sizePicture.height) {
            MiniIsland(width: width, height: height, radius: radius) {
                MiniWidgets(width: width - 2 * inset, height: height - MiniMetrics.menuBar - 2 * inset,
                            radius: radius - inset, gap: inset)
                    .padding(.top, (MiniMetrics.menuBar + inset) * k)
            }
        }
    }
}

/// The island growing out of the notch and back, over and over, at the chosen speed and bounce
/// (General ▸ Animation length, Bounce).
///
/// The desktop is SwiftUI; the island and its widgets are Core Animation layers (`GrowthLoopView`),
/// looped by the window server. Driven by SwiftUI, every frame of the loop ran an update over all of
/// Settings (measured: ~11 % CPU for as long as General was open), even in a graph of its own.
struct GrowthPicture: View {
    let duration: Double
    /// The open's bounce level (`Motion.openBounce(level:)`).
    var bounce: Double = Motion.defaultBounceLevel

    @Environment(\.settingsPictureScale) private var k
    @Environment(\.settingsPictureRadius) private var radius
    @Environment(AppModel.self) private var model
    @AppStorage(DesktopBackdropStyle.key) private var desktop: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    var body: some View {
        let preferences = model.preferences
        // The island as photographed, in the style and at the size in use: the photograph of it
        // open shows through its outline as that grows out of the notch over the bare desktop's.
        if let closed = IslandPhoto.idle(desktop: desktop),
           let open = IslandPhoto.image(desktop: desktop, style: preferences.glassStyle, scale: preferences.scale),
           let geometry = IslandPhoto.geometry[preferences.scale.rawValue] {
            let content = IslandPhoto.content(desktop: desktop, style: preferences.glassStyle, scale: preferences.scale)
            GrowthLoop(duration: duration, bounce: bounce, scale: k, photo: GrowthPhoto(closed: closed, open: open, content: content, geometry: geometry))
                .frame(width: IslandPhoto.size.width * k, height: IslandPhoto.size.height * k)
                .clipShape(.rect(cornerRadius: radius, style: .continuous))
                .accessibilityHidden(true)
        } else {
            let shown = MiniMetrics.size(Self.size.width, Self.size.height, scale: k)
            MiniDesktop(width: Self.size.width, height: Self.size.height) {
                GrowthLoop(duration: duration, bounce: bounce, scale: k)
                    .frame(width: shown.width, height: shown.height)
            }
        }
    }

    // As drawn (`settingsPictureScale` times as large on the page).
    static let size = CGSize(width: 150, height: 70)
    static let open = CGSize(width: 102, height: 40)
    static let closed = CGSize(width: MiniMetrics.notchWidth, height: MiniMetrics.menuBar)
    /// Where the widgets sit in the open island.
    static let widgets = CGSize(width: open.width - 2 * MiniMetrics.widgetInset,
                                height: open.height - MiniMetrics.menuBar - 2 * MiniMetrics.widgetInset)

    /// The island's outline at a size (as drawn), top-centred in a picture `width` wide and
    /// `scale` times as large (`MiniIsland`'s shape).
    static func islandPath(_ size: CGSize, in width: CGFloat, scale: CGFloat,
                           radius: CGFloat = MiniMetrics.islandRadius, shoulder: CGFloat = 3) -> CGPath {
        let rect = CGRect(x: (width - size.width * scale) / 2, y: 0, width: size.width * scale, height: size.height * scale)
        return IslandShape(bottomRadius: min(radius, size.height / 2) * scale, shoulderRadius: shoulder * scale)
            .path(in: rect).cgPath
    }
}

/// The photographs the island's opening is shown with: the bare desktop, the island open over it
/// (empty: its glass), the island open with its widgets (what grows out of the notch; none in
/// pictures taken before Dec 14) and the open island's outline in them.
struct GrowthPhoto: Equatable {
    let closed: NSImage
    let open: NSImage
    var content: NSImage?
    let geometry: IslandPhotoGeometry

    static func == (a: GrowthPhoto, b: GrowthPhoto) -> Bool {
        a.closed === b.closed && a.open === b.open && a.content === b.content && a.geometry == b.geometry
    }
}

private struct GrowthLoop: NSViewRepresentable {
    let duration: Double
    let bounce: Double
    let scale: CGFloat
    var photo: GrowthPhoto?

    func makeNSView(context: Context) -> GrowthLoopView {
        let view = GrowthLoopView(frame: CGRect(origin: .zero, size: MiniMetrics.size(GrowthPicture.size.width, GrowthPicture.size.height,
                                                                                    scale: scale)))
        view.scale = scale
        view.photo = photo
        return view
    }

    func updateNSView(_ view: GrowthLoopView, context: Context) {
        view.scale = scale
        view.photo = photo
        view.bounce = bounce
        view.duration = duration
    }
}

/// The looping island of `GrowthPicture`, moved as the island itself opens and closes (Dec 14):
/// the outline springs out of the notch with the open's spring (`Motion.notchOpenSpring`, its
/// overshoot and all) and back in with the close's (`notchCloseSpring`, its dip under the notch),
/// and the content grows with it as `IslandRevealMotion` grows the island's — scaled about the
/// island's top centre by the outline's width over the open one's, frame for frame, blurred at the
/// notch and sharpening on its way out, blurring and fading on its way back in. Then a pause after
/// each (0.9 s open, 0.6 s closed).
///
/// Each move is its own set of animations, added just before it starts: between them nothing is
/// attached and the window server draws no frames. A repeating group of the same springs was
/// active through the pauses as well (58 % of the cycle), and every one of its 60 frames a second
/// re-composited Settings around the picture: 0.25–0.75 W in the window server for as long as
/// General was open (measured), against ~0.02 W without the picture.
final class GrowthLoopView: NSView {
    private let island = CAShapeLayer()
    /// The drawn widgets (no photograph).
    private let widgets = CALayer()
    /// The photograph of the island open with its widgets, inside its own open outline.
    private let content = CALayer()
    private let contentMask = CAShapeLayer()
    static let animationKey = "growth"
    /// How far ahead of its start a move is handed to the render server.
    static let lead: CFTimeInterval = 0.05
    /// The outline's and the content's keyframes a second (the spring worked out here, so the
    /// content's scale is the outline's own at every frame).
    static let framesPerSecond: Double = 60

    var duration: Double = 0 {
        didSet { if duration != oldValue { restart() } }
    }

    /// The open's bounce level: the loop starts over with it, so the next open shows it.
    var bounce: Double = Motion.defaultBounceLevel {
        didSet { if bounce != oldValue { restart() } }
    }

    /// How many times as large as drawn the picture is shown: the island and its widgets with it.
    var scale: CGFloat = 1 {
        didSet {
            guard scale != oldValue else { return }
            widgets.contents = nil
            needsLayout = true
            restart()
        }
    }

    private var laidWidth: CGFloat = 0

    /// Photographs instead of the drawn island (`GrowthPicture`): the bare desktop, and over it
    /// the photograph of the open island seen through the island's outline (its mask), with the
    /// photograph of its widgets growing inside — and still nothing drawn per frame by the app.
    var photo: GrowthPhoto? {
        didSet {
            guard photo != oldValue else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            base.contents = photo?.closed
            reveal.contents = photo?.open
            content.contents = photo?.content
            if photo != nil {
                island.removeFromSuperlayer()
                reveal.mask = island
                widgets.isHidden = true
                content.isHidden = photo?.content == nil
            } else {
                reveal.mask = nil
                layer?.insertSublayer(island, below: widgets)
                widgets.isHidden = false
                content.isHidden = true
            }
            CATransaction.commit()
            needsLayout = true
            restart()
        }
    }
    private let base = CALayer()
    private let reveal = CALayer()

    /// What grows out of the notch: the photographed widgets, or the drawn ones.
    private var grower: CALayer? {
        guard let photo else { return widgets }
        return photo.content == nil ? nil : content
    }

    private var closedSize: CGSize {
        photo.map { CGSize(width: $0.geometry.notchWidth + 2 * $0.geometry.shoulder, height: $0.geometry.notchHeight) } ?? GrowthPicture.closed
    }

    /// A point more than the island's own outline at each side and its foot: its edge light too.
    private var openSize: CGSize {
        photo.map { CGSize(width: $0.geometry.width + 2, height: $0.geometry.height + 1) } ?? GrowthPicture.open
    }

    /// Points on the island to points in the picture.
    private var pictureScale: CGFloat { photo == nil ? scale : bounds.width / DemoDirector.pictureSize.width }

    private func path(_ size: CGSize) -> CGPath {
        guard let photo else { return GrowthPicture.islandPath(size, in: bounds.width, scale: scale) }
        return GrowthPicture.islandPath(size, in: bounds.width, scale: pictureScale,
                                        radius: photo.geometry.radius, shoulder: photo.geometry.shoulder)
    }

    /// When the running loop's first cycle started (media time), and the next move to add.
    private var cycleStart: CFTimeInterval = 0
    private var nextStep = 0
    private(set) var timer: (any DispatchSourceTimer)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        island.fillColor = NSColor.black.cgColor
        island.path = path(closedSize)
        widgets.opacity = 0
        widgets.contentsGravity = .resize
        base.contentsGravity = .resize
        reveal.contentsGravity = .resize
        content.contentsGravity = .resize
        content.opacity = 0
        content.isHidden = true
        content.mask = contentMask
        reveal.addSublayer(content)
        layer?.addSublayer(base)
        layer?.addSublayer(reveal)
        layer?.addSublayer(island)
        layer?.addSublayer(widgets)
        // The island's own blur (`IslandRevealMotion`), at rest a radius of nothing.
        if IslandRevealMotion.blurRadius > 0 {
            for layer in [widgets, content] { layer.filters = IslandRevealMotion.revealFilter().map { [$0] } }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(followPresence), name: SettingsPresence.didChange, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit { timer?.cancel() }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        restart()
    }

    /// Its page hidden (Settings keeps its pages): no timer, no move until it shows again.
    override func viewDidHide() {
        super.viewDidHide()
        restart()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        restart()
    }

    /// Settings closed (kept, its window ordered out): no timer either. It went on for as long as the
    /// app ran, twice a loop, working out a move nobody saw. The loop starts over as Settings opens,
    /// before its pages are seen (`SettingsWindow.prestage`).
    @objc private func followPresence() {
        // Said again at each change of page (`SettingsPageDeckView.show`): a running loop goes on.
        guard window is SettingsWindow, (timer == nil) == SettingsPresence.shared.isShown else { return }
        restart()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        island.frame = bounds
        base.frame = bounds
        reveal.frame = bounds
        content.frame = bounds
        contentMask.frame = bounds
        contentMask.path = path(openSize)
        let size = GrowthPicture.widgets
        widgets.frame = CGRect(x: (bounds.width - size.width * scale) / 2, y: (MiniMetrics.menuBar + MiniMetrics.widgetInset) * scale,
                               width: size.width * scale, height: size.height * scale)
        CATransaction.commit()
        // At another width (the pictures' scale changed): the outline is centred in it, from the
        // loop's start.
        if bounds.width != laidWidth {
            laidWidth = bounds.width
            restart()
        }
    }

    /// Open, pause, close, pause: when the close starts and how long one cycle is.
    private var closeAt: Double { duration + 0.9 }
    private var cycle: Double { closeAt + duration + 0.6 }

    private func restart() {
        timer?.cancel()
        timer = nil
        for layer in [island, widgets, content] as [CALayer] {
            for key in layer.animationKeys() ?? [] where key.hasPrefix(Self.animationKey) { layer.removeAnimation(forKey: key) }
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        island.path = path(closedSize)
        widgets.opacity = 0
        content.opacity = 0
        widgets.transform = CATransform3DIdentity
        content.transform = CATransform3DIdentity
        CATransaction.commit()
        guard let window, duration > 0, !isHiddenOrHasHiddenAncestor, !isInClosedSettings else { return }
        if photo == nil, widgets.contents == nil { renderWidgets(scale: window.backingScaleFactor) }
        cycleStart = CACurrentMediaTime() + Self.lead
        nextStep = 0
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.addNextMove() }
        }
        self.timer = timer
        timer.schedule(deadline: .now())
        timer.resume()
    }

    /// `layer` scaled by `factor` about the island's top centre (its own centre being elsewhere).
    private func transform(_ factor: CGFloat, of layer: CALayer) -> CATransform3D {
        let pull = CGPoint(x: bounds.midX - layer.position.x, y: 0 - layer.position.y)
        return CATransform3DConcat(CATransform3DMakeScale(factor, factor, 1),
                                   CATransform3DMakeTranslation(pull.x * (1 - factor), pull.y * (1 - factor), 0))
    }

    /// Adds the next move at its exact place in the loop, then waits until just before the one
    /// after it.
    private func addNextMove() {
        guard window != nil, duration > 0, !isHiddenOrHasHiddenAncestor, !isInClosedSettings else { return }
        let opens = nextStep % 2 == 0
        var begin = cycleStart + Double(nextStep / 2) * cycle + (opens ? 0 : closeAt)
        // Woken late (a busy main thread, say a page being built), the loop waits for it rather
        // than starting the move part-way through.
        let earliest = CACurrentMediaTime() + 0.01
        if begin < earliest {
            cycleStart += earliest - begin
            begin = earliest
        }
        let available = opens ? closeAt : cycle - closeAt
        let spring = opens ? Motion.notchOpenSpring(duration: duration, bounceLevel: bounce) : Motion.notchCloseSpring(duration: duration)
        let length = min(spring.settlingDuration(target: 1.0, epsilon: 0.002), available)
        let closed = closedSize, open = openSize
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let grower = grower

        // Scrolled out of sight (the picture sits at the foot of General), the loop keeps its place
        // in time without a single frame: the moves are only skipped, and it carries on as soon as
        // it scrolls back into view.
        let isSeen = !visibleRect.isEmpty

        // The spring's way at each frame: the outline's size, and the content's scale with it.
        let count = isSeen ? max(2, Int((length * Self.framesPerSecond).rounded(.up)) + 1) : 0
        var keyTimes: [NSNumber] = [], paths: [CGPath] = [], transforms: [NSValue] = []
        for frame in 0..<count {
            let share = Double(frame) / Double(count - 1)
            let moved = frame == count - 1 ? 1 : spring.value(target: 1.0, time: length * share)
            let way = CGFloat(opens ? moved : 1 - moved)
            let size = CGSize(width: closed.width + (open.width - closed.width) * way,
                              height: closed.height + (open.height - closed.height) * way)
            keyTimes.append(NSNumber(value: share))
            paths.append(path(size))
            if let grower { transforms.append(NSValue(caTransform3D: transform(size.width / open.width, of: grower))) }
        }
        func keyframes(_ key: String, _ values: [Any]) -> CAKeyframeAnimation {
            let animation = CAKeyframeAnimation(keyPath: key)
            animation.values = values
            animation.keyTimes = keyTimes
            animation.calculationMode = .linear
            animation.beginTime = begin
            animation.duration = length
            // Until it starts, the move holds where it starts (the model already holds where it
            // ends).
            animation.fillMode = .backwards
            return animation
        }
        func basic(_ key: String, from: Any, to: Any, duration: Double, timing: CAMediaTimingFunction) -> CABasicAnimation {
            let animation = CABasicAnimation(keyPath: key)
            animation.fromValue = from
            animation.toValue = to
            animation.beginTime = begin
            animation.duration = duration
            animation.timingFunction = timing
            animation.fillMode = .backwards
            return animation
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        island.path = opens ? path(open) : path(closed)
        grower?.opacity = opens ? 1 : 0
        if isSeen {
            island.add(keyframes("path", paths), forKey: Self.animationKey)
            if let grower {
                let blur = IslandRevealMotion.blurRadius * Double(pictureScale)
                let blurKey = "filters.\(IslandRevealMotion.blurName).inputRadius"
                if opens {
                    grower.add(basic("opacity", from: 0, to: 1, duration: duration * (still ? 0.55 : IslandRevealMotion.appearShare),
                                     timing: CAMediaTimingFunction(controlPoints: 0.2, 0, 0.2, 1)), forKey: Self.animationKey + ".fade")
                } else {
                    grower.add(basic("opacity", from: 1, to: 0, duration: duration * IslandRevealMotion.leaveShare,
                                     timing: IslandRevealMotion.leaveTiming), forKey: Self.animationKey + ".fade")
                }
                if !still {
                    grower.add(keyframes("transform", transforms), forKey: Self.animationKey + ".scale")
                    if grower.filters?.isEmpty == false, blur > 0 {
                        grower.add(opens
                                   ? basic(blurKey, from: blur, to: 0, duration: duration * IslandRevealMotion.sharpenShare,
                                           timing: CAMediaTimingFunction(controlPoints: 0.3, 0, 0.4, 1))
                                   : basic(blurKey, from: 0, to: blur, duration: duration * IslandRevealMotion.leaveShare,
                                           timing: CAMediaTimingFunction(controlPoints: 0.4, 0, 0.6, 1)),
                                   forKey: Self.animationKey + ".blur")
                    }
                }
            }
        }
        CATransaction.commit()

        nextStep += 1
        let following = cycleStart + Double(nextStep / 2) * cycle + (nextStep % 2 == 0 ? 0 : closeAt)
        let wait = max(0, following - Self.lead - CACurrentMediaTime())
        timer?.schedule(deadline: .now() + wait, leeway: .milliseconds(5))
    }

    /// The widgets never change: drawn once into the layer.
    private func renderWidgets(scale backing: CGFloat) {
        let size = GrowthPicture.widgets
        let renderer = ImageRenderer(content: MiniWidgets(width: size.width, height: size.height)
            .environment(\.settingsPictureScale, scale))
        renderer.scale = backing
        widgets.contents = renderer.cgImage
        widgets.contentsScale = backing
    }
}

/// Volume in the notch, as a banner under it or as the minimal pill beside it.
struct LevelStylePicture: View {
    let style: LevelHUDStyle

    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        MiniDesktop(width: 150, height: 70) {
            switch style {
            case .banner:
                MiniIsland(width: 96, height: MiniMetrics.menuBar + 16) {
                    HStack(spacing: 5 * k) {
                        Image(systemName: "speaker.wave.2.fill").font(.system(size: 7 * k))
                        MiniSlider(value: 0.6).frame(width: 46 * k)
                        Text("60%").font(.system(size: 6 * k, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.top, (MiniMetrics.menuBar + 3) * k)
                }
            case .pill:
                MiniIsland(width: MiniMetrics.notchWidth + 2 * 30, height: MiniMetrics.menuBar) {
                    HStack {
                        Image(systemName: "speaker.wave.2.fill").font(.system(size: 6 * k))
                        Spacer(minLength: MiniMetrics.notchWidth * k)
                        MiniSlider(value: 0.6).frame(width: 20 * k)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6 * k)
                    .frame(height: MiniMetrics.menuBar * k)
                }
            }
        }
    }
}

private struct MiniSlider: View {
    let value: Double

    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.25))
                Capsule().fill(Color.islandAccent).frame(width: proxy.size.width * value)
            }
        }
        .frame(height: 3 * k)
    }
}

/// Now Playing's pill at `width` (the Width slider, also while it is dragged), in its real sizes over
/// the desktop. Not a photograph, as the other activities' are: one could not follow the slider.
struct NowPlayingPicture: View {
    let width: Double

    @Environment(AppModel.self) private var model
    @Environment(\.settingsPictureScale) private var scale
    @Environment(\.settingsPictureRadius) private var radius
    @AppStorage(DesktopBackdropStyle.key) private var backdrop: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    private static let clock = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: .now) ?? .now
    private static let barColor = ArtworkColor(red: 1, green: 0.38, blue: 0.3)

    var body: some View {
        var layout = model.layout
        let _ = layout.nowPlayingWidth = CGFloat(width)
        let screen = layout.screen == .zero ? IslandLayout.fallbackScreen : layout.screen
        // The middle of the screen, on the scale of the activities' photographs.
        let k = IslandPhoto.activitySize.width * scale / DemoDirector.activityPictureSize.width
        let presentation = IslandPresentation.compact(.nowPlaying)
        let pill = layout.size(for: presentation)
        let split = NotchSplit(layout: layout, presentation: presentation, outerInset: Metrics.Compact.inset,
                               clearance: Metrics.Compact.notchClearance)
        let glyph = max(0, layout.notch.height - 2 * Metrics.Compact.inset) * k
        let shape = IslandShape(bottomRadius: layout.bottomRadius(for: presentation) * k,
                                shoulderRadius: layout.shoulderRadius(for: presentation) * k)
        ZStack(alignment: .top) {
            DesktopBackdrop(style: backdrop, detail: .miniature)
                .frame(width: screen.width * k, height: screen.height * k)
            PreviewMenuBar(height: layout.notch.height * k, notchWidth: pill.width * k, darkText: backdrop.prefersDarkMenuBar,
                           backing: backdrop.menuBarBacking, date: Self.clock)
                .frame(width: IslandPhoto.activitySize.width * scale)
            shape.fill(.black)
                .frame(width: pill.width * k, height: pill.height * k)
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: Metrics.Compact.artworkMinimumRadius * k, style: .continuous)
                    .fill(LinearGradient(colors: [.pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: glyph, height: glyph)
                Spacer(minLength: 0)
                EqualizerView(isAnimating: true, onBattery: true, size: CGSize(width: glyph, height: glyph),
                              barWidth: glyph * Metrics.Compact.equalizerBarShare, tint: Self.barColor)
                    .frame(width: glyph, height: glyph)
            }
            .padding(.horizontal, split.contentInset * k)
            .frame(width: pill.width * k, height: layout.notch.height * k)
        }
        .frame(width: IslandPhoto.activitySize.width * scale, height: IslandPhoto.activitySize.height * scale, alignment: .top)
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// The island at rest on a screen without a notch (Live Activities ▸ Displays): the top of a monitor
/// with its menu bar, and the faint line where the island comes out, as long, thick and grey as the
/// sliders under it say while they are dragged. Drawn, as Now Playing's is: a photograph could not
/// follow the sliders.
struct RestLinePicture: View {
    let line: RestLine

    @Environment(AppModel.self) private var model
    @Environment(\.settingsPictureScale) private var scale
    @Environment(\.settingsPictureRadius) private var radius
    @AppStorage(DesktopBackdropStyle.key) private var backdrop: DesktopBackdropStyle = DesktopBackdropStyle.defaultStyle

    private static let clock = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: .now) ?? .now

    var body: some View {
        // The middle of the screen, on the scale of the activities' photographs.
        let k = IslandPhoto.activitySize.width * scale / DemoDirector.activityPictureSize.width
        // The menu bar as Now Playing's picture on the same page has it (its height, the room its
        // pill keeps clear): the menus' fit is then measured once for both (`PreviewMenuBarFit`).
        // Its own sizes measured the menus again at every building of the page (~90 mJ, measured).
        let layout = model.layout
        let room = layout.size(for: .compact(.nowPlaying)).width
        // The wallpaper at the island's screen's size, as Now Playing's: only its middle shows, and
        // at a monitor's 2560 pt it was a picture twice as large for the same few points.
        let screen = layout.screen == .zero ? IslandLayout.fallbackScreen : layout.screen
        ZStack(alignment: .top) {
            DesktopBackdrop(style: backdrop, detail: .miniature)
                .frame(width: screen.width * k, height: screen.height * k)
            PreviewMenuBar(height: layout.notch.height * k, notchWidth: room * k,
                           darkText: backdrop.prefersDarkMenuBar, backing: backdrop.menuBarBacking, date: Self.clock)
                .frame(width: IslandPhoto.activitySize.width * scale)
            if line.isShown {
                Capsule()
                    .fill(Color(white: 0.5).opacity(line.opacity))
                    .frame(width: line.length * k, height: max(line.thickness * k, 1))
                    .padding(.top, RestLine.topInset * k)
            }
        }
        .frame(width: IslandPhoto.activitySize.width * scale, height: IslandPhoto.activitySize.height * scale, alignment: .top)
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// The AirPods banner: the set, its name, and three battery rings.
struct AirPodsPicture: View {
    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        MiniDesktop(width: 150, height: 56) {
            MiniIsland(width: 104, height: MiniMetrics.menuBar + 18) {
                HStack(spacing: 4 * k) {
                    Image(systemName: "airpods.pro").font(.system(size: 9 * k))
                    Text("AirPods").font(.system(size: 6 * k, weight: .semibold))
                    Spacer(minLength: 2 * k)
                    ForEach([0.8, 0.82, 0.86], id: \.self) { level in
                        Circle().trim(from: 0, to: level)
                            .stroke(.green, style: StrokeStyle(lineWidth: 1.2 * k, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .background(Circle().stroke(.white.opacity(0.2), lineWidth: 1.2 * k))
                            .frame(width: 8 * k, height: 8 * k)
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8 * k)
                .padding(.top, (MiniMetrics.menuBar + 4) * k)
            }
        }
    }
}

/// A power notice: the battery charging, under the notch.
struct PowerPicture: View {
    @Environment(\.settingsPictureScale) private var k

    var body: some View {
        MiniDesktop(width: 150, height: 56) {
            MiniIsland(width: 96, height: MiniMetrics.menuBar + 16) {
                HStack(spacing: 5 * k) {
                    Image(systemName: "bolt.fill").font(.system(size: 7 * k)).foregroundStyle(.green)
                    Text("Charging").font(.system(size: 6 * k, weight: .semibold))
                    Spacer(minLength: 2 * k)
                    BatteryGlyph(level: 76, isCharging: true, tint: .charging, height: 6 * k)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 8 * k)
                .padding(.top, (MiniMetrics.menuBar + 3) * k)
            }
        }
    }
}

/// One picture above a section's settings, centred.
struct SettingPictureRow<Picture: View>: View {
    @ViewBuilder var picture: Picture

    var body: some View {
        picture
            .frame(maxWidth: .infinity)
            // The picture's corners (10 pt) concentric with the card's (it opens a section).
            .padding(.vertical, SettingsForm.cardRadius - SettingsForm.inset - 10)
    }
}
