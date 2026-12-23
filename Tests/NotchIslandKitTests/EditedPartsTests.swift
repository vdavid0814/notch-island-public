import CoreGraphics
import Testing
@testable import NotchIslandKit

extension EditedParts {
    /// A text given the box its letters fill: the first step of a handle.
    func boxing(_ id: ElementID) -> EditedParts {
        guard let part = parts[id], part.text != nil, !part.isBox, let frame = outlines[id] else { return self }
        return putting(id, at: frame, isSized: true)
    }
}

/// What Customize's editor and inspector do to a widget's parts (`EditedParts`).
@MainActor struct EditedPartsTests {
    /// `kind` as edited, its texts reading `texts`.
    static func edited(_ widget: IslandWidget, texts: [ElementID: String]) -> EditedParts {
        var room = WidgetLayoutTests.room(widget)
        if widget.kind == .nowPlaying { room = SongTexts.fit(texts[.trackInfo] ?? "Halo", artist: texts[.artist] ?? "Beyoncé", of: widget, in: room, keepsParts: true) }
        let shown = WidgetPlacement.parts(of: widget, in: room).reduce(into: [ElementID: ShownPart]()) { result, part in
            if part.text != nil, let text = part.id == .trackInfo ? room.song?.title : texts[part.id] {
                result[part.id] = .text(text, part: part.told, points: WidgetText.fitted(part, text: text).points)
            } else if part.button != nil {
                result[part.id] = .button(symbol: "play.fill", part: part.told, icon: CGRect(origin: .zero, size: part.frame.size))
            }
        }
        return EditedParts(widget, room: room, shown: shown)
    }

    static let texts: [ElementID: String] = [.trackInfo: "Bohemian Rhapsody", .artist: "Queen", .readout: "5:00"]
    static var nowPlaying: EditedParts { edited(WidgetPlacementTests.widget(.nowPlaying, GridSize(width: 7, height: 3)), texts: texts) }
    static var timer: EditedParts { edited(WidgetPlacementTests.widget(.timer, GridSize(width: 5, height: 2)), texts: texts) }

    /// A size typed is the size it has: a text gets a box, a part that keeps its shape stays in it.
    @Test func takesTheSizeTyped() throws {
        let title = Self.nowPlaying.sizing(.trackInfo, width: 120, height: 30)
        #expect(title.frames[.trackInfo]?.size == CGSize(width: 120, height: 30))
        #expect(title.frames[.trackInfo]?.origin == Self.nowPlaying.outlines[.trackInfo]?.origin)
        #expect(title.widget.textStyle(of: .trackInfo).box != nil)
        let button = Self.nowPlaying.sizing(.playbackButtons, width: 50)
        #expect(button.frames[.playbackButtons]?.width == 50)
    }

    /// The letters of a text do not change as it is given its box.
    @Test func boxesATextAsItIs() throws {
        for id in [ElementID.trackInfo, .artist] {
            let before = Self.nowPlaying, after = before.boxing(id)
            let was = try #require(before.fitted(id)), now = try #require(after.fitted(id))
            #expect(abs(was.points - now.points) <= 0.5, "\(id.rawValue): \(was.points) then \(now.points)")
            let old = try #require(before.frames[id]), box = try #require(after.frames[id])
            #expect(abs(old.minX - box.minX) <= 1.5 && abs(old.minY - box.minY) <= 1.5, "\(id.rawValue): \(old) then \(box)")
        }
    }

