import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

@Suite("The panel's page built in the hover delay")
struct PanelPrewarmTests {
    @Test func aShortDelayHasNoRoomForIt() {
        #expect(PanelPrewarm.firstLook(delay: 0) == nil)
        #expect(PanelPrewarm.firstLook(delay: 0.03) == nil)
        // The shortest delays the slider offers that have a page begun in them.
        #expect(PanelPrewarm.firstLook(delay: 0.05).map { $0 > 0.015 && $0 < 0.02 } == true)
    }

    /// Never at once (a pointer passing by is still there then), and never too late to be done.
    @Test func theFirstLookLeavesTheDelaysStartAlone() throws {
        for delay in stride(from: 0.1, through: Preferences.hoverDelayRange.upperBound, by: 0.05) {
            let first = try #require(PanelPrewarm.firstLook(delay: delay))
            #expect(first >= 0.03 && first < delay)
            #expect(delay - first <= PanelPrewarm.lead + 1e-9)
        }
        #expect(PanelPrewarm.firstLook(delay: 0.8).map { abs($0 - 0.6) < 1e-9 } == true)
    }

    @Test func aPointerThatCrossesTheNotchWithoutOpeningItBuildsNothing() {
        // Out again within the standard delay: across the notch at 1850 points a second or more.
        #expect(PanelPrewarm.decide(moved: 1850 * 0.035, elapsed: 0.035, remaining: 0.065) == .lookAgain)
        #expect(PanelPrewarm.decide(moved: 0, elapsed: 0.035, remaining: 0.065) == .build(lowered: false))
        #expect(PanelPrewarm.decide(moved: 12, elapsed: 0.035, remaining: 0.065) == .build(lowered: false))
    }

    /// On the efficiency cores only where it is done before the opening.
    @Test func loweredOnlyWithTimeForIt() {
        #expect(PanelPrewarm.decide(moved: 0, elapsed: 0.07, remaining: 0.13) == .build(lowered: true))
        #expect(PanelPrewarm.decide(moved: 0, elapsed: 0.035, remaining: 0.065) == .build(lowered: false))
        #expect(PanelPrewarm.decide(moved: 0, elapsed: 0.1, remaining: -0.01) == .build(lowered: false))
    }

    /// The pointer resting on the notch asks for the page before the panel opens; one that has left
    /// again asks for nothing. (A pretended pointer: the real one is left where it is.)
    @Test @MainActor func onlyAPointerThatStaysAsksForIt() async throws {
        let name = "ni2.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = Preferences(defaults: defaults)
        preferences.hapticsEnabled = false
        preferences.hoverDelay = Preferences.hoverDelayRange.upperBound
        let model = AppModel(preferences: preferences)
        let controller = try #require(model.controller)

        controller.simulatePointer(inside: true)
        controller.simulatePointer(inside: false)
        try await Task.sleep(for: .seconds(1))
        #expect(model.island.panelPrewarm == 0)
        #expect(!model.island.presentation.isOpen)

        // Again if other suites kept the main thread past the whole delay, or a button was down.
        for _ in 0..<5 where model.island.panelPrewarm == 0 {
            controller.simulatePointer(inside: true)
            for _ in 0..<200 where !model.island.presentation.isOpen { try await Task.sleep(for: .milliseconds(10)) }
            controller.simulatePointer(inside: false)
            controller.collapse()
        }
        #expect(model.island.panelPrewarm == 1)
    }

    /// From an empty notch, with no page kept: the root has no content stack, and builds one, with the
    /// page in it, without a change of the presentation. In a window that is never shown.
    @Test @MainActor func aPageIsBuiltAtRest() async throws {
        let model = AppModel()
        let host = NSHostingView(rootView: IslandRootView().environment(model))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 200, height: 40)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(50))
        #expect(model.island.presentation == .idle)
        #expect(!model.island.isPanelKept)
        let atRest = Self.count(host)
        let looked = try Self.picture(host)

        model.island.prewarmPanel()
        #expect(model.island.isPrewarmingPanel)
        for _ in 0..<200 where !model.island.isPanelKept {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.island.isPanelKept)
        #expect(!model.island.isPrewarmingPanel)
        #expect(model.island.presentation == .idle)
        host.layoutSubtreeIfNeeded()
        #expect(Self.count(host) > atRest)
        // Nothing of it is seen, and the notch still answers the pointer.
        #expect(try Self.picture(host) == looked)
        // Kept: asked for again, nothing is on its way.
        model.island.prewarmPanel()
        #expect(!model.island.isPrewarmingPanel)
        window.contentView = nil
    }

    @MainActor private static func picture(_ view: NSView) throws -> [UInt8] {
        let width = Int(view.bounds.width), height = Int(view.bounds.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                                 bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            view.layer?.render(in: context)
        }
        return bytes
    }

    @MainActor private static func count(_ view: NSView) -> Int {
        var layers = 0
        func visit(_ layer: CALayer) {
            layers += 1
            layer.sublayers?.forEach(visit)
        }
        view.layer.map(visit)
        return layers + view.subviews.reduce(0) { $0 + 1 + count($1) }
    }
}
