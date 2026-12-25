import Accelerate
import AppKit
import AVFoundation
import ImageIO
import SwiftUI

/// What every picture of a desktop in Settings shows behind the island: the widget studio's stage,
/// the surface cards and the small pictures of each setting (General ▸ Preview Wallpaper).
nonisolated enum DesktopBackdropStyle: String, CaseIterable, Identifiable, Sendable {
    // In the order the picker shows them.

    /// The picture on this Mac's desktop, whatever it is (an image, or one of the system's moving
    /// wallpapers, pictured by its resting frame).
    case desktop
    /// The macOS default wallpaper, dark: violet folds of light. (Stored as "system", the name the
    /// only default had before there were two.)
    case system
    /// The macOS default wallpaper, light: the same folds in sand and warm grey.
    case systemLight
    /// Black and white squares: a test pattern that shows exactly what the glass lets through.
    case checkerboard

    nonisolated static let key = "ni2.studio.backdrop"
    /// Previews show the dark default wallpaper until the user picks another.
    nonisolated static let defaultStyle = DesktopBackdropStyle.system
    /// The ones to choose from. The user's own desktop is not offered for now: Settings' pictures
    /// of the island are photographs taken over the drawn desktops (`IslandPhoto`), and there is
    /// none of the island over a desktop of the user's own (asked for, October 11).
    nonisolated static let offered: [DesktopBackdropStyle] = allCases.filter { $0 != .desktop }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .desktop: "Your Desktop"
        case .system: "macOS Dark"
        case .systemLight: "macOS Light"
        case .checkerboard: "Test"
        }
    }

    /// The menu bar's text over this wallpaper (macOS draws it dark over a light picture).
    var prefersDarkMenuBar: Bool { self == .systemLight }

    /// A shade behind the menu bar: only the checkerboard needs one to keep its text legible.
    var menuBarBacking: Double { self == .checkerboard ? 0.6 : 0 }
}

// MARK: - Backdrop

/// How large a picture of the wallpaper a backdrop needs: the widget studio's stage shows the
/// desktop at real size, the pictures of each setting at 150 × 94 pt.
nonisolated enum WallpaperDetail: Sendable {
    case full, miniature, swatch

    /// Long side of the decoded picture.
    var pixels: Int {
        switch self {
        // Sharp on the widget studio's stage at 2× (about 880 pt wide). 2400 kept ~16 MB per picture.
        case .full: 1800
        // A 150 pt picture filled at 2×, scaled down by Core Animation about as far as the full picture
        // was (at 480 px its thin lines came out softer). At full size, Core Animation kept its
        // own copy of the 1800 px picture for these (measured: ~27 MB with General open, ~10 MB
        // of it still there after Settings closed).
        case .miniature: 960
        // A 36 × 21 pt swatch at 2×, filled.
        case .swatch: 160
        }
    }
}

/// A desktop for previews: the chosen wallpaper, filling the proposed frame without changing it
/// (a filled image laid out as content grew the view to the picture's aspect ratio, which pushed
/// the island off the top of the widget studio's stage).
struct DesktopBackdrop: View {
    var style: DesktopBackdropStyle
    var detail: WallpaperDetail

    @State private var picture: NSImage?
    /// Counts up to load the picture again (`body`).
    @State private var attempt = 0
    private struct Load: Equatable { var style: DesktopBackdropStyle, attempt: Int }

    init(style: DesktopBackdropStyle, detail: WallpaperDetail = .full) {
        self.style = style
        self.detail = detail
        // Already loaded: drawn in the first frame, no fade.
        _picture = State(initialValue: WallpaperLibrary.shared.cached(style, detail: detail))
    }

