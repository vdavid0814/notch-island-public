import Foundation
import Testing
@testable import NotchIslandKit

@Suite struct SystemCardLifetimesTests {
    @Test func startsFromTheMeasuredTimes() {
        let lifetimes = SystemCardLifetimes()
        #expect(lifetimes.lifetime("volume") == 1.56)
        #expect(lifetimes.lifetime("airPods") == 4.48)
        #expect(lifetimes.lifetime("airPodsMode") == 4.55)
    }

    /// A card kept up by swipes that moved no volume (2.66–2.92 s, seen) must not make the cover stay
    /// too long on the next card, as the old running average did.
    @Test func aLongCardNowAndThenDoesNotMoveTheEstimate() {
        var lifetimes = SystemCardLifetimes()
        for stayed in [1.57, 1.59, 2.92, 1.54, 1.55, 2.66, 1.56] { lifetimes.learn("volume", stayed: stayed) }
        #expect(abs(lifetimes.lifetime("volume") - 1.57) < 0.001)
    }

    @Test func ignoresImplausibleTimesAndKeepsTheLastFew() {
        var lifetimes = SystemCardLifetimes()
        let tooShort = lifetimes.learn("volume", stayed: 0.05)
        let tooLong = lifetimes.learn("volume", stayed: 9)
        #expect(!tooShort && !tooLong)
        for index in 0..<10 { lifetimes.learn("airPods", stayed: 4.4 + Double(index) / 100) }
        #expect(lifetimes.samples["airPods"]?.count == SystemCardLifetimes.kept)
        #expect(lifetimes.samples["volume"] == nil)
    }

    @Test func survivesARelaunch() throws {
        let defaults = try #require(UserDefaults(suiteName: "SystemCardLifetimesTests"))
        defaults.removePersistentDomain(forName: "SystemCardLifetimesTests")
        var lifetimes = SystemCardLifetimes()
        lifetimes.learn("airPods", stayed: 4.5)
        lifetimes.save(to: defaults)
        #expect(SystemCardLifetimes.load(from: defaults).lifetime("airPods") == 4.5)
        defaults.removePersistentDomain(forName: "SystemCardLifetimesTests")
    }
}
