import AppKit
import Foundation
import PDFKit
import Testing
@testable import NotchIslandKit

@MainActor @Suite struct ClipboardMoreTests {
    func history() -> (ClipboardHistory, NSPasteboard) {
        let board = NSPasteboard(name: NSPasteboard.Name("ClipboardMoreTests.\(UUID().uuidString)"))
        let history = ClipboardHistory(pasteboard: board, storeURL: nil)
        history.frontApp = { ("com.example.editor", "Editor") }
        return (history, board)
    }

    @Test func pinnedCopiesStayFirstAndOutliveTheLimitAndClear() {
        let (history, _) = history()
        history.add("keep me")
        history.togglePin(history.items[0])
        for i in 0..<(ClipboardHistory.limit + 3) { history.add("item \(i)") }
        #expect(history.items.count == ClipboardHistory.limit + 1)
        #expect(history.itemsForList().first?.text == "keep me")
        history.clear()
        #expect(history.items.map(\.text) == ["keep me"])
    }

    @Test func copiedFilesAndTheSourceAppAreKept() throws {
        let (history, board) = history()
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("clip-\(UUID().uuidString).txt")
        try "x".write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        board.clearContents()
        board.writeObjects([file as NSURL])
        history.check()
        let item = try #require(history.items.first)
        #expect(item.kind == .files)
        #expect(item.fileURLs.map(\.lastPathComponent) == [file.lastPathComponent])
        #expect(item.sourceName == "Editor")
    }

    @Test func ignoredAppsCopiesAreNotKept() {
        let (history, board) = history()
        history.ignoredApps = ["com.example.editor"]
        board.clearContents()
        board.setString("from a left-out app", forType: .string)
        history.check()
        #expect(history.items.isEmpty)
    }

    @Test func formattingIsKeptAndLeftOutForPlainText() throws {
        let (history, board) = history()
        let rich = NSAttributedString(string: "bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 12)])
        let rtf = try #require(rich.rtf(from: NSRange(location: 0, length: rich.length)))
        board.clearContents()
        board.declareTypes([.rtf, .string], owner: nil)
        board.setData(rtf, forType: .rtf)
        board.setString("bold", forType: .string)
        history.check()
        let item = try #require(history.items.first)
        #expect(item.rtf != nil)
        history.place(item, plain: true)
        #expect(board.data(forType: .rtf) == nil)
        #expect(board.string(forType: .string) == "bold")
        history.place(item)
        #expect(board.data(forType: .rtf) != nil)
    }

    @Test func oldCopiesAreForgottenButPinnedOnesStay() {
        let (history, _) = history()
        history.add("old", at: .now.addingTimeInterval(-3 * 86_400))
        history.add("pinned old", at: .now.addingTimeInterval(-3 * 86_400))
        history.togglePin(history.items.first { $0.text == "pinned old" }!)
        history.add("new")
        history.forgetAfterDays = 1
        #expect(Set(history.items.map(\.text)) == ["new", "pinned old"])
    }

    @Test func historiesSavedByOlderVersionsStillLoad() throws {
        let json = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"old","copied":700000000}]"#
        let items = try JSONDecoder().decode([ClipboardItem].self, from: Data(json.utf8))
        #expect(items.first?.text == "old")
        #expect(items.first?.kind == .text)
        #expect(items.first?.isPinned == false)
    }

    @Test func recognisesWhatAShortTextIs() {
        #expect(ClipboardSmart.detect("#FF8800") == .color(red: 1, green: 136.0 / 255, blue: 0))
        #expect(ClipboardSmart.detect("#abc") != nil)
        if case .link(let url)? = ClipboardSmart.detect("https://apple.com/mac") {
            #expect(url.host() == "apple.com")
        } else {
            Issue.record("a link was not recognised")
        }
        if case .email? = ClipboardSmart.detect("someone@example.com") {} else { Issue.record("an address was not recognised") }
        #expect(ClipboardSmart.detect("see https://apple.com for more") == nil)
        #expect(ClipboardSmart.detect("notes.txt") == nil)
        #expect(ClipboardSmart.detect("just words") == nil)
        #expect(ClipboardSmart.color(red: 0, green: 0, blue: 0).openURL == nil)
    }
}