    /// Lined up with the widget: letters at its margin, a button in a corner as far from both sides.
    @Test func linesUpWithTheWidget() throws {
        let edited = Self.timer, size = edited.room.outer
        let right = edited.aligning([.readout], to: .right)
        #expect(abs(size.width - (right.frames[.readout]?.maxX ?? 0) - LayoutKit.textInset) <= 1)
        let button = edited.aligning([.timerActions], to: .right).aligning([.timerActions], to: .bottom)
        let frame = try #require(button.frames[.timerActions])
        #expect(abs((size.width - frame.maxX) - (size.height - frame.maxY)) <= 1)
        let middle = edited.aligning([.readout], to: .centre).aligning([.readout], to: .middle)
        let centre = try #require(middle.frames[.readout])
        #expect(abs(centre.midX - size.width / 2) <= 1 && abs(centre.midY - size.height / 2) <= 1)
        let exact = try #require(middle.exact[.readout])
        #expect(abs(exact.midX - size.width / 2) < 0.02 && abs(exact.midY - size.height / 2) < 0.02)
    }

    /// Several lined up with each other, not with the widget.
    @Test func linesUpWithEachOther() throws {
        let edited = Self.nowPlaying, ids: Set<ElementID> = [.trackInfo, .artist, .playbackButtons]
        let whole = try #require(edited.frames(of: ids))
        let left = edited.aligning(ids, to: .left)
        #expect(ids.allSatisfy { abs((left.frames[$0]?.minX ?? -1) - whole.minX) <= 1 })
        // Buttons of two heights on one middle, exactly.
        let buttons: Set<ElementID> = [.previousButton, .playbackButtons, .nextButton]
        let row = edited.moving([.previousButton], by: CGSize(width: 0, height: 3)).aligning(buttons, to: .middle)
        let middles = buttons.compactMap { row.exact[$0]?.midY }
        #expect(middles.count == 3 && (middles.max() ?? 0) - (middles.min() ?? 1) < 0.02, "\(middles)")
    }

    /// Two lines set: room for both, the letters as large as they were, and the long title on them.
    @Test func makesRoomForLines() throws {
        let long = "Every Little Thing She Does Is Magic"
        for isBoxed in [false, true] {
            var before = Self.edited(Self.nowPlaying.widget, texts: [.trackInfo: long, .artist: "Queen"])
            if isBoxed { before = before.sizing(.trackInfo, width: 120, height: 14) }
            let one = try #require(before.styling(.trackInfo) { $0.maxLines = 1 }.fitted(.trackInfo))
            let two = try #require(before.styling(.trackInfo) { $0.maxLines = 2 }.fitted(.trackInfo))
            #expect(one.lines.count == 1 && two.lines.count == 2 && two.capacity >= 2, "\(isBoxed): \(one) \(two)")
            #expect(two.points >= one.points && !two.isCut)
        }
    }

    /// A size its box has no room for makes the box larger, from where the letters stand, inside the widget.
    @Test func aLargerSizeGetsItsRoom() throws {
        for (alignment, edge) in [(TextStyle.Alignment.leading, \CGRect.minX), (.center, \.midX), (.trailing, \.maxX)] {
            var boxed = Self.nowPlaying.sizing(.artist, width: 40, height: 12)
            boxed = boxed.moving([.artist], by: CGSize(width: 50, height: 0)).styling(.artist) { $0.alignment = alignment }
            let was = try #require(boxed.frames[.artist]), large = boxed.styling(.artist) { $0.size = 22 }, now = try #require(large.frames[.artist])
            #expect(large.fitted(.artist)?.points == 22 && now.width > was.width && now.height > was.height, "\(alignment): \(now)")
            #expect(abs(now[keyPath: edge] - was[keyPath: edge]) <= 1, "\(alignment): \(was) then \(now)")
            #expect(CGRect(origin: .zero, size: large.room.outer).contains(now))
            // Back to a small one, the box is as it was made: only the letters change.
            #expect(large.styling(.artist) { $0.size = 10 }.frames[.artist] == now)
        }
    }

    /// Moved by the inspector's number or by a drag: that part alone, by whole points.
    @Test func movesByWholePoints() throws {
        let edited = Self.nowPlaying
        let moved = edited.moving([.artist, .trackInfo], by: CGSize(width: 7, height: -3))
        for id in [ElementID.artist, .trackInfo] {
            let was = try #require(edited.frames[id]), now = try #require(moved.frames[id])
            #expect(now == was.offsetBy(dx: 7, dy: -3), "\(id.rawValue): \(was) then \(now)")
        }
        #expect(moved.frames[.progress] == edited.frames[.progress])
    }

