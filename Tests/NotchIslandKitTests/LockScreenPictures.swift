import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The Lock Screen's pill and card with made-up songs, long ones among them, to look at: `NI_INSPECT=<folder>
/// Scripts/test.sh --filter LockScreenPictures`. Without it, only that they are drawn. No window comes up over the screen.
@MainActor struct LockScreenPictures {
    private func draw(_ name: String, _ size: CGSize, _ model: AppModel, @ViewBuilder _ view: () -> some View) throws {
        let host = NSHostingView(rootView: view().frame(width: size.width, height: size.height).background(.black).foregroundStyle(.white)
            .environment(model).environment(\.locale, Locale(identifier: "en_US")).environment(\.colorScheme, .dark))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -6000, y: -6000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        guard let folder = ProcessInfo.processInfo.environment["NI_INSPECT"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    @Test func cards() throws {
        let model = AppModel(), size = LockScreenLayout.card(model.layout)
        func song(_ title: String, _ artist: String, _ duration: TimeInterval?) -> NowPlayingItem {
            NowPlayingItem(title: title, artist: artist, album: "", duration: duration, artworkData: nil, bundleIdentifier: nil)
        }
        for (name, item, playing) in [("usual", song("Island Lights", "The Notches", 214), true), ("paused", song("Island Lights", "The Notches", 214), false),
                                      ("long", song("A made-up title that goes on for much longer than the card is wide, live at the harbour", "The Notches with the Whole Harbour Orchestra", 4214), true),
                                      ("station", song("Island Radio", "", nil), true), ("rtl", song("שיר לדוגמה על האי", "הלהקה", 90), true)] {
            model.media.injectDemo(item, playing: playing)
            try draw("card-" + name, size, model) { LockScreenCard(size: size, pill: .song) }
        }
        model.timers.start(duration: 5400)
        defer { model.timers.cancel() }
        try draw("card-timer", size, model) { LockScreenCard(size: size, pill: .countdown) }
    }

    @Test func pills() throws {
        let model = AppModel()
        model.media.injectDemo(NowPlayingItem(title: "Island Lights", artist: "The Notches", album: "", duration: 214, artworkData: nil, bundleIdentifier: nil), playing: true)
        model.power.injectDemo(PowerState(hasBattery: true, level: 100, isCharging: true, isPluggedIn: true, isCharged: false, minutesRemaining: 1, isLowPowerMode: false), event: nil)
        model.timers.start(duration: 299)
        defer { model.timers.cancel() }
        for (name, pill) in [("song", LockScreenContent.Pill.song), ("countdown", .countdown), ("stopwatch", .stopwatch), ("charge", .charge)] {
            try draw("lockpill-" + name, LockScreenLayout.size(model.layout, pill: pill, isOpen: false), model) { LockScreenPill(pill: pill) }
        }
    }
}
