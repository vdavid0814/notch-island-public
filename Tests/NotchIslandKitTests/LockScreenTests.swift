import AppKit
import Foundation
import Testing
@testable import NotchIslandKit

@Suite("Lock Screen: what it shows")
struct LockScreenContentTests {
    private typealias State = LockScreenContent.State

    @Test func offUntilTurnedOnAndKeptWhole() throws {
        #expect(!LockScreenSettings().isOn)
        var settings = LockScreenSettings()
        settings.isOn = true
        settings.showsTimer = false
        #expect(try JSONDecoder().decode(LockScreenSettings.self, from: JSONEncoder().encode(settings)) == settings)
        // From an older or a newer version: what is missing is as usual, what is unknown is left.
        let partial = try JSONDecoder().decode(LockScreenSettings.self, from: Data(#"{"showsSong":false,"later":1}"#.utf8))
        #expect(!partial.isOn && !partial.showsSong && partial.showsTimer && partial.showsCharge)
    }

    @Test func nothingToShowIsNoWindow() {
        #expect(LockScreenContent.resolve(State(), LockScreenSettings()) == nil)
        var none = LockScreenSettings()
        (none.showsSong, none.showsTimer, none.showsCharge) = (false, false, false)
        #expect(LockScreenContent.resolve(State(countdown: true, stopwatch: true, song: true, charging: true), none) == nil)
    }

    @Test func sameOrderAsOnTheIsland() {
        let all = LockScreenSettings()
        func pill(_ state: State) -> LockScreenContent.Pill? { LockScreenContent.resolve(state, all)?.pill }
        #expect(pill(State(countdown: true, stopwatch: true, song: true, charging: true)) == .countdown)
        #expect(pill(State(stopwatch: true, song: true, charging: true)) == .stopwatch)
        #expect(pill(State(song: true, charging: true)) == .song)
        #expect(pill(State(charging: true)) == .charge)
    }

    @Test func theSongsCardOpensAlsoUnderATimer() {
        #expect(LockScreenContent.resolve(State(countdown: true, song: true), LockScreenSettings()) == LockScreenContent(pill: .countdown, hasSong: true))
        #expect(LockScreenContent.resolve(State(countdown: true), LockScreenSettings())?.hasSong == false)
        var quiet = LockScreenSettings()
        quiet.showsSong = false
        #expect(LockScreenContent.resolve(State(countdown: true, song: true), quiet) == LockScreenContent(pill: .countdown, hasSong: false))
        #expect(LockScreenContent.resolve(State(song: true), quiet) == nil)
    }

    /// The window's code names none of the parts of the app that hold something private.
    @Test func nothingPrivateIsWithinReach() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Sources/NotchIslandKit")
        for file in ["Features/LockScreen/LockScreenNotch.swift", "Views/LockScreen/LockScreenView.swift"] {
            let code = try String(contentsOf: sources.appending(path: file), encoding: .utf8)
                .split(separator: "\n").filter { !$0.drop { $0 == " " }.hasPrefix("//") }.joined(separator: "\n")
            for part in ["shelf", "clipboard", "calendar", "meetings", "assistant", "siri", "boards", "recorder", "camera", "IslandRootView"] {
                #expect(!code.localizedCaseInsensitiveContains("model.\(part)") && !code.contains("\(part)("), "\(file) reaches \(part)")
            }
            #expect(!code.contains("acceptsKeyboard") && !code.contains("makeKey"), "\(file) takes the keyboard")
        }
    }
}

@Suite("Lock Screen: when it shows")
struct LockScreenPlanTests {
    private func state(on: Bool = true, song: Bool = true, suspended: Bool, lockedAwake: Bool) -> FeatureState {
        var settings = LockScreenSettings()
        settings.isOn = on
        settings.showsSong = song
        return FeatureState(showNowPlaying: true, showLevelHUD: false, replaceSystemHUD: false, accessibilityTrusted: true,
                            shelfEnabled: false, suspended: suspended, lockScreen: settings, lockedAwake: lockedAwake)
    }

    @Test func offItChangesNothing() {
        let use = state(on: false, suspended: false, lockedAwake: false), locked = state(on: false, suspended: true, lockedAwake: true)
        #expect(FeatureState.actions(from: use, to: locked) == [.setSuspended(true)])
        #expect(locked.mediaSuspended)
    }