    /// The slider's ends: what still reads, and a few times its own size, whole in the widget.
    @Test func limitsSizesByTheWidget() {
        let edited = Self.edited(Self.nowPlaying.widget, texts: [.trackInfo: "Halo"]), sizes = edited.sizes(of: .trackInfo), own = Double(edited.parts[.trackInfo]?.text?.size ?? 0)
        #expect(sizes.lowerBound == Double(TextFit.leastSet) && sizes.upperBound >= own * 1.5 && sizes.upperBound <= own * 3.5, "\(sizes) of \(own)")
        #expect(edited.styling(.trackInfo) { $0.size = sizes.upperBound }.fitted(.trackInfo)?.isCut == false)
    }

    /// Lined up by their middles, parts are exactly on each other, and stay there as they are lined up again.
    @Test(arguments: IslandWidgetKind.allCases) func middlesAreExact(_ kind: IslandWidgetKind) throws {
        let size = GridSize(width: min(kind.maximumSize.width, max(kind.minimumSize.width, 5)), height: min(kind.maximumSize.height, max(kind.minimumSize.height, 2)))
        let edited = Self.edited(WidgetPlacementTests.widget(kind, size), texts: Self.texts)
        let ids = edited.parts.keys.filter { !edited.widget.isFixed($0) && !kind.spec.images.contains($0) }.sorted { $0.rawValue < $1.rawValue }
        for (first, second) in zip(ids, ids.dropFirst()) {
            for edge in [EditedParts.Edge.centre, .middle] {
                let once = edited.aligning([first, second], to: edge), twice = once.aligning([first, second], to: edge)
                for after in [once, twice] {
                    let a = try #require(after.exact[first]), b = try #require(after.exact[second])
                    let apart = edge == .centre ? a.midX - b.midX : a.midY - b.midY
                    #expect(abs(apart) < 0.03, "\(kind.rawValue): \(first.rawValue) and \(second.rawValue) \(edge) are \(apart) apart")
                }
                #expect(abs(once.exact[first]!.midX - twice.exact[first]!.midX) < 0.03 && abs(once.exact[first]!.midY - twice.exact[first]!.midY) < 0.03)
            }
            let own = edited.aligning([first], to: .centre)
            #expect(abs(own.exact[first]!.midX - edited.room.outer.width / 2) < 0.03, "\(kind.rawValue): \(first.rawValue)")
        }
    }

    /// The buttons beside Play are on its middle, and stay on it moved together, or made wider.
    @Test func aRowOfButtonsStaysOne() throws {
        let row: [ElementID] = [.previousButton, .playbackButtons, .nextButton]
        for width in 3...9 {
            for height in 2...3 {
                let edited = Self.edited(WidgetPlacementTests.widget(.nowPlaying, GridSize(width: width, height: height)), texts: Self.texts)
                guard row.allSatisfy({ edited.parts[$0] != nil }) else { continue }
                func middles(_ parts: EditedParts) -> [CGFloat] { row.map { parts.exact[$0]!.midY } }
                #expect(Set(middles(edited).map { ($0 * 100).rounded() }).count == 1, "\(width)×\(height): \(middles(edited))")
                let moved = edited.moving(Set(row), by: CGSize(width: 3, height: -2))
                #expect(Set(middles(moved).map { ($0 * 100).rounded() }).count == 1, "\(width)×\(height) moved: \(middles(moved))")
                #expect(row.allSatisfy { abs(moved.exact[$0]!.minX - edited.exact[$0]!.minX - 3) < 0.01 })
                let wider = edited.sizing(.previousButton, width: 34)
                #expect(abs(middles(wider)[0] - middles(edited)[0]) < 0.01 && wider.frames[.previousButton]?.width == 34, "\(width)×\(height) wider: \(middles(wider))")
            }
        }
    }
}
