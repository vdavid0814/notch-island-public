import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The page picker's own bar (`PageBar`): the system's, as SwiftUI's `Picker` sets it up.
@MainActor @Suite(.serialized) struct PageBarTests {
    @Observable final class Shown {
        var index = 0
        var refuses: Set<Int> = []
        var segments = ["house", "battery.100", "bolt.fill", "tray"].map { PageBar.Segment(title: $0, symbol: $0, tint: nil) }
    }

    private struct Host: View {
        let shown: Shown
        let size: ControlSize
        var body: some View {
            VStack {
                PageBar(label: "Page", segments: shown.segments, selection: Binding { shown.index } set: { if !shown.refuses.contains($0) { shown.index = $0 } })
                    .fixedSize()
                Picker("Page", selection: .constant(0)) {
                    ForEach(Array(shown.segments.enumerated()), id: \.offset) { Label($1.title, systemImage: $1.symbol).labelStyle(.iconOnly).tag($0) }
                }
                .choiceBar().labelsHidden().fixedSize()
            }
            .controlSize(size)
        }
    }

    private func window(_ shown: Shown, size: ControlSize = .small) -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 500, height: 160), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Host(shown: shown, size: size).frame(width: 500, height: 160))
        window.orderFrontRegardless()
        return window
    }

    private func bars(_ window: NSWindow) -> (own: PageBar.Bar?, system: NSSegmentedControl?) {
        func all(_ view: NSView) -> [NSSegmentedControl] { (view as? NSSegmentedControl).map { [$0] } ?? view.subviews.flatMap(all) }
        let found = window.contentView.map(all) ?? []
        return (found.lazy.compactMap { $0 as? PageBar.Bar }.first, found.first { !($0 is PageBar.Bar) })
    }

    private func wait(_ done: () -> Bool) async throws { for _ in 0..<200 where !done() { try await Task.sleep(for: .milliseconds(20)) } }

    @Test(arguments: [ControlSize.mini, .small, .regular]) func isTheSystemsBar(size: ControlSize) async throws {
        let window = window(Shown(), size: size)
        defer { window.close() }
        try await wait { let (own, system) = bars(window); return own.map { $0.frame.width > 0 && $0.frame.width == system?.frame.width } ?? false }
        let (found, other) = bars(window)
        let own = try #require(found), system = try #require(other)
        #expect(own.frame.size == system.frame.size)
        #expect(own.role == system.role && own.borderShape == system.borderShape && own.controlSize == system.controlSize)
        #expect(own.segmentDistribution == system.segmentDistribution)
        #expect(own.font?.pointSize == system.font?.pointSize)
        #expect((0..<4).allSatisfy { own.image(forSegment: $0)?.size == system.image(forSegment: $0)?.size && own.imageScaling(forSegment: $0) == system.imageScaling(forSegment: $0) })
    }

    @Test func aClickPicksAndARefusedOneGoesBack() async throws {
        let shown = Shown(), window = window(shown)
        defer { window.close() }
        try await wait { bars(window).own != nil }
        let own = try #require(bars(window).own)
        func click(_ segment: Int) { own.selectedSegment = segment; own.sendAction(own.action, to: own.target) }
        click(2)
        #expect(shown.index == 2)
        shown.refuses = [3]
        click(3)
        try await wait { own.selectedSegment == 2 }
        #expect(shown.index == 2 && own.selectedSegment == 2)
        shown.index = 1
        try await wait { own.selectedSegment == 1 }
        #expect(own.selectedSegment == 1)
        shown.index = -1
        try await wait { own.selectedSegment == -1 }
        #expect(own.selectedSegment == -1)
    }

    /// A page taken out or given another symbol: drawn and measured anew, without the bar being made again.
    @Test func followsItsSegments() async throws {
        let shown = Shown(), window = window(shown)
        defer { window.close() }
        try await wait { (bars(window).own?.frame.width ?? 0) > 0 }
        let own = try #require(bars(window).own), width = own.frame.width
        shown.segments.removeLast()
        try await wait { own.segmentCount == 3 && own.frame.width < width }
        #expect(own.segmentCount == 3 && own.frame.width < width)
        let before = own.image(forSegment: 0)
        shown.segments[0] = .init(title: "Star", symbol: "star", tint: .init(red: 1, green: 0, blue: 0))
        try await wait { own.image(forSegment: 0) !== before }
        #expect(own.image(forSegment: 0)?.isTemplate == false && own.toolTip(forSegment: 0) == "Star")
        #expect(bars(window).own === own)
    }
}