    var body: some View {
        Color.clear
            .overlay {
                // Drawn at once while the picture loads, and in its place if there is none. Not
                // under a loaded picture: a Canvas is drawn on the CPU again at every change of
                // size (the stage switching modes), unseen.
                if style == .checkerboard {
                    Checkerboard()
                } else if picture == nil {
                    DefaultWallpaper(light: style == .systemLight)
                        // Gone once the picture has faded in over it.
                        .transition(.asymmetric(insertion: .identity,
                                                removal: .opacity.animation(.linear(duration: 0.01).delay(0.25))))
                }
            }
            // Top-aligned: a preview is the top of a screen, under its menu bar.
            .overlay(alignment: .top) {
                if style != .checkerboard, let picture {
                    Image(nsImage: picture)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                        .transition(.opacity)
                }
            }
            .clipped()
            .animation(.easeOut(duration: 0.25), value: picture == nil)
            // Settings closed before the picture had loaded, which stops loading it (`WallpaperLibrary.purge`),
            // and its kept page opens again: loaded now.
            .onSettingsPageVisit(shown: { if picture == nil, style != .checkerboard { attempt += 1 } })
            .task(id: Load(style: style, attempt: attempt)) {
                guard style != .checkerboard else { return }
                let image = await WallpaperLibrary.shared.image(for: style, detail: detail)
                guard !Task.isCancelled else { return }
                if image !== picture { picture = image }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Library

/// The wallpapers' pictures, each decoded once per size (downsampled, off the main thread) and
/// kept while Settings is open: Settings shows the same picture in a dozen places.
@MainActor final class WallpaperLibrary {
    static let shared = WallpaperLibrary()

    /// By `WallpaperSource.key` and size.
    private var images: [String: NSImage] = [:]
    private var loading: [String: Task<NSImage?, Never>] = [:]
    private var purges = 0
    /// What `.desktop` last resolved to: the picture is looked up again when the desktop changes.
    private var desktopKey: String?
    /// The desktop's source as looked up for a stamp (`desktopSource`), while Settings is open.
    private(set) var desktop: (stamp: DesktopStamp, lookup: Task<WallpaperSource, Never>)?
    /// Spaces switched to while a looked-up desktop is kept: a space may show its own picture.
    private var spaceSwitches = 0
    private var spaceObserver: (any NSObjectProtocol)?
    /// The default wallpaper's videos, light and dark (the catalogue is read once).
    private var defaultSources: [Bool: WallpaperSource] = [:]

    private func systemDefault(light: Bool) async -> WallpaperSource {
        if let source = defaultSources[light] { return source }
        let source = await WallpaperSource.lookedUpDefault(light: light)
        defaultSources[light] = source
        return source
    }

    private static func key(_ sourceKey: String, _ detail: WallpaperDetail) -> String {
        "\(sourceKey)@\(detail.pixels)"
    }

    /// Settings closed: the desktop is looked up afresh at the next opening (it may have changed).
    /// The decoded pictures stay, as Settings' kept pages (`SettingsWindow`) still show them.
    func purge() {
        purges += 1
        for task in loading.values { task.cancel() }
        loading.removeAll()
        desktop = nil
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
        spaceObserver = nil
        // The pictures stay: Settings keeps its pages (`SettingsPageDeck`), which still show them.
    }

    /// Settings given up (on the charger, `SettingsWindow.discard`): nothing shows the pictures any
    /// more, and they are the largest part of what it left behind (~12 MB, measured with `heap`).
    func release() {
        purge()
        images.removeAll()
        defaultSources.removeAll()
    }

    func cached(_ style: DesktopBackdropStyle, detail: WallpaperDetail = .full) -> NSImage? {
        switch style {
        case .checkerboard: nil
        case .desktop: desktopKey.flatMap { images[Self.key($0, detail)] }
        // Not looked up yet: no picture of it is loaded either.
        case .system, .systemLight: defaultSources[style == .systemLight].flatMap { images[Self.key($0.key, detail)] }
        }
    }

    /// The wallpaper decoded for `detail`. The pickers need a swatch of every wallpaper while only
    /// the chosen one is shown larger: decoding all of them at full size for their swatches kept
    /// ~26 MB of pictures for three 36 pt squares (measured).
    func image(for style: DesktopBackdropStyle, detail: WallpaperDetail = .full) async -> NSImage? {
        let source: WallpaperSource
        let visit = purges
        switch style {
        case .checkerboard: return nil
        case .desktop:
            source = await desktopSource()
            desktopKey = source.key
        case .system, .systemLight:
            source = await systemDefault(light: style == .systemLight)
        }
        let key = Self.key(source.key, detail)
        if let image = images[key] { return image }
        if let task = loading[key] { return await task.value }
        let seen = SettingsWindow.isSeen
        let task = Task { () -> NSImage? in
            guard let decoded = await Self.decode(source, maximumPixels: detail.pixels, seen: seen) else { return nil }
            let cgImage = await Thrifty.run(seen: seen) { Self.displayReady(decoded) }
            return NSImage(cgImage: cgImage, size: .zero)
        }
        loading[key] = task
        let image = await task.value
        // Purged meanwhile (Settings closed, or given up): nothing shows it, so it is not kept, and what
        // loads under its key now may be another's. Purged while its source was looked up, it began after.
        guard loading[key] == task else { return image }
        loading[key] = nil
        if let image, visit == purges { images[key] = image }
        return image
    }

    /// What `.desktop` shows: looked up once and shared while nothing it depends on has changed
    /// (`DesktopStamp`). Every picture of the desktop looked it up for itself: a synchronous call to
    /// the wallpaper agent on the main thread (~2 ms) and a parse of the 240 KB wallpaper store on
    /// the performance cores (~15 ms), about ten times per opening of Settings (measured: ~20 ms of
    /// main thread and ~100 ms on other cores).
    func desktopSource() async -> WallpaperSource {
        if spaceObserver == nil {
            spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.spaceSwitches += 1 }
            }
        }
        let stamp = DesktopStamp.current(spaceSwitches: spaceSwitches)
        if let desktop, desktop.stamp == stamp { return await desktop.lookup.value }
        let lookup = Task { await WallpaperSource.currentDesktop() }
        desktop = (stamp, lookup)
        return await lookup.value
    }

    /// The picture as 8-bit premultiplied BGRA in sRGB, converted by vImage: the bytes Core
    /// Animation shows as they are. ImageIO's and AVFoundation's images it converted into a copy of
    /// its own (measured: ~9 MB per wallpaper on screen, on top of the decoded picture, which could
    /// then not be freed); in Display P3 it still made the copy. The decoded original goes as soon as
    /// the conversion is done.
    nonisolated static func displayReady(_ image: CGImage) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let format = vImage_CGImageFormat(
                bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: space,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)),
              var buffer = try? vImage_Buffer(cgImage: image, format: format)
        else { return image }
        guard let ready = try? buffer.createCGImage(format: format, flags: .noAllocate) else {
            buffer.free()
            return image
        }
        return ready
    }

    @concurrent private static func decode(_ source: WallpaperSource,
                                           maximumPixels: Int, seen: Bool) async -> CGImage? {
        switch source {
        case .image(let url):
            return await Thrifty.run(seen: seen) { downsample(url, maximumPixels: maximumPixels) }
        case .aerial(let id):
            // A frame taken once is kept on disk: the next launch reads a small JPEG instead of
            // opening a 4K video.
            let cached = WallpaperSource.cacheDirectory.appendingPathComponent("\(id).jpg")
            if let image = await Thrifty.run(seen: seen, { downsample(cached, maximumPixels: maximumPixels) }) { return image }
            if let frame = await firstFrame(of: WallpaperSource.aerialVideo(id)) {
                save(frame, to: cached)
                return maximumPixels < WallpaperDetail.full.pixels ? downsample(cached, maximumPixels: maximumPixels) ?? frame : frame
            }
            // Stopped half-way, not missing: its small preview would stand in the picture's place.
            guard !Task.isCancelled else { return nil }
            // Not downloaded on this Mac: the system's small preview, better than nothing.
            return await Thrifty.run(seen: seen) { downsample(WallpaperSource.aerialThumbnail(id), maximumPixels: maximumPixels) }
        case .none:
            return nil
        }
    }

    nonisolated private static func downsample(_ url: URL?, maximumPixels: Int) -> CGImage? {
        // Not there yet (the first frame of an aerial not taken, a preview not downloaded): ImageIO
        // logged an error for each (a tester's log, v0.4.9).
        guard let url, FileManager.default.fileExists(atPath: url.path), let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixels,
        ] as CFDictionary)
    }

    /// The resting frame of a moving wallpaper: the first, which is what the desktop shows while
    /// nothing moves it.
    nonisolated private static func firstFrame(of url: URL?) async -> CGImage? {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return nil }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: WallpaperDetail.full.pixels, height: WallpaperDetail.full.pixels)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return try? await generator.image(at: .zero).image
    }

    nonisolated private static func save(_ image: CGImage, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        CGImageDestinationFinalize(destination)
    }
}