@MainActor @Suite struct ShelfMoreTests {
    func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ShelfMoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func png(_ side: Int, in folder: URL, name: String = "picture") throws -> URL {
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let url = folder.appendingPathComponent("\(name).png")
        try #require(rep.representation(using: .png, properties: [:])).write(to: url)
        return url
    }

    @Test func thePillShowsOnlyWhenNothingElseDoes() {
        var inputs = IslandInputs(shelfCountActive: true)
        #expect(IslandResolver.resolve(inputs) == .compact(.shelf))
        inputs.nowPlayingActive = true
        #expect(IslandResolver.resolve(inputs) == .compact(.nowPlaying))
        inputs.nowPlayingActive = false
        inputs.isHidden = true
        #expect(IslandResolver.resolve(inputs) == .idle)
    }

    @Test func droppedTextLinksAndPicturesBecomeFilesTheShelfDeletesWithThem() async throws {
        let defaults = try #require(UserDefaults(suiteName: "ShelfMoreTests.\(UUID().uuidString)"))
        let shelf = ShelfStore(defaults: defaults)
        #expect(await shelf.add(.text("Meeting notes for Monday")).value == 1)
        #expect(await shelf.add(.link(URL(string: "https://example.com/page")!)).value == 1)
        let made = shelf.items.map(\.url)
        #expect(made[0].pathExtension == "txt")
        #expect(try String(contentsOf: made[0], encoding: .utf8) == "Meeting notes for Monday")
        #expect(made[1].lastPathComponent == "example.com.webloc")
        shelf.clear()
        #expect(made.allSatisfy { !FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) })
    }

    /// Dragged out (Clear ▸ After Dragging Out): the entry goes, the file the shelf made stays for
    /// what it was dropped on, which may read it later. Removed by hand, it goes with the entry.
    @Test func aMadeFileDraggedOutOutlivesItsEntry() async throws {
        let defaults = try #require(UserDefaults(suiteName: "ShelfMoreTests.\(UUID().uuidString)"))
        let shelf = ShelfStore(defaults: defaults)
        #expect(await shelf.add(.text("Dragged out \(UUID().uuidString)")).value == 1)
        #expect(await shelf.add(.text("Removed by hand \(UUID().uuidString)")).value == 1)
        let made = shelf.items.map(\.url)
        try #require(made.count == 2)
        defer { made.forEach { try? FileManager.default.removeItem(at: $0) } }
        // Two days on the shelf before: its last day begins with the drag.
        let old = Date.now.addingTimeInterval(-172_800)
        try FileManager.default.setAttributes([.creationDate: old, .modificationDate: old], ofItemAtPath: made[0].path(percentEncoded: false))
        shelf.preview = shelf.items[0].id
        shelf.forget([shelf.items[0].id])
        #expect(shelf.items.map(\.url) == [made[1]] && shelf.preview == nil)
        #expect(ShelfStore(defaults: defaults).items.count == 1, "kept so")
        #expect(FileManager.default.fileExists(atPath: made[0].path(percentEncoded: false)))
        let changed = try #require(FileManager.default.attributesOfItem(atPath: made[0].path(percentEncoded: false))[.modificationDate] as? Date)
        #expect(Date.now.timeIntervalSince(changed) < 60)
        shelf.remove(shelf.items[0].id)
        #expect(!FileManager.default.fileExists(atPath: made[1].path(percentEncoded: false)))
    }

