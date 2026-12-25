import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The gallery's pictures of a widget at its sizes (`GalleryPages`).
@MainActor @Suite struct GalleryPagesTests {
    private static let grids = [BoardGrid.standard, BoardGrid(columns: 6, rows: 2, gap: 5), BoardGrid(columns: 16, rows: 4, gap: 5)]

    /// Its own size among them, each once, smallest first, all of them sizes it can have there.
    @Test(arguments: IslandWidgetKind.allCases) func sizesAreOnesItCanHave(_ kind: IslandWidgetKind) {
        for grid in Self.grids {
            let sizes = kind.gallerySizes(on: grid)
            #expect(sizes.contains(grid.defaultSize(for: kind)))
            #expect(Set(sizes).count == sizes.count && sizes.count <= 8, "\(kind.rawValue): \(sizes)")
            #expect(sizes.allSatisfy { grid.fits($0, kind) }, "\(kind.rawValue): \(sizes)")
            #expect(sizes == sizes.sorted { ($0.height, $0.width) < ($1.height, $1.width) })
        }
        let hasOne = kind.minimumSize == kind.maximumSize
        #expect((kind.gallerySizes(on: .standard).count > 1) != hasOne, "\(kind.rawValue): \(kind.gallerySizes(on: .standard))")
    }