// MARK: - Sources

/// Where a wallpaper's picture comes from.
///
/// The system's own wallpapers are "aerials": videos (the default macOS one included) that the
/// wallpaper agent downloads to `~/Library/Application Support/com.apple.wallpaper/aerials`. For
/// them `NSWorkspace.desktopImageURL(for:)` reports the default picture's file, not what is on the
/// desktop, so the wallpaper store's index is read to find the video instead.
nonisolated enum WallpaperSource: Sendable, Equatable {
    case image(URL)
    /// An aerial by its asset id (its video is `<id>.mov`).
    case aerial(String)
    case none

    var key: String {
        switch self {
        case .image(let url): "image:\(url.path)"
        case .aerial(let id): "aerial:\(id)"
        case .none: "none"
        }
    }

    static let aerialsDirectory = URL(fileURLWithPath: NSHomeDirectory())
        .appendingPathComponent("Library/Application Support/com.apple.wallpaper/aerials")
    static let storeIndex = URL(fileURLWithPath: NSHomeDirectory())
        .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
    static let cacheDirectory = URL(fileURLWithPath: NSHomeDirectory())
        .appendingPathComponent("Library/Caches/com.davidvarga.notchisland/Wallpapers")
    static let aerialsProvider = "com.apple.wallpaper.choice.aerials"

    static func aerialVideo(_ id: String) -> URL { aerialsDirectory.appendingPathComponent("videos/\(id).mov") }
    static func aerialThumbnail(_ id: String) -> URL { aerialsDirectory.appendingPathComponent("thumbnails/\(id).png") }

    /// The macOS default wallpaper: the landscape video of the system's own dynamic wallpaper in
    /// the asked appearance, or — where the video has not been downloaded (it is only once someone
    /// picks that wallpaper) — its resting frame from the app's bundle. The system's own preview of
    /// it is 214 × 130 px: stretched over the widget studio's stage it came out blurred and
    /// pixelated (a tester's M5 MacBook Pro, October 14).
    static func systemDefault(light: Bool) -> WallpaperSource {
        let asset = AerialEntries.load().defaultAsset(light: light)
        // NI_WALLPAPER=bundled: as on a Mac without the video, to see the bundled frame.
        let bundledOnly = ProcessInfo.processInfo.environment["NI_WALLPAPER"] == "bundled"
        if let asset, !bundledOnly, FileManager.default.fileExists(atPath: aerialVideo(asset).path)
            || FileManager.default.fileExists(atPath: cacheDirectory.appendingPathComponent("\(asset).jpg").path) {
            return .aerial(asset)
        }
        if let bundled = Bundle.main.url(forResource: light ? "macos-light" : "macos-dark", withExtension: "jpg",
                                         subdirectory: "Wallpapers") {
            return .image(bundled)
        }
        return asset.map(WallpaperSource.aerial) ?? .none
    }

    /// `systemDefault`, its catalogue read and parsed off the main thread.
    @concurrent static func lookedUpDefault(light: Bool) async -> WallpaperSource { systemDefault(light: light) }

    /// What is on the main screen's desktop now.
    @MainActor static func currentDesktop() async -> WallpaperSource {
        let fallback = NSScreen.main.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) }
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return await resolveDesktop(fallback: fallback, dark: dark)
    }

    @concurrent static func resolveDesktop(fallback: URL?, dark: Bool) async -> WallpaperSource {
        if let choice = StoreChoice.load(from: storeIndex), choice.provider == aerialsProvider {
            let entries = AerialEntries.load()
            if let id = entries.asset(for: choice, dark: dark) { return .aerial(id) }
        }
        return fallback.map(WallpaperSource.image) ?? .none
    }
}

