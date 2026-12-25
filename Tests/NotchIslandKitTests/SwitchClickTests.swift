import Foundation
import Synchronization
import Testing
@testable import NotchIslandKit

/// One click, one switch: what a switch shows is what the next click goes by. On a made-up Mac: nothing of this one is switched.
@MainActor struct SwitchClickTests {
    /// Takes a switch at once, and for a while goes on saying what it was.
    private final class FakeMac: Sendable {
        struct State {
            var on: [SystemControl: Bool] = [:]
            /// How many reads after a switch still say the old state.
            var lag = 0
            var stale: [SystemControl: (Bool, reads: Int)] = [:]
            var refuses = false
            var asked: [Bool] = []
        }
        let state = Mutex(State())

        var mac: SystemControls.Mac {
            .init { control in
                self.state.withLock { state in
                    if let old = state.stale[control], old.reads > 0 {
                        state.stale[control] = (old.0, old.reads - 1)
                        return old.0
                    }
                    return state.on[control] ?? false
                }
            } set: { control, target in
                self.state.withLock { state in
                    state.asked.append(target)
                    // Taken, it says; nothing changes.
                    guard !state.refuses else { return true }
                    state.stale[control] = (state.on[control] ?? false, state.lag)
                    state.on[control] = target
                    return true
                }
            }
        }
    }

    /// Settling far longer than the app's 5 s: beside the other suites the main thread is held up for longer than that.
    private func controls(_ fake: FakeMac, settle: Duration = .seconds(600)) -> SystemControls {
        SystemControls(mac: fake.mac, readBackDelay: .milliseconds(10), settleTime: settle)
    }

    private func wait(_ what: () -> Bool) async throws {
        for _ in 0..<2000 where !what() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(what())
    }

    @Test(arguments: [SystemControl.bluetooth, .wifi, .nightShift]) func aSlowSwitchDoesNotGoBackByItself(_ control: SystemControl) async throws {
        let fake = FakeMac()
        fake.state.withLock { $0.lag = 4 }
        let controls = controls(fake)
        controls.startObserving(control)
        controls.toggle(control)
        #expect(controls.isOn(control))
        for _ in 0..<15 {
            try await Task.sleep(for: .milliseconds(10))
            #expect(controls.isOn(control))
        }
        // The next click switches it off, and is not "on" once more.
        controls.toggle(control)
        try await wait { fake.state.withLock { $0.asked } == [true, false] }
        try await wait { !controls.isOn(control) && fake.state.withLock { $0.on[control] } == false }
    }

    @Test func twoQuickClicksAreOnAndOff() async throws {
        let fake = FakeMac()
        fake.state.withLock { $0.lag = 2 }
        let controls = controls(fake)
        controls.startObserving(.bluetooth)
        controls.toggle(.bluetooth)
        controls.toggle(.bluetooth)
        #expect(!controls.isOn(.bluetooth))
        try await wait { fake.state.withLock { $0.asked } == [true, false] }
        try await Task.sleep(for: .milliseconds(100))
        #expect(!controls.isOn(.bluetooth))
    }

    @Test func aSwitchTheMacDidNotMakeIsShownAsItIs() async throws {
        let fake = FakeMac()
        fake.state.withLock { $0.refuses = true }
        let controls = controls(fake, settle: .milliseconds(60))
        controls.startObserving(.trueTone)
        controls.toggle(.trueTone)
        #expect(controls.isOn(.trueTone))
        try await wait { !controls.isOn(.trueTone) }
    }

    /// Switched in Control Center with the panel open: seen as the pointer comes back, so one click switches it.
    @Test(arguments: [SystemControl.stageManager, .bluetooth]) func aSwitchMadeElsewhereIsSeenBeforeTheClick(_ control: SystemControl) async throws {
        let fake = FakeMac(), controls = controls(fake)
        controls.startObserving(control)
        fake.state.withLock { $0.on[control] = true }
        controls.pointerCame()
        try await wait { controls.isOn(control) }
        controls.toggle(control)
        try await wait { fake.state.withLock { $0.asked } == [false] }
        #expect(!controls.isOn(control))
    }

    @Test func theMuteKeyIsSeenWithThePointerOnThePanel() {
        let fake = FakeMac(), controls = controls(fake)
        controls.startObserving(.outputMute)
        fake.state.withLock { $0.on[.outputMute] = true }
        controls.soundChanged()
        #expect(controls.isOn(.outputMute))
    }

    /// Its click opens the Battery settings: it is not on by that.
    @Test func lowPowerModeIsNotShownOnByItsClick() {
        let fake = FakeMac(), controls = controls(fake)
        controls.startObserving(.lowPowerMode)
        controls.toggle(.lowPowerMode)
        #expect(!controls.isOn(.lowPowerMode))
    }
}