    /// Added as large as its picture showed it, where there is room; else in the size like it that fits.
    @Test func isAddedAtTheSizeShown() {
        for kind in IslandWidgetKind.allCases {
            for size in kind.gallerySizes(on: .standard) {
                var board = WidgetBoard(widgets: [])
                let id = board.add(kind, size: size, near: nil)
                #expect(id.flatMap { board.widget($0) }?.frame.size == size, "\(kind.rawValue) \(size)")
            }
        }
        var board = WidgetBoard(widgets: [IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: 10, height: 3), options: [])])
        let id = board.add(.memory, size: GridSize(width: 4, height: 3), near: nil)
        #expect(id.flatMap { board.widget($0) }?.frame.size == GridSize(width: 2, height: 3))
    }

    @Observable final class Pointer {
        var isOver = false
        var shown = GridSize(width: 3, height: 1)
    }

    /// Wells under each other on a page, the first under the pointer or not.
    private struct Bench: View {
        let pointer: Pointer

        var body: some View {
            @Bindable var pointer = pointer
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(0..<6) { place in
                        GalleryPages(kind: .memory, grid: .standard, sizes: IslandWidgetKind.memory.gallerySizes(on: .standard), shown: $pointer.shown,
                                     isHovered: place == 0 && pointer.isOver)
                    }
                }
            }
        }
    }

    private static func window(_ pointer: Pointer, size: CGSize) -> (NSWindow, NSView) {
        let host = NSHostingView(rootView: Bench(pointer: pointer).environment(AppModel()).environment(\.colorScheme, .dark))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: CGRect(x: 100, y: 100, width: size.width, height: size.height), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        // (Off every screen, or not in one, a scroll view takes no scrolling: there, but unseen.)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
        return (window, host)
    }

    private static func picture(_ view: NSView) -> [UInt8] {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return [] }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap.bitmapData.map { Array(UnsafeBufferPointer(start: $0, count: bitmap.bytesPerRow * bitmap.pixelsHigh)) } ?? []
    }

    /// Two fingers moved sideways over its picture show the next size; up and down, the page scrolls as anywhere else.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil, "beside other suites its events come too far apart to be one swipe"))
    func isSwipedSidewaysAndLetsThePageScroll() async throws {
        let size = CGSize(width: 250, height: 300), pointer = Pointer(), (window, host) = Self.window(pointer, size: size)
        defer { window.orderOut(nil); window.contentView = nil }
        try await Task.sleep(for: .milliseconds(300))
        #expect(Self.scrollViews(in: host).count == 1, "a row is there before the pointer")
        pointer.isOver = true
        for _ in 0..<40 where Self.scrollViews(in: host).count < 2 { try await Task.sleep(for: .milliseconds(50)) }
        let views = Self.scrollViews(in: host)
        let page = try #require(views.first { $0.documentView.map { $0.frame.height > size.height } == true }, "no page")
        let pager = try #require(views.first { $0 !== page }, "no pager")
        func scroll(_ x: Int32, _ y: Int32) async throws {
            for _ in 0..<12 {
                let event = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0))
                pager.scrollWheel(with: try #require(NSEvent(cgEvent: event)))
                try await Task.sleep(for: .milliseconds(12))
            }
            try await Task.sleep(for: .milliseconds(700))
        }
        let start = pager.contentView.bounds.minX
        try await scroll(-14, 0)
        let next = pager.contentView.bounds.minX
        #expect(abs(next - start - pager.contentView.bounds.width) < 1, "from \(start) to \(next) in \(pager.contentView.bounds.width)")
        #expect(page.contentView.bounds.minY == 0)
        try await scroll(0, -9)
        #expect(page.contentView.bounds.minY > 40, "the page is at \(page.contentView.bounds.minY)")
        #expect(pager.contentView.bounds.minX == next)
        #expect(pointer.shown == GridSize(width: 4, height: 1) || pointer.shown.height == 2, "\(pointer.shown)")
    }

    /// The row takes the picture's place in one frame: nothing blinks as the pointer comes.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil, "the pictures stand still while Settings is closed, and other suites close it"))
    func nothingBlinksUnderThePointer() async throws {
        let pointer = Pointer()
        pointer.shown = GridSize(width: 4, height: 2)
        let (window, host) = Self.window(pointer, size: CGSize(width: 250, height: 90))
        defer { window.orderOut(nil); window.contentView = nil }
        try await Task.sleep(for: .milliseconds(600))
        let before = Self.picture(host)
        pointer.isOver = true
        var frames = 0
        while Self.scrollViews(in: host).count < 2, frames < 400 { frames += 1; try await Task.sleep(for: .milliseconds(2)) }
        host.layoutSubtreeIfNeeded()
        let after = Self.picture(host), row = before.count / 180
        // (Its middle: the arrows come at its sides, the size in its corner.)
        let middle = (30 * row..<120 * row).filter { ($0 % row) / 4 > 130 && ($0 % row) / 4 < 370 }
        #expect(!middle.isEmpty && middle.allSatisfy { abs(Int(before[$0]) - Int(after[$0])) <= 2 })
        #expect(Set(middle.map { before[$0] }).count > 8, "nothing is drawn")
    }

    /// The row comes in at the picture it takes the place of, whichever of them that is.
    @Test func theRowStartsAtTheSizeShown() async throws {
        let sizes = IslandWidgetKind.memory.gallerySizes(on: .standard)
        for (page, size) in sizes.enumerated() {
            let pointer = Pointer()
            pointer.shown = size
            // (Under the pointer as it comes, too.)
            pointer.isOver = page.isMultiple(of: 2)
            let (window, host) = Self.window(pointer, size: CGSize(width: 250, height: 300))
            defer { window.orderOut(nil); window.contentView = nil }
            try await Task.sleep(for: .milliseconds(100))
            pointer.isOver = true
            for _ in 0..<40 where Self.scrollViews(in: host).count < 2 { try await Task.sleep(for: .milliseconds(20)) }
            let pager = try #require(Self.scrollViews(in: host).first { $0.documentView.map { $0.frame.height < 100 } == true })
            func place() -> CGFloat { pager.contentView.bounds.minX / max(pager.contentView.bounds.width, 1) }
            #expect(abs(place() - CGFloat(page)) < 0.01, "at once: \(place()), not \(page)")
            try await Task.sleep(for: .milliseconds(400))
            #expect(abs(place() - CGFloat(page)) < 0.01, "\(place()), not \(page)")
            #expect(pointer.shown == size)
            // Picked by a dot: there, with its picture, and not back again.
            let other = page < 2 ? sizes.count - 1 : 0
            withAnimation(.smooth(duration: 0.35)) { pointer.shown = sizes[other] }
            try await Task.sleep(for: .milliseconds(700))
            #expect(abs(place() - CGFloat(other)) < 0.01 && pointer.shown == sizes[other], "\(place()), not \(other)")
        }
    }

    /// A scroll goes the way it set out, whatever a few steps of it do; a wheel's each their own.
    @Test func aScrollKeepsItsWay() {
        var axis = ScrollAxis()
        func step(_ x: CGFloat, _ y: CGFloat, begins: Bool = false, isWheel: Bool = false) -> Bool {
            axis.isVertical(CGSize(width: x, height: y), begins: begins, isWheel: isWheel)
        }
        #expect(step(0, 0, begins: true) && step(1, 2) && step(-1, 6) && step(9, 1) && step(3, 0))
        #expect(!step(-3, 1, begins: true) && !step(-6, 2) && !step(0, 5) && !step(-1, 30))
        #expect(step(2, 1, begins: true) == false && step(0, 9) && step(20, 0))
        #expect(!step(5, 0, isWheel: true) && step(0, 5, isWheel: true))
    }

    private static func scrollViews(in view: NSView) -> [NSScrollView] {
        ((view as? NSScrollView).map { [$0] } ?? []) + view.subviews.flatMap { scrollViews(in: $0) }
    }
}