/// Everything the desktop's source is looked up from (`WallpaperSource.currentDesktop`): while none
/// of it changes, neither does the answer.
nonisolated struct DesktopStamp: Equatable {
    /// The wallpaper store's index, rewritten whenever a desktop picture is chosen.
    var index: Date?
    /// The aerials' catalogue.
    var catalogue: Date?
    /// The aerial's appearance follows the system's.
    var dark: Bool
    /// The main screen, whose desktop is pictured.
    var screen: UInt32?
    /// Spaces switched to meanwhile.
    var spaceSwitches: Int

    @MainActor static func current(spaceSwitches: Int, index: URL = WallpaperSource.storeIndex,
                                   catalogue: URL = AerialEntries.catalogue) -> DesktopStamp {
        func modified(_ url: URL) -> Date? {
            (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        }
        return DesktopStamp(
            index: modified(index),
            catalogue: modified(catalogue),
            dark: NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua,
            screen: (NSScreen.main?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value,
            spaceSwitches: spaceSwitches
        )
    }
}

/// The wallpaper chosen for every space and display, from the wallpaper store's index.
nonisolated struct StoreChoice: Sendable, Equatable {
    var provider: String
    /// The aerial (or its group) the user picked.
    var assetID: String?
    /// The exact video, when the picker chose one (the appearance variant of the default).
    var variantID: String?

    static func load(from url: URL) -> StoreChoice? {
        guard let data = try? Data(contentsOf: url),
              let index = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return parse(index)
    }

    static func parse(_ index: [String: Any]) -> StoreChoice? {
        // "AllSpacesAndDisplays" holds the choice unless each display has its own; either way the
        // first content found is the main desktop's.
        var scopes: [Any] = []
        if let all = index["AllSpacesAndDisplays"] { scopes.append(all) }
        if let displays = index["Displays"] as? [String: Any] { scopes.append(contentsOf: displays.values) }
        for scope in scopes {
            guard let scope = scope as? [String: Any] else { continue }
            let holders = ["Linked", "Desktop"].compactMap { scope[$0] as? [String: Any] }
            for holder in holders {
                guard let content = holder["Content"] as? [String: Any],
                      let choice = (content["Choices"] as? [[String: Any]])?.first,
                      let provider = choice["Provider"] as? String else { continue }
                let configuration = (choice["Configuration"] as? Data).flatMap(plist) as? [String: Any]
                let options = (content["EncodedOptionValues"] as? Data).flatMap(plist) as? [String: Any]
                let values = options?["values"] as? [String: Any]
                let variant = ((values?["aerialVariant"] as? [String: Any])?["picker"] as? [String: Any])?["_0"] as? [String: Any]
                return StoreChoice(provider: provider, assetID: configuration?["assetID"] as? String,
                                   variantID: variant?["id"] as? String)
            }
        }
        return nil
    }

    private static func plist(_ data: Data) -> Any? {
        try? PropertyListSerialization.propertyList(from: data, format: nil)
    }
}

/// The aerials' catalogue (`manifest/entries.json`): which videos exist and what they are.
nonisolated struct AerialEntries: Sendable {
    struct Asset: Sendable, Equatable {
        var id: String
        var categories: [String]
        var subcategories: [String]
        var appearance: String?
        var orientation: String?
    }

    var assets: [Asset]

    /// The category of the system's dynamic wallpapers (the default macOS one among them).
    static let dynamicCategory = "dynamic-aerials"

    static let catalogue = WallpaperSource.aerialsDirectory.appendingPathComponent("manifest/entries.json")

    static func load() -> AerialEntries {
        guard let data = try? Data(contentsOf: catalogue) else { return AerialEntries(assets: []) }
        return parse(data)
    }

    static func parse(_ data: Data) -> AerialEntries {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = root["assets"] as? [[String: Any]] else { return AerialEntries(assets: []) }
        return AerialEntries(assets: raw.compactMap { entry in
            guard let id = entry["id"] as? String else { return nil }
            let variant = entry["variant"] as? [String: Any]
            return Asset(id: id,
                         categories: entry["categories"] as? [String] ?? [],
                         subcategories: entry["subcategories"] as? [String] ?? [],
                         appearance: variant?["appearance"] as? String,
                         orientation: variant?["orientation"] as? String)
        })
    }

    /// The default wallpaper's landscape video in one appearance.
    func defaultAsset(light: Bool) -> String? {
        let appearance = light ? "light" : "dark"
        return assets.first {
            $0.categories.contains(Self.dynamicCategory) && $0.appearance == appearance && $0.orientation != "portrait"
        }?.id
    }

    /// The video a store choice shows: its chosen variant, the asset itself, or — when it names a
    /// group (the dynamic default) — the group's landscape video in the current appearance.
    func asset(for choice: StoreChoice, dark: Bool) -> String? {
        if let variant = choice.variantID, assets.contains(where: { $0.id == variant }) { return variant }
        guard let id = choice.assetID else { return nil }
        if assets.contains(where: { $0.id == id }) { return id }
        let members = assets.filter { $0.subcategories.contains(id) && $0.orientation != "portrait" }
        return (members.first { $0.appearance == (dark ? "dark" : "light") } ?? members.first)?.id
    }
}

// MARK: - Drawn wallpapers

/// The macOS default wallpaper's look — folds of light over a deep violet (or, light, over sand
/// and warm grey) with bright rims — drawn: what shows while the real picture loads, and on a Mac
/// that has not downloaded it.
struct DefaultWallpaper: View {
    var light = false

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let base = light
                ? [Color(red: 0.74, green: 0.66, blue: 0.56), Color(red: 0.55, green: 0.48, blue: 0.42), Color(red: 0.62, green: 0.63, blue: 0.70)]
                : [Color(red: 0.13, green: 0.12, blue: 0.22), Color(red: 0.07, green: 0.07, blue: 0.14), Color(red: 0.22, green: 0.24, blue: 0.40)]
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: base), startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            // Four folds sweeping from the lower left to the top, each lit along its edge.
            let folds: [(start: CGFloat, top: CGFloat, bend: CGFloat)] = [(0.0, 0.34, 0.28), (0.02, 0.72, 0.45), (0.3, 0.98, 0.5), (0.68, 1.05, 0.4)]
            for (index, fold) in folds.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: fold.start * w, y: h))
                path.addCurve(to: CGPoint(x: fold.top * w, y: 0),
                              control1: CGPoint(x: (fold.start + fold.bend) * w, y: h * 0.45),
                              control2: CGPoint(x: (fold.top - fold.bend * 0.3) * w, y: h * 0.5))
                path.addLine(to: CGPoint(x: w * 1.2, y: 0))
                path.addLine(to: CGPoint(x: w * 1.2, y: h))
                path.closeSubpath()
                let shade = light
                    ? Color(red: 0.86 - 0.05 * Double(index), green: 0.82 - 0.06 * Double(index), blue: 0.78 - 0.02 * Double(index))
                    : Color(red: 0.16 + 0.03 * Double(index), green: 0.16 + 0.03 * Double(index), blue: 0.30 + 0.05 * Double(index))
                context.fill(path, with: .linearGradient(Gradient(colors: [shade.opacity(0.9), shade.opacity(0.35)]),
                                                         startPoint: CGPoint(x: fold.start * w, y: h), endPoint: CGPoint(x: fold.top * w, y: 0)))
                context.stroke(path, with: .color(light ? .white.opacity(0.7) : Color(red: 0.62, green: 0.62, blue: 0.95).opacity(0.7)),
                               lineWidth: max(1, w / 500))
            }
        }
    }
}

