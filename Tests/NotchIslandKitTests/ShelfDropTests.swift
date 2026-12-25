import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Drags onto the island as AppKit reports them, on a pasteboard of the test's own.
@MainActor @Suite("Drops on the island")
struct ShelfDropTests {
    private final class Drag: NSObject, NSDraggingInfo {
        let draggingPasteboard = NSPasteboard(name: NSPasteboard.Name("ShelfDropTests.\(UUID().uuidString)"))
        let draggingSequenceNumber: Int
        var draggingLocation = CGPoint(x: 100, y: 20)

        init(_ number: Int) { draggingSequenceNumber = number }

        var draggingDestinationWindow: NSWindow? { nil }
        var draggingSourceOperationMask: NSDragOperation { .copy }
        var draggedImageLocation: NSPoint { .zero }
        var draggedImage: NSImage? { nil }
        var draggingSource: Any? { nil }
        var draggingFormation: NSDraggingFormation = .default
        var animatesToDestination = false
        var numberOfValidItemsForDrop = 1
        var springLoadingHighlight: NSSpringLoadingHighlight { .none }
        func slideDraggedImage(to screenPoint: NSPoint) {}
        func resetSpringLoading() {}
        func enumerateDraggingItems(options enumOpts: NSDraggingItemEnumerationOptions, for view: NSView?, classes classArray: [AnyClass],
                                    searchOptions: [NSPasteboard.ReadingOptionKey: Any],
                                    using block: (NSDraggingItem, Int, UnsafeMutablePointer<ObjCBool>) -> Void) {}
    }

    private final class Calls {
        var entered = 0, exited = 0
        var drops: [ShelfDrop] = []
    }

    private func island() -> (IslandHostingView<EmptyView>, Calls) {
        let view = IslandHostingView(rootView: EmptyView())
        view.frame = CGRect(x: 0, y: 0, width: 200, height: 40)
        view.islandRect = view.frame
        let calls = Calls()
        view.acceptsDrop = { true }
        view.onDragEntered = { calls.entered += 1 }
        view.onDragExited = { calls.exited += 1 }
        view.onDrop = { calls.drops.append($0); return true }
        return (view, calls)
    }

    /// A text of spaces looks like text until it is read: the island must hear that the drag is over.
    @Test func aDropWithNothingInItEndsTheDrag() {
        let (view, calls) = island()
        let drag = Drag(1)
        drag.draggingPasteboard.setString("  \n ", forType: .string)
        #expect(view.draggingEntered(drag) == .copy)
        #expect(calls.entered == 1)
        #expect(view.prepareForDragOperation(drag))
        #expect(!view.performDragOperation(drag))
        #expect(calls.drops.isEmpty && calls.exited == 1)
        view.draggingEnded(drag)
        #expect(calls.exited == 1)
    }

    @Test func aDragThatEndsUnheardIsOver() {
        let (view, calls) = island()
        let drag = Drag(2)
        drag.draggingPasteboard.setString("text", forType: .string)
        _ = view.draggingEntered(drag)
        view.draggingEnded(drag)
        #expect(calls.entered == 1 && calls.exited == 1)
    }

    @Test func aDropIsHandedOnOnce() {
        let (view, calls) = island()
        let drag = Drag(3)
        drag.draggingPasteboard.setString("text", forType: .string)
        _ = view.draggingEntered(drag)
        #expect(view.performDragOperation(drag))
        view.concludeDragOperation(drag)
        view.draggingEnded(drag)
        #expect(calls.drops == [.content(.text("text"))])
        #expect(calls.exited == 0)
    }

    /// What a drag brings is asked once, however long it stays over the island; the next one anew.
    @Test func thePasteboardIsAskedOncePerDrag() {
        let (view, calls) = island()
        let drag = Drag(4)
        drag.draggingPasteboard.setString("text", forType: .string)
        #expect(view.draggingEntered(drag) == .copy)
        drag.draggingPasteboard.clearContents()
        #expect(view.draggingUpdated(drag) == .copy)
        #expect(calls.entered == 1 && calls.exited == 0)
        view.draggingExited(drag)
        #expect(view.draggingEntered(Drag(5)) == [])
    }

    // MARK: The file made of it

    private func tiff() throws -> Data {
        let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 6, pixelsHigh: 4, bitsPerSample: 8,
                                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(bitmap.tiffRepresentation)
    }

    /// Read as it comes, made a PNG only with its file.
    @Test func aPictureBecomesAPNGFile() throws {
        let data = try tiff()
        let board = NSPasteboard(name: NSPasteboard.Name("ShelfDropTests.\(UUID().uuidString)"))
        board.clearContents()
        board.setData(data, forType: .tiff)
        #expect(ShelfDrop.read(board, peek: false) == .content(.image(data)))

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("shelf-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = try #require(ShelfFiles.make(.image(data), in: folder))
        #expect(url.pathExtension == "png")
        let written = try Data(contentsOf: url)
        #expect(written.starts(with: [0x89, 0x50, 0x4E, 0x47]))
        #expect(NSBitmapImageRep(data: written)?.pixelsWide == 6)
        // A PNG is written as it is.
        #expect(ShelfFiles.png(written) == written)
        #expect(ShelfFiles.make(.image(Data([1, 2, 3])), in: folder) == nil)
    }

    /// A picture that is none: the link it came with, as before.
    @Test func whatIsNoPictureFallsBackToTheLink() throws {
        let link = try #require(URL(string: "https://example.com/picture"))
        let board = NSPasteboard(name: NSPasteboard.Name("ShelfDropTests.\(UUID().uuidString)"))
        board.clearContents()
        board.declareTypes([.tiff, .URL], owner: nil)
        board.setData(Data([1, 2, 3]), forType: .tiff)
        (link as NSURL).write(to: board)
        #expect(ShelfDrop.read(board, peek: false) == .content(.link(link)))
    }
}