    @Test func madeFilesNoEntryPointsAtGoAfterADay() throws {
        let folder = try folder(), other = try self.folder()
        defer { [folder, other].forEach { try? FileManager.default.removeItem(at: $0) } }
        let now = Date.now
        func file(_ name: String, hours: Double, in folder: URL) throws -> URL {
            let url = folder.appendingPathComponent(name)
            try name.write(to: url, atomically: true, encoding: .utf8)
            let date = now.addingTimeInterval(-hours * 3600)
            try FileManager.default.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: url.path(percentEncoded: false))
            return url
        }
        let left = try file("left.txt", hours: 30, in: folder), recent = try file("recent.txt", hours: 20, in: folder)
        let kept = try file("kept.txt", hours: 30, in: folder), outside = try file("outside.txt", hours: 30, in: other)
        // On the shelf under its old name: its bookmark still finds it.
        let before = try file("before.txt", hours: 30, in: folder), renamed = folder.appendingPathComponent("renamed.txt")
        let bookmark = try #require(ShelfFiles.bookmark(for: before))
        try FileManager.default.moveItem(at: before, to: renamed)
        let inside = folder.appendingPathComponent("folder")
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        let nested = try file("nested.txt", hours: 30, in: inside)
        func entry(_ url: URL, _ bookmark: Data? = nil) -> (item: ShelfItem, bookmark: Data?) {
            (ShelfItem(id: UUID(), url: url, addedAt: now, displayName: url.lastPathComponent), bookmark)
        }
        ShelfFiles.clearLeft(in: folder, besides: [entry(kept), entry(before, bookmark)], now: now)
        #expect(!FileManager.default.fileExists(atPath: left.path(percentEncoded: false)))
        for url in [recent, kept, renamed, nested, outside] {
            #expect(FileManager.default.fileExists(atPath: url.path(percentEncoded: false)), "\(url.lastPathComponent)")
        }
    }

    /// Move to … the folder they are in already: they stay, under their own names.
    @Test func filesAlreadyInTheFolderStay() throws {
        let from = try folder(), to = try folder()
        defer { [from, to].forEach { try? FileManager.default.removeItem(at: $0) } }
        let there = to.appendingPathComponent("a.txt"), coming = from.appendingPathComponent("a.txt")
        for url in [there, coming] { try "a".write(to: url, atomically: true, encoding: .utf8) }
        let moved = ShelfTools.run(.move, on: [there, coming], destination: to)
        #expect(moved.map(\.lastPathComponent) == ["a.txt", "a 2.txt"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: to.path(percentEncoded: false)).sorted() == ["a 2.txt", "a.txt"])
    }

    @Test func filesTheUserDroppedAreNeverDeleted() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("mine.txt")
        try "mine".write(to: file, atomically: true, encoding: .utf8)
        let defaults = try #require(UserDefaults(suiteName: "ShelfMoreTests.\(UUID().uuidString)"))
        let shelf = ShelfStore(defaults: defaults)
        shelf.add([file])
        shelf.clear()
        #expect(FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
    }

    @Test func expiredFilesLeaveTheShelf() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("a.txt")
        try "a".write(to: file, atomically: true, encoding: .utf8)
        let defaults = try #require(UserDefaults(suiteName: "ShelfMoreTests.\(UUID().uuidString)"))
        let shelf = ShelfStore(defaults: defaults)
        shelf.add([file])
        shelf.removeExpired(lifetime: ShelfClearing.afterHour.lifetime, now: .now.addingTimeInterval(1_800))
        #expect(shelf.items.count == 1)
        shelf.removeExpired(lifetime: ShelfClearing.afterHour.lifetime, now: .now.addingTimeInterval(7_200))
        #expect(shelf.items.isEmpty)
        shelf.add([file])
        shelf.removeExpired(lifetime: ShelfClearing.never.lifetime, now: .distantFuture)
        #expect(shelf.items.count == 1)
    }

    @Test func picturesAreConvertedAndHalvedAsCopies() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let picture = try png(40, in: folder)
        let jpeg = try #require(ShelfTools.run(.convert(.jpeg), on: [picture], destination: nil).first)
        #expect(jpeg.pathExtension == "jpg")
        let half = try #require(ShelfTools.run(.halveImages, on: [picture], destination: nil).first)
        let rep = try #require(NSBitmapImageRep(data: Data(contentsOf: half)))
        #expect(rep.pixelsWide == 20)
        #expect(FileManager.default.fileExists(atPath: picture.path(percentEncoded: false)))
        #expect(ShelfTools.tools(for: [picture]).contains(.convert(.jpeg)))
        #expect(!ShelfTools.tools(for: [picture]).contains(.convert(.png)))
    }

    @Test func filesAreCompressedAndPDFsCombined() throws {
        let folder = try folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var pdfs: [URL] = []
        for name in ["one", "two"] {
            let document = PDFDocument()
            document.insert(PDFPage(), at: 0)
            let url = folder.appendingPathComponent("\(name).pdf")
            #expect(document.write(to: url))
            pdfs.append(url)
        }
        let merged = try #require(ShelfTools.run(.mergePDFs, on: pdfs, destination: nil).first)
        #expect(PDFDocument(url: merged)?.pageCount == 2)
        let zip = try #require(ShelfTools.run(.compress, on: pdfs, destination: nil).first)
        #expect(zip.pathExtension == "zip")
        #expect(((try? zip.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) > 0)
    }
}