/// Black and white squares, like an image editor's transparency grid at full contrast.
struct Checkerboard: View {
    var square: CGFloat = 16

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            var squares = Path()
            let columns = Int((size.width / square).rounded(.up)), rows = Int((size.height / square).rounded(.up))
            for row in 0..<rows {
                for column in 0..<columns where (row + column) % 2 == 0 {
                    squares.addRect(CGRect(x: CGFloat(column) * square, y: CGFloat(row) * square, width: square, height: square))
                }
            }
            context.fill(squares, with: .color(.black))
        }
    }
}

// MARK: - Picker

/// The preview wallpapers as a choice bar, the same system tab bar as every other row of choices
/// in Settings (`choiceBar()`: its thumb slides, drags and animates as theirs do), each segment a
/// picture of the wallpaper beside its name.
struct WallpaperBar: View {
    @Binding var selection: DesktopBackdropStyle
    @State private var swatches: [DesktopBackdropStyle: NSImage] = [:]

    var body: some View {
        let styles = DesktopBackdropStyle.offered
        SegmentBar(
            titles: styles.map(\.title),
            images: styles.map { swatches[$0] ?? WallpaperSwatch.drawn($0) },
            selection: Binding(get: { styles.firstIndex(of: selection) ?? 0 },
                               set: { selection = styles[$0] })
        )
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Preview Wallpaper")
        .task {
            for style in styles where style != .checkerboard {
                guard let picture = await WallpaperLibrary.shared.image(for: style, detail: .swatch) else { continue }
                swatches[style] = WallpaperSwatch.make(style, picture: picture)
            }
        }
    }
}

