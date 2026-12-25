import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The made-up words at every size, and what stands in their place where there are none, to look at: `NI_INSPECT=<folder>
/// Scripts/test.sh --filter LyricsPictures`. Without it, only that they are drawn.
@MainActor struct LyricsPictures {
    private func draw(_ name: String, _ size: CGSize, _ scheme: ColorScheme = .dark, @ViewBuilder _ view: () -> some View) throws {
        let host = NSHostingView(rootView: view().frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(scheme == .dark ? Color.black : Color(white: 0.8)).foregroundStyle(scheme == .dark ? .white : .black)
            .environment(\.locale, Locale(identifier: "en_US")).environment(\.colorScheme, scheme))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -6000, y: -6000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        // (The layers themselves: the words are layers of their own, which a view does not draw.)
        let image = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2, bitsPerSample: 8, samplesPerPixel: 4,
                                                  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let context = try #require(NSGraphicsContext(bitmapImageRep: image)).cgContext
        window.displayIfNeeded()
        CATransaction.flush()
        if host.layer?.isGeometryFlipped == true { context.translateBy(x: 0, y: size.height * 2); context.scaleBy(x: 2, y: -2) } else { context.scaleBy(x: 2, y: 2) }
        host.layer?.render(in: context)
        guard let folder = ProcessInfo.processInfo.environment["NI_INSPECT"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    private func model(_ kind: LyricsDemo.Kind = .timed, at position: TimeInterval = 28) -> AppModel {
        let model = AppModel()
        model.media.injectDemo(NowPlayingItem(title: "Island Lights", artist: "The Notches", album: "", duration: 214, artworkData: nil, bundleIdentifier: nil), playing: true)
        model.media.send(.seek(position))
        var demo = LyricsDemo()
        demo.kind = kind
        model.lyrics.start(model)
        model.lyrics.demo(demo)
        return model
    }

    private func widget(_ cells: (Int, Int), _ kind: LyricsDemo.Kind = .timed, at position: TimeInterval = 28) -> some View {
        let rect = GridRect(column: 0, row: 0, width: cells.0, height: cells.1), size = WidgetZoom.designSize(span: rect.size)
        return IslandWidgetView(widget: IslandWidget(kind: .lyrics, frame: rect, options: IslandWidgetKind.lyrics.defaultOptions), size: size)
            .frame(width: size.width, height: size.height)
            .environment(model(kind, at: position))
    }

    @Test(arguments: [ColorScheme.dark, .light]) func sizes(_ scheme: ColorScheme) throws {
        try draw("lyrics-sizes-\(scheme)", CGSize(width: 760, height: 660), scheme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) { widget((3, 1)); widget((5, 1)); widget((4, 1), .plain) }
                HStack(alignment: .top, spacing: 12) { widget((3, 2)); widget((5, 2)); widget((4, 2), .plain) }
                HStack(alignment: .top, spacing: 12) { widget((3, 3)); widget((5, 3)); widget((4, 3), .plain) }
                HStack(alignment: .top, spacing: 12) { widget((5, 3), at: 62); widget((7, 3), at: 3) }
            }
            .padding(12)
        }
    }

    /// As Customize and the gallery draw it: one picture, in which no AppKit view may be.
    @Test func asAPicture() throws {
        try draw("lyrics-still", CGSize(width: 520, height: 260)) {
            HStack(alignment: .top, spacing: 12) {
                still((3, 1)); still((3, 2)); still((5, 3))
            }
            .padding(12)
        }
    }

    private func still(_ cells: (Int, Int)) -> some View {
        widget(cells).environment(\.widgetRenderMode, .canvas).environment(\.isWidgetPreview, true).drawingGroup()
    }

    @Test func withoutWords() throws {
        try draw("lyrics-none", CGSize(width: 860, height: 620)) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array([[LyricsDemo.Kind.off, .searching], [.missing, .instrumental], [.unreachable, .browser], [.notASong]].enumerated()), id: \.offset) { _, kinds in
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(kinds, id: \.self) { kind in
                            widget((3, 1), kind)
                            widget((4, 2), kind)
                        }
                    }
                }
            }
            .padding(12)
        }
    }

    @Test func underTheNotch() throws {
        for (name, position) in [("usual", 28.0), ("short", 83), ("long", 62)] {
            let model = model(at: position), layout = model.layout
            let split = NotchSplit(layout: layout, presentation: .compact(.nowPlaying), outerInset: Metrics.Compact.inset, clearance: Metrics.Compact.notchClearance)
            #expect(model.lyrics.isUnderNotch)
            try draw("lyrics-pill-" + name, layout.size(for: .compact(.lyrics))) {
                LyricsCompact(split: split, glyphSide: layout.notch.height - 2 * Metrics.Compact.inset).environment(model)
            }
        }
    }
}