@Suite struct GalleryListTests {
    @Test func arrowsGoFromTheLastUsedIntoTheListAndBack() {
        let counts = [5, 20, 3]
        #expect(AssistantGallery.listIndex(from: 2, rows: 1, counts: counts) == 5)
        #expect(AssistantGallery.listIndex(from: 2, rows: -1, counts: counts) == 2)
        #expect(AssistantGallery.listIndex(from: 5, rows: -1, counts: counts) == 0)
        #expect(AssistantGallery.listIndex(from: 6, rows: -1, counts: counts) == 5)
        #expect(AssistantGallery.listIndex(from: 27, rows: 1, counts: counts) == 27)
        #expect(AssistantGallery.listIndex(from: 0, rows: 1, counts: [0, 4, 0]) == 1)
    }

    @Test func theListIsNarrowerThanTheGrid() {
        var layout = IslandLayout(notch: CGSize(width: 156, height: 28), scale: .standard)
        let grid = layout.size(for: .assistant(.gallery))
        layout.siri.galleryIsList = true
        let list = layout.size(for: .assistant(.gallery))
        #expect(list.width == IslandLayout.galleryListWidth)
        #expect(list.width < grid.width)
        #expect(list.height == grid.height)
    }

    @Test func categoriesFallInTheSystemsGroups() {
        #expect(AssistantGallery.group(of: "public.app-category.developer-tools") == "Developer Tools")
        #expect(AssistantGallery.group(of: "public.app-category.finance") == "Productivity & Finance")
        #expect(AssistantGallery.group(of: "public.app-category.puzzle-games") == "Games")
        #expect(AssistantGallery.group(of: nil) == nil)
    }

    @Test func aPickedCategoryListsOnlyItsAppsWithoutTheLastUsed() {
        func app(_ name: String, _ category: String?) -> AssistantHit {
            AssistantHit(kind: .app, url: URL(fileURLWithPath: "/Applications/\(name).app"), name: name,
                         contentType: nil, lastUsed: .now, category: category)
        }
        let apps = [app("Xcode", "public.app-category.developer-tools"), app("Safari", "public.app-category.productivity"),
                    app("Terminal Pro", "public.app-category.developer-tools")]
        let gallery = AssistantGallery(apps: apps, sort: .recent, columns: 5, group: "Developer Tools", region: "US")
        #expect(gallery.recent.isEmpty)
        #expect(gallery.main.map(\.name) == ["Terminal Pro", "Xcode"])
        #expect(AssistantGallery.groups(of: apps, region: "US") == ["Developer Tools", "Productivity & Finance"])
    }
}
