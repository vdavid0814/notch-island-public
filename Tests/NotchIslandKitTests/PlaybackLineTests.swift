import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The line and the times under it show one position, whatever changes while the track plays.
@Suite struct PlaybackLineTests {
    @Observable final class Song {
        var clock: PlaybackClock?
        var duration: TimeInterval? = 160
        var isPlaying = true
        let panel = PanelHiding(false)
    }

    private struct Page: View {
        let song: Song
        var body: some View {
            PlaybackScrubber(clock: song.clock, duration: song.duration, isPlaying: song.isPlaying, track: "song")
                .environment(\.panelHiding, song.panel)
                .frame(width: 200, height: 40)
        }
    }

    private static func line(_ view: NSView) -> PlayedLineView? {
        if let view = view as? PlayedLineView { return view }
        return view.subviews.lazy.compactMap(line).first
    }

    /// The line comes to where the clock says the track is, and the clock is all it goes by: how busy the Mac is does not count.
    private func follows(_ song: Song, _ window: NSWindow) async throws -> Bool {
        for _ in 0..<200 {
            try await Task.sleep(for: .milliseconds(50))
            window.contentView?.layoutSubtreeIfNeeded()
            guard let line = window.contentView.flatMap(Self.line), let clock = song.clock, let duration = song.duration else { continue }
            if abs(line.playedNow - clock.position(at: .now) / duration) < 0.01, try isDrawn(line, song) { return true }
        }
        return false
    }

    /// What is drawn, not only what is reckoned: while it plays and is seen, one run of its layer from there to the end.
    private func isDrawn(_ line: PlayedLineView, _ song: Song) throws -> Bool {
        let fill = try #require(line.layer?.sublayers?.first)
        guard let run = fill.animation(forKey: PlayedLineView.animationKey) as? CAKeyframeAnimation else {
            return !song.isPlaying && abs(fill.bounds.width / line.bounds.width - line.playedNow) < 0.01
        }
        guard song.isPlaying, let first = run.values?.first as? Double, let duration = song.duration else { return false }
        return abs(first / line.bounds.width + run.duration / duration - 1) < 0.01
    }

    @Test func theLineFollowsTheTimes() async throws {
        let song = Song()
        func at(_ seconds: Double) { song.clock = PlaybackClock(elapsed: seconds, at: .now, rate: song.isPlaying ? 1 : 0) }
        at(20)
        song.duration = 400
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 40), styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Page(song: song).environment(AppModel()))
        defer { window.contentView = nil }
        #expect(try await follows(song, window))

        // Later the player says the length more exactly: the line fell back to where it had been at the last seek.
        try await Task.sleep(for: .seconds(3))
        song.duration = 120
        #expect(try await follows(song, window))

        // A seek, a pause, on again.
        at(60)
        #expect(try await follows(song, window))
        song.isPlaying = false
        at(61)
        #expect(try await follows(song, window))
        song.isPlaying = true
        at(61)
        #expect(try await follows(song, window))

        // The panel closed, another track meanwhile, and open again.
        song.panel.isHidden = true
        at(0)
        song.duration = 100
        try await Task.sleep(for: .seconds(3))
        song.panel.isHidden = false
        #expect(try await follows(song, window))
    }
}
