import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Now Playing at every size, without the song's words and with them, to look at: `NI_INSPECT=<folder>
/// Scripts/test.sh --filter SongWithWordsPictures`. Without it, only that they are drawn.
@MainActor struct SongWithWordsPictures {
    static let titles = [("Island Lights", "The Notches"), ("Hírek, Game Awards és GTA VI | APUTEST Podcast - S06E11", "APUTEST")]

    private func widget(_ size: GridSize, _ options: Set<ElementID>, _ title: (String, String)) -> some View {
        let outer = WidgetZoom.designSize(span: size)
        var song = SampleSong.item
        (song.title, song.artist) = title
        let widget = IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: size.width, height: size.height), options: options)
        // (A picture has no glass: where that is round the buttons is drawn grey, or their row could not be judged.)
        let room = WidgetRoom(outer: outer, padding: WidgetMetrics.padding(for: widget)), glass = WidgetPlacement.parts(of: widget, in: room).filter { $0.button != nil }
        return IslandWidgetView(widget: widget, size: outer)
            .frame(width: outer.width, height: outer.height)
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(glass, id: \.id) { part in
                        Capsule().fill(.white.opacity(0.13)).frame(width: part.frame.width, height: part.frame.height)
                            .offset(x: part.frame.minX + room.padding, y: part.frame.minY + room.padding)
                    }
                }
            }
            .environment(\.widgetSampleSong, song)
    }

    @Test(arguments: [false, true]) func everySize(_ hasWords: Bool) throws {
        var options = IslandWidgetKind.nowPlaying.defaultOptions
        if hasWords { options.insert(.lyrics) }
        for (index, title) in Self.titles.enumerated() {
            for height in 2...3 {
                let view = VStack(alignment: .leading, spacing: 10) {
                    ForEach([[6, 7], [8], [9], [10], [11], [12]], id: \.self) { widths in
                        HStack(spacing: 10) { ForEach(widths, id: \.self) { widget(GridSize(width: $0, height: height), options, title) } }
                    }
                }
                .padding(12).background(.black).foregroundStyle(.white)
                .environment(AppModel()).environment(\.isWidgetPreview, true).environment(\.isWidgetSample, true)
                .environment(\.widgetRenderMode, .canvas).environment(\.locale, Locale(identifier: "en_US")).environment(\.colorScheme, .dark)
                try draw(view, "song\(index)-\(height)rows\(hasWords ? "-words" : "")")
            }
        }
    }

    /// With more buttons, and with parts switched off.
    @Test func withoutParts() throws {
        let own = IslandWidgetKind.nowPlaying.defaultOptions.union([.lyrics])
        let options: [Set<ElementID>] = [own.union([.seekButtons]), own.subtracting([.artwork]), own.subtracting([.trackInfo]), own.subtracting([.progress]),
                                         own.subtracting([.playbackButtons]), own.subtracting([.skipButtons]), [.lyrics]]
        for (height, widths) in [(3, [8]), (2, [8, 10])] {
            let view = VStack(alignment: .leading, spacing: 10) {
                ForEach(options, id: \.self) { options in
                    HStack(spacing: 10) { ForEach(widths, id: \.self) { widget(GridSize(width: $0, height: height), options, Self.titles[0]) } }
                }
            }
            .padding(12).background(.black).foregroundStyle(.white)
            .environment(AppModel()).environment(\.isWidgetPreview, true).environment(\.isWidgetSample, true)
            .environment(\.widgetRenderMode, .canvas).environment(\.locale, Locale(identifier: "en_US")).environment(\.colorScheme, .dark)
            try draw(view, "parts-\(height)rows")
        }
    }

    /// The Lyrics widget as small as it goes.
    @Test func smallLyrics() throws {
        let view = VStack(alignment: .leading, spacing: 10) {
            ForEach(1...3, id: \.self) { height in
                HStack(alignment: .top, spacing: 10) {
                    ForEach([2, 3, 4], id: \.self) { width in
                        let size = GridSize(width: width, height: height), outer = WidgetZoom.designSize(span: size)
                        IslandWidgetView(widget: IslandWidget(kind: .lyrics, frame: GridRect(column: 0, row: 0, width: width, height: height), options: IslandWidgetKind.lyrics.defaultOptions), size: outer)
                            .frame(width: outer.width, height: outer.height)
                    }
                }
            }
        }
        .padding(12).background(.black).foregroundStyle(.white)
        .environment(AppModel()).environment(\.isWidgetPreview, true).environment(\.isWidgetSample, true)
        .environment(\.widgetRenderMode, .canvas).environment(\.locale, Locale(identifier: "en_US")).environment(\.colorScheme, .dark)
        try draw(view, "lyrics-small")
    }

    private func draw(_ view: some View, _ name: String) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        guard let folder = ProcessInfo.processInfo.environment["NI_INSPECT"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }
}
