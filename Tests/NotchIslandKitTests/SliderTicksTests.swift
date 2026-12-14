import Foundation
import Testing
@testable import NotchIslandKit

/// Where a slider's trackpad ticks fall (`SliderTicks`): at its own steps, or every percent without.
@Suite struct SliderTicksTests {
    @Test func noStepTicksEveryPercent() {
        #expect(SliderTicks.step(for: 0...1, own: nil) == 0.01)
        #expect(SliderTicks.step(for: 0...100, own: 0) == 1)
    }

    @Test func ownStepTicksAtEachStepEvenWhenFinerThanAPercent() {
        // Animation length: 0.2–1.5 s in 10 ms steps, 130 clicks across.
        #expect(SliderTicks.step(for: 0.2...1.5, own: 0.01) == 0.01)
        #expect(SliderTicks.index(of: 0.41, in: 0.2...1.5, step: 0.01) == 21)
        // Never finer than a thousandth of the range.
        #expect(SliderTicks.step(for: 0...1, own: 0.0001) == 0.001)
    }

    @Test func coarserStepTicksAtEachStep() {
        #expect(SliderTicks.step(for: 0.5...10, own: 0.5) == 0.5)
        #expect(SliderTicks.step(for: 8...48, own: 1) == 1)
    }

    @Test func snappedValuesSitExactlyOnTheirStep() {
        // 0.3 is not exact in binary: still step 30, never 29.
        #expect(SliderTicks.index(of: 0.3, in: 0...1, step: 0.01) == 30)
        #expect(SliderTicks.index(of: 0.29, in: 0...1, step: 0.01) == 29)
        #expect(SliderTicks.index(of: 2.5, in: 0.5...10, step: 0.5) == 4)
    }

    @Test func outOfRangeIsClamped() {
        #expect(SliderTicks.index(of: -1, in: 0...1, step: 0.01) == 0)
        #expect(SliderTicks.index(of: 2, in: 0...1, step: 0.01) == 100)
        #expect(SliderTicks.index(of: 5, in: 1...1, step: 0.01) == 0)
    }

    @Test func aStepEndingOffTheGridEndsOnItsEnd() {
        // A text's largest size, its box's: 4…31.6 pt in whole points, the last step 31.6.
        let steps = SliderSteps(range: 4...31.6, step: 1)
        #expect(steps.count == 28)
        #expect(steps.value(27) == 31)
        #expect(steps.value(28) == 31.6)
        #expect(steps.index(of: 31.6) == 28)
        // On the grid: 0.2…1.5 s in 10 ms, 130 steps, the last 1.5 s.
        let delay = SliderSteps(range: 0.2...1.5, step: 0.01)
        #expect(delay.count == 130)
        #expect(abs(delay.value(44) - 0.64) < 1e-9)
    }

    @Test func aCreepingPointerSettlesOnceAStep() {
        // On step 64: the edge to 65 is at 64.5, the move comes at 64.75.
        #expect(SliderTicks.settled(64.5, committed: 64) == 64)
        #expect(SliderTicks.settled(64.74, committed: 64) == 64)
        #expect(SliderTicks.settled(64.75, committed: 65 - 1) == 65)
        // Jittering back over the edge does not go back.
        #expect(SliderTicks.settled(64.45, committed: 65) == 65)
        #expect(SliderTicks.settled(64.25, committed: 65) == 64)
        // A jump goes straight there.
        #expect(SliderTicks.settled(80.1, committed: 64) == 80)
    }

    /// A slow drag with the pointer trembling ±0.2 of a step as it creeps across 10 steps: as many
    /// clicks as steps.
    @Test func aTremblingSlowDragClicksOncePerStep() {
        var committed = 0
        var changes = 0
        var position = 0.0
        var tremble = 1.0
        while position < 10 {
            position += 0.01
            tremble = -tremble
            let next = SliderTicks.settled(position + 0.2 * tremble, committed: committed)
            if next != committed { changes += 1; committed = next }
        }
        #expect(changes == 10)
        #expect(committed == 10)
    }

    @Test func sliderStepsMayClickEveryFrame() {
        var throttle = HapticThrottle()
        func admit(_ event: Haptics.Event, at time: TimeInterval) -> Bool { throttle.admit(event, at: time) }
        #expect(admit(.step, at: 1.000))
        #expect(!admit(.step, at: 1.010))
        #expect(admit(.step, at: 1.017))
        // Volume keys keep their own 40 ms.
        #expect(admit(.tick, at: 1.017))
        #expect(!admit(.tick, at: 1.040))
    }
}