/// The system's segmented control — what `choiceBar()` draws — filling its width, each segment an
/// image beside its title (SwiftUI's tab bar drops the images and keeps to its titles' width).
struct SegmentBar: NSViewRepresentable {
    let titles: [String]
    let images: [NSImage]
    @Binding var selection: Int

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(labels: titles, trackingMode: .selectOne,
                                         target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        // The tabs role and the capsule corners: exactly the bar `choiceBar()` draws.
        control.role = .tabs
        control.borderShape = .capsule
        control.segmentDistribution = .fillEqually
        control.controlSize = .extraLarge
        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.selection = $selection
        if control.segmentCount != titles.count { control.segmentCount = titles.count }
        for index in titles.indices {
            control.setLabel(titles[index], forSegment: index)
            if index < images.count, control.image(forSegment: index) !== images[index] {
                control.setImage(images[index], forSegment: index)
            }
            control.setImageScaling(.scaleProportionallyDown, forSegment: index)
        }
        if control.selectedSegment != selection { control.selectedSegment = selection }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSSegmentedControl, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? nsView.intrinsicContentSize.width, height: nsView.intrinsicContentSize.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    final class Coordinator: NSObject {
        var selection: Binding<Int>

        init(selection: Binding<Int>) { self.selection = selection }

        @objc func changed(_ control: NSSegmentedControl) {
            selection.wrappedValue = control.selectedSegment
        }
    }
}

/// A wallpaper's small picture for a segment: filled, rounded, with a hairline edge. A bitmap,
/// since a segment's image is an image, not a view.
@MainActor enum WallpaperSwatch {
    static let size = CGSize(width: 36, height: 21)
    static let radius: CGFloat = 4
    /// Transparent room around the picture, so it does not touch the segment's top and bottom
    /// (the segment's height is the system's), and after it before the title.
    static let margin: CGFloat = 2
    static let verticalMargin: CGFloat = 4
    static let gap: CGFloat = 7

