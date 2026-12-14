import Testing
@testable import NotchIslandKit

/// Volume and brightness cards go by themselves (asked for, Dec 14): after their time, 3 s later with
/// the pointer on the card, and never while the pointer is on the slider or dragging it.
@Suite struct BannerLingerTests {
    private let t0 = ContinuousClock.now

    @Test func goesAtItsTimeUntouched() {
        var s = BannerSchedule()
        s.post(.level(.volume), duration: .seconds(2), now: t0)
        #expect(s.expiresAt == t0 + .seconds(2))
        #expect(s.expire(now: t0 + .seconds(2)) == .level(.volume))
    }

    @Test func pointerOnTheCardGoesThreeSecondsLater() {
        var s = BannerSchedule()
        s.post(.level(.brightness), duration: .seconds(2), now: t0)
        s.linger()
        s.linger()
        #expect(s.expiresAt == t0 + .seconds(2) + BannerSchedule.cardLinger)
        #expect(s.expire(now: t0 + .seconds(4)) == nil)
        #expect(s.expire(now: t0 + .seconds(5)) == .level(.brightness))
    }

    @Test func aNewCardDoesNotLinger() {
        var s = BannerSchedule()
        s.post(.level(.volume), duration: .seconds(2), now: t0)
        s.linger()
        s.post(.timerFinished, duration: .seconds(2), now: t0)
        #expect(!s.lingers)
        #expect(s.expiresAt == t0 + .seconds(2))
    }

    @Test func onlyTheSliderOrADragHoldsALevelCard() {
        // The pointer on the card but off the slider: not held, it lingers.
        #expect(!BannerHold.isHeld(hasBanner: true, isBannerShowing: true, isPointerInside: true, isInteracting: false,
                                   isLevel: true, isPointerOnSlider: false))
        #expect(BannerHold.lingers(hasBanner: true, isBannerShowing: true, isPointerInside: true, isLevel: true))
        // On the slider, or dragging it: held.
        #expect(BannerHold.isHeld(hasBanner: true, isBannerShowing: true, isPointerInside: true, isInteracting: false,
                                  isLevel: true, isPointerOnSlider: true))
        #expect(BannerHold.isHeld(hasBanner: true, isBannerShowing: true, isPointerInside: false, isInteracting: true,
                                  isLevel: true, isPointerOnSlider: false))
        // Other banners keep being held by the pointer anywhere on them.
        #expect(BannerHold.isHeld(hasBanner: true, isBannerShowing: true, isPointerInside: true, isInteracting: false))
        #expect(!BannerHold.lingers(hasBanner: true, isBannerShowing: true, isPointerInside: true, isLevel: false))
        #expect(BannerKind.levelPill(.volume).isLevel && BannerKind.levelCovering(.volume).isLevel && !BannerKind.timerFinished.isLevel)
    }
}
