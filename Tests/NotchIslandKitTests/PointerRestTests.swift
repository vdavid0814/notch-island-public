import CoreGraphics
import Testing
@testable import NotchIslandKit

@MainActor @Suite struct PointerRestTests {
    /// Dec 24: a question came up under a pointer nobody held, stayed for good and kept an event's notice away.
    @Test func aPointerLeftThereHoldsNothingUntilItMoves() {
        let rest = PointerRest()
        var place = CGPoint(x: 700, y: 40), moves = 0
        (rest.location, rest.sinceMove, rest.moved) = ({ place }, { 300 }, { moves += 1 })
        rest.shows(.agentRequest)
        #expect(rest.isResting)
        place.x += 1
        rest.look()
        #expect(rest.isResting && moves == 0)
        place.x += 10
        rest.look()
        #expect(!rest.isResting && moves == 1)
        // The next question in the same banner: its user is still there.
        rest.shows(.agentRequest)
        #expect(!rest.isResting)
    }

    @Test func aPointerInUseHoldsAtOnce() {
        let rest = PointerRest()
        rest.sinceMove = { 0.2 }
        rest.shows(.meeting)
        #expect(!rest.isResting)
        rest.shows(nil)
        #expect(!rest.isResting)
    }
}