    @Test func afterTheIslandWentAndGoneBeforeItIsBack() {
        let use = state(suspended: false, lockedAwake: false), locked = state(suspended: true, lockedAwake: true)
        #expect(FeatureState.actions(from: use, to: locked) == [.setSuspended(true), .showLockScreen(true)])
        #expect(FeatureState.actions(from: locked, to: use) == [.showLockScreen(false), .setSuspended(false)])
        #expect(!locked.mediaSuspended && !use.mediaSuspended)
    }

    @Test func aDarkScreenStopsAllOfIt() {
        let locked = state(suspended: true, lockedAwake: true), dark = state(suspended: true, lockedAwake: false)
        #expect(FeatureState.actions(from: locked, to: dark) == [.showLockScreen(false)])
        #expect(dark.mediaSuspended)
    }

    @Test func withoutTheSongThePlayerIsNotListenedTo() {
        #expect(state(song: false, suspended: true, lockedAwake: true).mediaSuspended)
    }

    @Test func lockedWithItsScreenOnOnly() {
        var signals = ActivitySignals()
        #expect(!signals.isLockedAwake)
        signals.apply(.screenLocked)
        #expect(signals.isLockedAwake && signals.isSuspended)
        for (off, on) in [(ActivitySignals.Edge.screensDidSleep, ActivitySignals.Edge.screensDidWake),
                          (.sessionDidResignActive, .sessionDidBecomeActive), (.systemWillSleep, .systemDidWake)] {
            signals.apply(off)
            #expect(!signals.isLockedAwake)
            signals.apply(on)
            #expect(signals.isLockedAwake)
        }
        signals.apply(.screenUnlocked)
        #expect(!signals.isLockedAwake && !signals.isSuspended)
    }
}

@Suite("Lock Screen: its place")
struct LockScreenLayoutTests {
    /// MacBook Pro 14″ and Air at their usual and largest text, a small display without a notch, a 5K one.
    @Test(arguments: [(CGSize(width: 1512, height: 982), CGSize(width: 185, height: 32)), (CGSize(width: 1470, height: 956), CGSize(width: 179, height: 32)),
                      (CGSize(width: 1024, height: 665), CGSize(width: 125, height: 24)), (CGSize(width: 1280, height: 720), CGSize(width: 180, height: 24)),
                      (CGSize(width: 2560, height: 1440), CGSize(width: 180, height: 24)), (CGSize(width: 1800, height: 1169), CGSize(width: 220, height: 38))])
    func atTheTopFarFromThePassword(screen: CGSize, notch: CGSize) {
        let layout = IslandLayout(notch: notch, scale: .standard, screen: screen)
        // A second display, left of and above the first.
        for origin in [CGPoint.zero, CGPoint(x: -1920, y: 300)] {
            let frame = CGRect(origin: origin, size: screen)
            let notchRect = CGRect(x: frame.midX - notch.width / 2, y: frame.maxY - notch.height, width: notch.width, height: notch.height)
            let window = LockScreenLayout.window(layout, notch: notchRect, screen: frame)
            #expect(window.maxY == frame.maxY && abs(window.midX - notchRect.midX) <= 1)
            #expect(window.minX >= frame.minX && window.maxX <= frame.maxX)
            // The top quarter: macOS's password field is in the lower half.
            #expect(window.height <= screen.height / 4)
            for pill in [LockScreenContent.Pill.countdown, .stopwatch, .song, .charge] {
                let rest = LockScreenLayout.size(layout, pill: pill, isOpen: false), open = LockScreenLayout.size(layout, pill: pill, isOpen: true)
                #expect(rest.height == notch.height && rest.width > notch.width)
                #expect(rest.width <= window.width && open.width <= window.width && open.height <= window.height)
            }
        }
    }

    @Test func theCallsAreThere() { #expect(LockScreenSpace.isAvailable) }

    @Test func itsWindowNeverTakesTheKeyboard() {
        let panel = IslandPanel(contentRect: .zero)
        #expect(!panel.canBecomeKey && !panel.canBecomeMain && panel.styleMask.contains(.nonactivatingPanel))
    }

    @Test func demoRoute() throws {
        func parse(_ s: String) -> AppCommand? { URL(string: "notchisland://demo/lockscreen" + s).flatMap(AppCommand.parse) }
        #expect(parse("?on=0") == .demo(.lockScreen(nil)))
        guard case .demo(.lockScreen(let demo?)) = parse("?show=song,timer&open=1") else { Issue.record("not parsed"); return }
        #expect(demo.isOpen && demo.settings.showsSong && demo.settings.showsTimer && !demo.settings.showsCharge)
        #expect(parse("?show=files") == nil)
    }
}