    /// The picture, or (while it loads, and for the checkerboard) the drawn wallpaper.
    static func make(_ style: DesktopBackdropStyle, picture: NSImage?) -> NSImage {
        let canvas = CGSize(width: margin + size.width + gap, height: size.height + 2 * verticalMargin)
        // Drawn now, into a small bitmap of its own. An NSImage with a drawing handler draws lazily
        // and keeps what the handler captured — the full-size wallpaper, ~9 MB each — for as long as
        // the swatch lives (measured: three of them outlived Settings).
        let scale: CGFloat = 2
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas.width * scale),
                                            pixelsHigh: Int(canvas.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                            bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return NSImage(size: canvas) }
        bitmap.size = canvas
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        // The bitmap is in pixels, the drawing below in points.
        context.cgContext.scaleBy(x: scale, y: scale)
        defer { NSGraphicsContext.restoreGraphicsState() }
        let draw = { () -> Bool in
            let rect = CGRect(origin: CGPoint(x: margin, y: verticalMargin), size: size)
            let clip = NSBezierPath(roundedRect: rect.insetBy(dx: 0.25, dy: 0.25), xRadius: radius, yRadius: radius)
            NSGraphicsContext.saveGraphicsState()
            clip.addClip()
            if let picture, picture.size.width > 0, picture.size.height > 0 {
                // Aspect fill, from the top (a preview is the top of a screen).
                let scale = max(rect.width / picture.size.width, rect.height / picture.size.height)
                let drawn = CGSize(width: picture.size.width * scale, height: picture.size.height * scale)
                picture.draw(in: CGRect(x: rect.midX - drawn.width / 2, y: rect.maxY - drawn.height,
                                        width: drawn.width, height: drawn.height))
            } else if style == .checkerboard {
                NSColor.white.setFill()
                rect.fill()
                NSColor.black.setFill()
                let square = rect.height / 3
                for row in 0..<3 {
                    for column in 0..<Int((rect.width / square).rounded(.up)) where (row + column) % 2 == 0 {
                        CGRect(x: CGFloat(column) * square, y: CGFloat(row) * square, width: square, height: square).fill()
                    }
                }
            } else {
                NSColor(style == .systemLight ? Color(red: 0.72, green: 0.64, blue: 0.55) : Color(red: 0.16, green: 0.15, blue: 0.28)).setFill()
                rect.fill()
            }
            NSGraphicsContext.restoreGraphicsState()
            NSColor.white.withAlphaComponent(0.28).setStroke()
            clip.lineWidth = 0.5
            clip.stroke()
            return true
        }
        _ = draw()
        context.flushGraphics()
        let image = NSImage(size: canvas)
        image.addRepresentation(bitmap)
        image.isTemplate = false
        return image
    }

    /// Drawn once per style for the first frame, before the picture is in.
    static func drawn(_ style: DesktopBackdropStyle) -> NSImage {
        if let image = placeholders[style] { return image }
        let image = make(style, picture: WallpaperLibrary.shared.cached(style, detail: .swatch))
        placeholders[style] = image
        return image
    }

    private static var placeholders: [DesktopBackdropStyle: NSImage] = [:]

    static func purge() { placeholders.removeAll() }
}

/// The bar as a row of Settings' form, the card rounded concentric with it (`SettingsFormStyle`).
struct WallpaperRow: View {
    @Binding var selection: DesktopBackdropStyle
    @State private var barHeight: CGFloat = 32

    var body: some View {
        WallpaperBar(selection: $selection)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
            .settingsCornerElement(radius: barHeight / 2)
    }
}
