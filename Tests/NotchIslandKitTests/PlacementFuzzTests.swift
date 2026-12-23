import AppKit
import SwiftUI
import Testing

@testable import NotchIslandKit

/// Real widgets, drawn as Customize's editor draws them, and what is done to their parts there. In a process of
/// their own as `TextFuzzTests` are.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct PlacementFuzzTests {
    typealias Faults = TextFuzzTests.Faults

    static let model = AppModel()
    static let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard)
    static let board = WidgetBoardShape(grid: .standard, cornerRadius: ConcentricGeometry.boardCornerRadius(layout))
    static let shownCount = Int(ProcessInfo.processInfo.environment["NI_COUNT"] ?? "2") ?? 2

    static func size(_ widget: IslandWidget) -> CGSize {
        WidgetBoardGeometry(size: WidgetsSettingsPage.boardSize(layout), grid: .standard).laidSize(for: widget.frame)
    }

    final class Told { var shown = ShownWidget() }

    /// `widget` as its editor has it: its parts, and what each shows, told by the widget itself.
    static func edited(_ widget: IslandWidget) -> EditedParts {
        let told = Told()
        let size = size(widget)
        let view = IslandWidgetView(widget: widget, size: size)
            .environment(\.widgetBoard, board).environment(\.widgetRenderMode, .canvas).environment(\.isElementEditing, true)
            .environment(\.widgetDate, Date(timeIntervalSince1970: 1_790_235_660)).environment(\.isWidgetPreview, true)
            .environment(model).environment(\.locale, Locale(identifier: "en_US@hours=h23")).environment(\.colorScheme, .dark)
            .onPreferenceChange(ShownWidgetKey.self) { shown in MainActor.assumeIsolated { told.shown = shown } }
        autoreleasepool {
            let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
            host.frame = CGRect(origin: .zero, size: size)
            host.layoutSubtreeIfNeeded()
        }
        return EditedParts(widget, room: told.shown.room ?? WidgetLayoutTests.room(widget), shown: told.shown.parts)
    }

    /// Every control is laid out alike: Wi-Fi, Screen Recording, Sound Output (a long name) and Siri stand for them.
    static let kinds = IslandWidgetKind.allCases.filter { $0.control == nil || [.wifi, .screenRecording, .soundOutput, .assistant].contains($0) }

    static func widgets(_ kind: IslandWidgetKind, all: Bool = true) -> [IslandWidget] {
        let lower = kind.minimumSize
        let upper = kind.maximumSize
        return (lower.height...upper.height).flatMap { height in
            (lower.width...upper.width).flatMap { width in
                (all && kind.defaultOptions != Set(kind.options) ? [kind.defaultOptions, Set(kind.options)] : [kind.defaultOptions]).map {
                    IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: width, height: height), options: $0)
                }
            }
        }
    }

    static func name(_ widget: IslandWidget) -> String {
        "\(widget.kind.rawValue) \(widget.frame.width)×\(widget.frame.height)\(widget.options == widget.kind.defaultOptions ? "" : " all")"
    }

    /// The editor is told of every text and button it draws, in the room the parts are placed in.
    @Test func everyPartTells() {
        let faults = Faults()
        var total = 0
        for kind in Self.kinds {
            for widget in Self.widgets(kind) {
                let edited = Self.edited(widget)
                total += 1
                for (id, part) in edited.parts where part.text != nil && edited.shown[id] == nil {
                    faults.add("text not told \(kind.rawValue)", "\(Self.name(widget)) \(id.rawValue)")
                }
                for (id, frame) in edited.frames where ![frame.minX, frame.minY, frame.width, frame.height].allSatisfy(\.isFinite) {
                    faults.add("not finite", "\(Self.name(widget)) \(id.rawValue)")
                }
                for (id, _) in edited.parts {
                    guard let fitted = edited.fitted(id), let points = edited.points(id), let text = edited.text(id) else { continue }
                    if abs(fitted.points - points) > 0.01 {
                        faults.add(
                            "editor's size is not the drawn one",
                            "\(Self.name(widget)) \(id.rawValue) \(text.debugDescription): \(fitted.points) for \(points)")
                    }
                    // (A list's rows are all set as large, and cut.)
                    if fitted.isCut, id.clipRow == nil {
                        faults.add(
                            "cut as it comes",
                            "\(Self.name(widget)) \(id.rawValue) \(text.debugDescription) \(fitted.points) pt in \(edited.parts[id]!.frame.size)")
                    }
                }
            }
        }
        faults.report(of: total, "told")
    }

    /// A text given its box (the first step of a handle, a typed size) reads the same in it.
    @Test func boxingChangesNothing() {
        let faults = Faults()
        var total = 0
        for kind in Self.kinds {
            for widget in Self.widgets(kind) where !widget.isOneElement {
                let before = Self.edited(widget)
                for (id, part) in before.parts where part.text != nil && before.shown[id] != nil {
                    total += 1
                    let after = Self.edited(before.boxing(id).widget)
                    guard let was = before.fitted(id), let now = after.fitted(id), let a = before.text(id), let b = after.text(id) else { continue }
                    let what = "\(Self.name(widget)) \(id.rawValue)"
                    // Cut in its room (or its widest is, or in its middle: a copied address), it is smaller in a box, where it need not be.
                    if case .text(_, let told, _)? = before.shown[id],
                        was.isCut || a.contains("…") || told.text?.widest.map({ WidgetText.fitted(told, text: $0).isCut }) == true
                    {
                        continue
                    }
                    if after.parts[id]?.isBox != true { faults.add("no box", what) }
                    // (A placed date is the short one: `DateTimeWidget`. A longer wording about as large is as good.)
                    if a != b, id == .dateLine || now.points >= was.points * 0.8 { continue }
                    if a != b {
                        faults.add(
                            "other words", "\(what): \(a.debugDescription) \(was.points) pt, in its box \(b.debugDescription) \(now.points) pt")
                    } else if was.isCut != now.isCut || was.lines.map(\.text) != now.lines.map(\.text) {
                        faults.add(
                            "other lines",
                            "\(what): \(was.lines.map(\.text)) \(was.points), then \(now.lines.map(\.text)) \(now.points) in \(after.parts[id]!.frame.size)"
                        )
                    } else if abs(was.points - now.points) > max(1.4, was.points * 0.04) {
                        faults.add("other size", "\(what) \(a.debugDescription): \(was.points), then \(now.points) in \(after.parts[id]!.frame.size)")
                    }
                    let old = was.letters.offsetBy(dx: before.parts[id]!.frame.minX, dy: before.parts[id]!.frame.minY)
                    let new = now.letters.offsetBy(dx: after.parts[id]!.frame.minX, dy: after.parts[id]!.frame.minY)
                    if a == b,
                        abs(old.midX - new.midX) > 1.1
                            || abs((before.parts[id]!.frame.minY + was.lines[0].baseline) - (after.parts[id]!.frame.minY + now.lines[0].baseline))
                                > 1.1
                    {
                        faults.add("letters jump", "\(what) \(a.debugDescription): \(old) then \(new)")
                    }
                }
            }
        }
        faults.report(of: total, "boxing")
    }

    /// Put anywhere, at any size, a part is there as soon as it is told so, and drawn there.
    @Test func isPutWhereItIsTold() {
        var random = FuzzRandom(7)
        let faults = Faults()
        var total = 0
        for kind in Self.kinds {
            for var widget in Self.widgets(kind, all: false) where !widget.isOneElement {
                // Some texts on a background, and a shape turned on its side or upside down.
                for text in kind.spec.texts where random.bool(0.3) { widget.textStyles[text, default: .plain].background = ElementBackground() }
                widget.figures = [WidgetFigure(id: ElementID(rawValue: "figure.one"), kind: .line, rotation: random.pick([0, 90, 180, -90]))]
                let before = Self.edited(widget)
                let outer = before.room.outer
                for id in before.parts.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
                    for _ in 0..<Self.shownCount {
                        total += 1
                        let least = before.least(of: id)
                        let size = CGSize(
                            width: random.value(least.width...max(outer.width, least.width + 1)).rounded(.up),
                            height: random.value(least.height...max(outer.height, least.height + 1)).rounded(.up))
                        let frame = CGRect(
                            origin: CGPoint(
                                x: random.value(0...max(outer.width - size.width, 0.1)).rounded(),
                                y: random.value(0...max(outer.height - size.height, 0.1)).rounded()), size: size)
                        guard !before.keepsShape(id) else { continue }
                        let put = before.putting(id, at: frame, isSized: true)
                        let after = Self.edited(put.widget)
                        guard let got = after.frames[id] else {
                            faults.add("gone", "\(Self.name(widget)) \(id.rawValue)")
                            continue
                        }
                        if abs(got.minX - frame.minX) > 1 || abs(got.minY - frame.minY) > 1 || abs(got.maxX - frame.maxX) > 1
                            || abs(got.maxY - frame.maxY) > 1
                        {
                            let from = before.frames[id]!
                            let isClamped = frame.width < from.width / 10 + 1 || frame.height < from.height / 10 + 1
                            // (Too small for its text at its smallest, a box is as much larger as that takes.)
                            if var part = before.parts[id], let text = before.text(id), after.fitted(id)?.isCut == false {
                                let round = CGSize(width: part.plate.width - part.frame.width, height: part.plate.height - part.frame.height)
                                part.frame.size = CGSize(width: frame.width - round.width, height: frame.height - round.height)
                                if WidgetText.fitted(part, text: text).isCut { continue }
                            }
                            faults.add(
                                isClamped ? "smaller than a tenth" : "not put there",
                                "\(Self.name(widget)) \(id.rawValue) \(before.frames[id]!): \(frame), got \(got)")
                        }
                        for (other, was) in before.frames where other != id {
                            if after.frames[other] != was {
                                faults.add(
                                    "others moved",
                                    "\(Self.name(widget)) \(id.rawValue) → \(other.rawValue): \(was) then \(String(describing: after.frames[other]))")
                            }
                        }
                        // As stored and read back.
                        // (Typed smaller than it gets, too.)
                        let smallest = before.sizing(id, width: 1, height: 1).widget
                        if (try? JSONEncoder().encode(smallest)) == nil || (try? JSONEncoder().encode(after.widget)) == nil {
                            faults.add(
                                "cannot be stored",
                                "\(Self.name(widget)) \(id.rawValue) \(frame): \(after.widget.offset(of: id)) \(smallest.offset(of: id))")
                        }
                        if let data = try? JSONEncoder().encode(after.widget), let read = try? JSONDecoder().decode(IslandWidget.self, from: data) {
                            if read != after.widget {
                                faults.add("not as stored", "\(Self.name(widget)) \(id.rawValue) \(frame): \(after.widget.scales) \(read.scales)")
                            }
                        }
                    }
                }
            }
        }
        faults.report(of: total, "putting")
    }

    /// Anything done to a widget in any order: always finite, always stored and read back as it is drawn, and written down at
    /// its size exactly as drawn there.
    @Test func whateverIsDoneToIt() {
        var random = FuzzRandom(23)
        let faults = Faults()
        var total = 0
        for round in 0..<Self.shownCount * 60 {
            let kind = Self.kinds[round % Self.kinds.count]
            var widget = random.pick(Self.widgets(kind))
            guard !widget.isOneElement else { continue }
            widget.figures = [
                WidgetFigure(
                    id: ElementID(rawValue: "figure.one"), kind: random.pick(WidgetFigure.Kind.allCases), rotation: random.value(-180...180).rounded()
                )
            ]
            var edited = Self.edited(widget)
            var steps: [String] = []
            for _ in 0..<12 {
                total += 1
                let ids = edited.parts.keys.sorted { $0.rawValue < $1.rawValue }
                guard let id = ids.isEmpty ? nil : random.pick(ids), let frame = edited.frames[id] else { break }
                let outer = edited.room.outer
                switch Int.random(in: 0..<8, using: &random) {
                case 0:
                    edited = edited.moving([id], by: CGSize(width: random.value(-60...60).rounded(), height: random.value(-20...20).rounded()))
                    steps.append("move \(id.rawValue)")
                case 1:
                    edited = edited.putting(
                        id,
                        at: CGRect(
                            origin: frame.origin,
                            size: CGSize(width: random.value(1...outer.width).rounded(), height: random.value(1...outer.height).rounded())),
                        isSized: true)
                    steps.append("size \(id.rawValue)")
                case 2:
                    edited = edited.aligning(random.bool() ? [id] : Set(ids), to: random.pick(EditedParts.Edge.allCases))
                    steps.append("align \(id.rawValue)")
                case 3:
                    edited = edited.boxing(id)
                    steps.append("box \(id.rawValue)")
                case 4:
                    let size: Double? = random.bool() ? random.value(4...90).rounded() : nil
                    let lines: Int? = random.bool() ? Int.random(in: 1...6, using: &random) : nil
                    edited = edited.styling(id) { style in
                        style.size = size
                        style.maxLines = lines
                    }
                    steps.append("set \(id.rawValue) \(String(describing: size)) \(String(describing: lines))")
                case 5 where edited.parts[id]?.text != nil:
                    var changed = edited.widget
                    var style = TextFuzzTests.style(&random, changed.textStyle(of: id).box.map { CGSize(width: $0.width, height: $0.height) })
                    style.background = random.bool(0.3) ? ElementBackground() : nil
                    changed.setTextStyle(style, of: id)
                    edited = Self.edited(changed)
                    steps.append("style \(id.rawValue)")
                case 6:
                    edited = edited.sizing(id, width: random.bool() ? random.value(1...400).rounded() : nil, height: random.value(1...150).rounded())
                    steps.append("type \(id.rawValue)")
                default:
                    var changed = edited.widget
                    changed.frame = random.pick(Self.widgets(kind, all: false)).frame
                    guard !changed.isOneElement else { continue }
                    let there = Self.edited(changed)
                    let written = Self.edited(WidgetPlacement.rebased(changed, in: there.room))
                    for (id, frame) in there.frames
                    where written.frames[id].map({
                        abs($0.minX - frame.minX) <= 1 && abs($0.minY - frame.minY) <= 1 && abs($0.maxX - frame.maxX) <= 1
                            && abs($0.maxY - frame.maxY) <= 1
                    }) != true {
                        faults.add(
                            "written down otherwise",
                            "\(Self.name(changed)) \(id.rawValue) \(frame), then \(written.frames[id] ?? .zero) after \(steps)")
                    }
                    edited = there
                    steps.append("\(changed.frame.width)×\(changed.frame.height)")
                }
                for (id, frame) in edited.frames where ![frame.minX, frame.minY, frame.width, frame.height].allSatisfy(\.isFinite) {
                    faults.add("not finite", "\(Self.name(edited.widget)) \(id.rawValue) after \(steps)")
                }
                guard let data = try? JSONEncoder().encode(edited.widget), let read = try? JSONDecoder().decode(IslandWidget.self, from: data) else {
                    faults.add("cannot be stored", "\(Self.name(edited.widget)) after \(steps)")
                    break
                }
                let now = edited.with(edited.widget).frames
                let then = edited.with(read).frames
                for (id, frame) in now
                where then[id].map({
                    abs($0.minX - frame.minX) <= 1 && abs($0.minY - frame.minY) <= 1 && abs($0.width - frame.width) <= 1
                        && abs($0.height - frame.height) <= 1
                }) != true {
                    faults.add(
                        "read back otherwise",
                        "\(Self.name(edited.widget)) \(id.rawValue) \(frame), then \(then[id] ?? .zero) after \(steps.suffix(4))")
                }
            }
        }
        faults.report(of: total, "walk")
    }

    /// A text on a background pulled as small as it goes: still there, and the board can still be stored.
    @Test func aTextOnABackgroundStaysThere() throws {
        for corners in [ElementBackground.Corners.rounded, .capsule] {
            var widget = WidgetPlacementTests.widget(.nowPlaying, GridSize(width: 5, height: 2))
            var background = ElementBackground()
            background.corners = corners
            widget.textStyles[.trackInfo, default: .plain].background = background
            let before = Self.edited(widget)
            let start = try #require(before.outlines[.trackInfo])
            for handle in ResizeHandle.allCases {
                var resize = ElementResize(
                    id: .trackInfo, horizontal: handle.horizontal, vertical: handle.vertical, start: start, others: [], bounds: before.room.outer,
                    release: 0.6, least: before.least(of: .trackInfo))
                resize.move(by: CGSize(width: -400 * CGFloat(handle.horizontal), height: -400 * CGFloat(handle.vertical)))
                let now = before.putting(.trackInfo, at: resize.frame, isSized: true)
                #expect(now.widget.offset(of: .trackInfo).isFinite, "\(handle): \(resize.frame), \(now.widget.offset(of: .trackInfo))")
                #expect((try? JSONEncoder().encode(now.widget)) != nil, "\(handle): cannot be stored")
                // (No smaller than its text is whole in, from the edges that were held.)
                let there = now.frames[.trackInfo] ?? .zero
                #expect(there.contains(resize.frame) && there.width < resize.frame.width + 12 && there.height < resize.frame.height + 6, "\(handle): \(resize.frame), got \(there)")
                #expect(now.fitted(.trackInfo)?.isCut == false, "\(handle): cut")
            }
        }
    }

    /// A text inside a drawing, boxed in the panel under the editor: drawn in that box.
    @Test func innerTextsArePutWhereTheyAreTold() {
        var random = FuzzRandom(5)
        for _ in 0..<400 {
            let part = random.pick([ElementID.elapsedTime, .remainingTime])
            let line = ElementID.progress
            let slot = TextSlot.caption(
                random.value(8...14).rounded(), alignment: random.pick([.leading, .center, .trailing]),
                vertical: random.pick(TextStyle.VerticalAlignment.allCases))
            let own = CGRect(x: random.value(0...200).rounded(), y: random.value(0...40).rounded(), width: 40, height: 8)
            var widget = WidgetPlacementTests.widget(.nowPlaying, GridSize(width: 5, height: 2))
            let frame = CGRect(
                x: random.value(-20...200).rounded(), y: random.value(-10...60).rounded(), width: random.value(4...120).rounded(),
                height: random.value(4...40).rounded())
            widget.setBox(frame, of: PlacedPart.innerText(part, own, slot, style: nil), in: line)
            let now = PlacedPart.innerText(part, own, slot, style: widget.textStyles[part], offset: widget.offset(of: .text(part), in: line))
            #expect(
                abs(now.frame.minX - frame.minX) < 0.01 && abs(now.frame.minY - frame.minY) < 0.01 && now.frame.size == frame.size,
                "\(frame), got \(now.frame)")
        }
    }

    /// A handle dragged a point at a time: its opposite edge stays, the part follows, the letters never leap.
    @Test func resizesAPointAtATime() {
        let faults = Faults()
        var total = 0
        let widgets: [IslandWidget] = [.nowPlaying, .timer, .dateTime, .volume, .wifi, .battery, .worldClock, .stopwatch, .shelf].map {
            WidgetPlacementTests.widget($0)
        }
        for widget in widgets where !widget.isOneElement {
            let before = Self.edited(widget)
            let outer = before.room.outer
            for id in before.parts.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
                for handle in ResizeHandle.allCases {
                    guard let start = before.outlines[id] else { continue }
                    for sign in [-1.0, 1.0] {
                        total += 1
                        var resize = ElementResize(
                            id: id, horizontal: handle.horizontal, vertical: handle.vertical, start: start, others: [], bounds: outer, release: 0.6)
                        var points: CGFloat?
                        for step in 0..<60 {
                            resize.move(by: CGSize(width: sign * Double(step), height: sign * Double(step)), keepsRatio: before.keepsShape(id))
                            guard resize.frame != start else { continue }
                            let now = before.putting(id, at: resize.frame, isSized: true)
                            guard let got = now.frames[id] else { continue }
                            if handle.horizontal > 0, abs(got.minX - start.minX) > 1 {
                                faults.add("leading edge moves", "\(Self.name(widget)) \(id.rawValue) \(start) → \(resize.frame): \(got)")
                                break
                            }
                            if handle.horizontal < 0, abs(got.maxX - start.maxX) > 1 {
                                faults.add("trailing edge moves", "\(Self.name(widget)) \(id.rawValue) \(start) → \(resize.frame): \(got)")
                                break
                            }
                            if handle.vertical > 0, abs(got.minY - start.minY) > 1 {
                                faults.add("top edge moves", "\(Self.name(widget)) \(id.rawValue) \(start) → \(resize.frame): \(got)")
                                break
                            }
                            if handle.vertical < 0, abs(got.maxY - start.maxY) > 1 {
                                faults.add("bottom edge moves", "\(Self.name(widget)) \(id.rawValue) \(start) → \(resize.frame): \(got)")
                                break
                            }
                            if let fitted = now.fitted(id) {
                                // (Under the least size a text is read at, its box holds it at that.)
                                if let points, abs(max(fitted.points, 7) - max(points, 7)) > max(1.3, points * 0.3) {
                                    faults.add(
                                        "letters leap",
                                        "\(Self.name(widget)) \(id.rawValue) “\(now.text(id)!)” \(start) → \(resize.frame): \(points) then \(fitted.points)"
                                    )
                                }
                                points = fitted.points
                            }
                        }
                    }
                }
            }
        }
        faults.report(of: total, "resizing")
    }

    /// Some parts placed; the widget at another size and back is what it was, drawn and stored.
    @Test func comesBackAsItWas() {
        var random = FuzzRandom(11)
        let faults = Faults()
        var total = 0
        for kind in Self.kinds {
            let sizes = Self.widgets(kind, all: false).map(\.frame)
            for frame in sizes.shuffled(using: &random).prefix(4) {
                var widget = WidgetPlacementTests.widget(kind, frame.size)
                guard !widget.isOneElement else { continue }
                let room = WidgetLayoutTests.room(widget)
                for (index, part) in WidgetPlacement.parts(of: widget, in: room).enumerated() where index % 2 == 0 {
                    WidgetPlacement.set(
                        part.id,
                        to: part.frame.offsetBy(dx: random.value(-9...9), dy: random.value(-9...9)).insetBy(
                            dx: random.value(-9...2), dy: random.value(-5...1)), in: &widget, room: room)
                }
                let was = Self.drawn(widget)
                for other in sizes where other != frame {
                    total += 1
                    var there = widget
                    there.frame = other
                    for (id, part) in Self.drawn(there) {
                        let edge = WidgetLayoutTests.room(there).outer
                        if ![part.frame.minX, part.frame.minY, part.frame.width, part.frame.height].allSatisfy(\.isFinite) {
                            faults.add("not finite", "\(Self.name(there)) \(id.rawValue)")
                        }
                        if part.frame.width > edge.width * 1.5 || part.frame.height > edge.height * 1.5 {
                            faults.add(
                                "larger than the widget",
                                "\(Self.name(widget)) → \(Self.name(there)) \(id.rawValue): \(was[id]?.frame ?? .zero) then \(part.frame)")
                        }
                    }
                    var back = there
                    back.frame = frame
                    if Self.drawn(back) != was { faults.add("not as it was", "\(Self.name(widget)) → \(Self.name(there))") }
                    // Customize opened there: written down as it is drawn, and stored.
                    let written = WidgetPlacement.rebased(there, in: WidgetLayoutTests.room(there))
                    let data = try! JSONEncoder().encode(written)
                    let read = try! JSONDecoder().decode(IslandWidget.self, from: data)
                    let a = Self.drawn(there)
                    let b = Self.drawn(read)
                    for (id, part) in a
                    where abs(part.frame.width - (b[id]?.frame.width ?? 0)) > 0.1 || abs(part.frame.minX - (b[id]?.frame.minX ?? 0)) > 0.1
                        || abs(part.frame.height - (b[id]?.frame.height ?? 0)) > 0.1 || abs(part.frame.minY - (b[id]?.frame.minY ?? 0)) > 0.1
                    {
                        faults.add(
                            "read back otherwise",
                            "\(Self.name(widget)) → \(Self.name(there)) \(id.rawValue): \(part.frame), then \(b[id]?.frame ?? .zero)")
                    }
                }
            }
        }
        faults.report(of: total, "back")
    }

    /// Parts moved and sized by hand, on a board a tenth larger and at another size of the widget.
    @Test func goesAlongWithItsWidget() {
        let faults = Faults()
        var total = 0
        for kind in Self.kinds {
            for frame in Self.widgets(kind, all: false).map(\.frame) {
                let plain = WidgetPlacementTests.widget(kind, frame.size)
                guard !plain.isOneElement else { continue }
                let room = WidgetLayoutTests.room(plain)
                let larger = WidgetRoom(
                    outer: CGSize(width: room.outer.width * 1.1, height: room.outer.height * 1.1), padding: room.padding, corners: room.corners,
                    hidden: room.hidden)
                let here = WidgetLayouts.layout(plain, room), there = WidgetLayouts.layout(plain, larger)
                // (With room for one more part there, a moved one keeps clear of that.)
                guard here.arrangement == there.arrangement, Set(here.slots.map(\.id)) == Set(there.slots.map(\.id)) else { continue }
                for part in WidgetPlacement.parts(of: plain, in: room) {
                    for move in [
                        CGSize(width: 24, height: 0), CGSize(width: -24, height: 0), CGSize(width: 0, height: 9), CGSize(width: 0, height: -9),
                    ] {
                        total += 1
                        var widget = plain
                        WidgetPlacement.set(part.id, to: part.frame.offsetBy(dx: move.width, dy: move.height), in: &widget, room: room)
                        guard let own = WidgetPlacement.parts(of: plain, in: larger).first(where: { $0.id == part.id }),
                            let now = WidgetPlacement.parts(of: widget, in: larger).first(where: { $0.id == part.id })
                        else { continue }
                        // By the edge its letters stand at: the other may end at the widget's.
                        let at: KeyPath<CGRect, CGFloat> =
                            switch part.text?.alignment {
                            case .leading: \.minX
                            case .trailing: \.maxX
                            default: \.midX
                            }
                        // (Lines from the top on: there may be room for one more in the larger one, until it is moved.)
                        let down: KeyPath<CGRect, CGFloat> = own.text?.vertical == .top ? \.minY : \.midY
                        let moved = CGSize(width: now.frame[keyPath: at] - own.frame[keyPath: at], height: now.frame[keyPath: down] - own.frame[keyPath: down])
                        let isText = part.text != nil
                        // A part that was in its widget is kept in it; one text's room is let past its edge.
                        if isText, abs(moved.width - move.width) > 8 || abs(moved.height - move.height) > 4 {
                            faults.add(
                                "loses its move", "\(Self.name(widget)) \(part.id.rawValue) \(part.frame) by \(move): by \(moved) on the larger board"
                            )
                        }
                    }
                }
            }
        }
        faults.report(of: total, "along")
    }

    /// A text dragged aside a point at a time keeps its size and goes where it is dragged; a longer one stays in the widget.
    @Test func staysInTheWidgetWhereItIsMoved() {
        let faults = Faults()
        let long = "The Long and Winding Road That Leads to Your Door (Remastered 2009)"
        var total = 0
        for (kind, id) in [
            (IslandWidgetKind.nowPlaying, ElementID.trackInfo), (.nowPlaying, .artist), (.volume, .levelValue), (.dateTime, .dateLine),
            (.wifi, .controlName),
        ] {
            for frame in Self.widgets(kind, all: false).map(\.frame) {
                for alignment in [TextStyle.Alignment.leading, .center, .trailing] {
                    var widget = WidgetPlacementTests.widget(kind, frame.size)
                    guard !widget.isOneElement else { continue }
                    widget.textStyles[id, default: .plain].alignment = alignment
                    let before = Self.edited(widget)
                    let outer = before.room.outer
                    guard let start = before.frames[id], let was = before.fitted(id), start.minX >= 0, start.maxX <= outer.width else { continue }
                    var now = before
                    for x in stride(from: start.minX, through: 0, by: -3) + [0] + stride(from: 0, through: outer.width - start.width, by: 3) + [
                        outer.width - start.width
                    ] {
                        total += 1
                        now = now.moving([id], by: CGSize(width: x - now.frames[id]!.minX, height: 0))
                        guard let got = now.frames[id], let part = now.parts[id], let fitted = now.fitted(id) else {
                            faults.add("gone", Self.name(widget))
                            break
                        }
                        if abs(got.minX - x) > 1 {
                            faults.add("not there", "\(Self.name(widget)) \(id.rawValue) \(alignment): \(x), got \(got.minX)")
                            break
                        }
                        if fitted.points != was.points || fitted.lines.map(\.text) != was.lines.map(\.text) {
                            faults.add(
                                "other letters",
                                "\(Self.name(widget)) \(id.rawValue) \(alignment) at \(x) of \(outer.width): \(was.points) then \(fitted.points)")
                            break
                        }
                        guard part.text?.widest == nil else { continue }
                        let longer = WidgetText.fitted(part, text: long).letters.offsetBy(dx: part.frame.minX + now.room.padding, dy: 0)
                        if longer.minX < -1.5 || longer.maxX > outer.width + 1.5 {
                            faults.add(
                                "a longer one runs out", "\(Self.name(widget)) \(id.rawValue) \(alignment) at \(x): \(longer) in \(outer.width)")
                            break
                        }
                    }
                    // And back.
                    now = now.moving([id], by: CGSize(width: start.minX - now.frames[id]!.minX, height: 0))
                    if abs((now.parts[id]?.frame.width ?? 0) - (before.parts[id]?.frame.width ?? 0)) > 0.01 {
                        faults.add("back, yet narrower", "\(Self.name(widget)) \(id.rawValue) \(alignment)")
                    }
                }
            }
        }
        faults.report(of: total, "aside")
    }

    /// The size slider of a text without a box: every size set is there or as near as the widget has room, and back on
    /// Auto it is as it was.
    @Test func theSizeSetIsTheOneDrawn() {
        for kind in [IslandWidgetKind.nowPlaying, .dateTime, .wifi] {
            let edited = Self.edited(WidgetPlacementTests.widget(kind))
            for (id, part) in edited.parts where part.text != nil && edited.shown[id] != nil {
                let before = edited.fitted(id)
                for points in stride(from: edited.sizes(of: id).lowerBound, through: edited.sizes(of: id).upperBound, by: 1) {
                    let set = edited.styling(id) { $0.size = points }
                    #expect((set.fitted(id)?.points ?? 0) <= CGFloat(points), "\(kind) \(id.rawValue) at \(points)")
                    #expect(set.styling(id) { $0.size = nil }.fitted(id) == before, "\(kind) \(id.rawValue) at \(points), then Auto")
                }
            }
        }
    }

    /// A shape goes with its widget to any size, however that is laid out; round ones stay round.
    @Test func shapesGoAlong() {
        let faults = Faults()
        var total = 0
        for kind in [IslandWidgetKind.nowPlaying, .timer, .battery, .volume, .systemStats] {
            for from in Self.widgets(kind, all: false).map(\.frame) {
                for figure in [
                    WidgetFigure(id: ElementID(rawValue: "figure.one"), kind: .line),
                    WidgetFigure(id: ElementID(rawValue: "figure.two"), kind: .ring),
                ] {
                    var widget = WidgetPlacementTests.widget(kind, from.size)
                    guard !widget.isOneElement else { continue }
                    widget.figures = [figure]
                    let room = WidgetLayoutTests.room(widget)
                    let frame =
                        figure.kind == .line
                        ? CGRect(x: 0, y: room.height - 2, width: room.width, height: 2) : CGRect(x: 0, y: 0, width: 12, height: 12)
                    WidgetPlacement.set(figure.id, to: frame, in: &widget, room: room)
                    for to in Self.widgets(kind, all: false).map(\.frame) where to != from {
                        var there = widget
                        there.frame = to
                        guard !there.isOneElement else { continue }
                        total += 1
                        let other = WidgetLayoutTests.room(there)
                        let now = Self.drawn(there)[figure.id]!.frame
                        let isThere =
                            figure.kind == .line
                            ? abs(now.minX) < 1 && abs(now.maxX - other.width) < 1 && abs(now.maxY - other.height) < 3
                            : abs(now.minX) < 1 && abs(now.minY) < 1
                        if !isThere {
                            faults.add(
                                "not where it was put",
                                "\(Self.name(widget)) → \(Self.name(there)) \(figure.kind) \(frame): \(now) in \(other.width)×\(other.height)")
                        }
                        if figure.kind == .ring, abs(now.width / now.height - 1) > 0.05 {
                            faults.add("not round", "\(Self.name(widget)) → \(Self.name(there)): \(now)")
                        }
                        if WidgetPlacement.parts(of: WidgetPlacement.rebased(there, in: other), in: other).first(where: { $0.id == figure.id })?.frame
                            .insetBy(dx: -0.1, dy: -0.1).contains(now) != true
                        {
                            faults.add("written down otherwise", "\(Self.name(there))")
                        }
                    }
                }
            }
        }
        faults.report(of: total, "shapes")
    }

    /// A picture, a ring or a dial moved elsewhere keeps its shape at another size.
    @Test func roundPartsStayRound() {
        let faults = Faults()
        var total = 0
        for kind in Self.kinds {
            for from in Self.widgets(kind, all: false).map(\.frame) {
                let plain = WidgetPlacementTests.widget(kind, from.size)
                guard !plain.isOneElement else { continue }
                let room = WidgetLayoutTests.room(plain)
                for part in WidgetPlacement.parts(of: plain, in: room)
                where part.text == nil && abs(part.frame.width / part.frame.height - 1) < 0.02
                    && (part.slot.isRound || kind.spec.images.contains(part.id))
                {
                    var widget = plain
                    WidgetPlacement.set(
                        part.id, to: CGRect(x: room.width - part.frame.width, y: 0, width: part.frame.width, height: part.frame.height), in: &widget,
                        room: room)
                    for to in Self.widgets(kind, all: false).map(\.frame) where to != from {
                        var there = widget
                        there.frame = to
                        total += 1
                        guard !there.isOneElement, let now = Self.drawn(there)[part.id],
                            let own = WidgetPlacement.parts(
                                of: {
                                    var own = plain
                                    own.frame = to
                                    return own
                                }(), in: WidgetLayoutTests.room(there)
                            ).first(where: { $0.id == part.id }),
                            abs(own.frame.width / own.frame.height - 1) < 0.02
                        else { continue }
                        if abs(now.frame.width / now.frame.height - 1) > 0.05 {
                            faults.add(
                                "not round",
                                "\(Self.name(widget)) → \(Self.name(there)) \(part.id.rawValue): \(part.frame.size) then \(now.frame.size), its own \(own.frame.size)"
                            )
                        }
                    }
                }
            }
        }
        faults.report(of: total, "round")
    }

    /// A symbol alone, sized by a handle: each drawing tells its edges to the next step of the drag (`ElementEditing.shown`), and the size asked for stays.
    @Test func aSymbolStaysAsLargeAsItIsDragged() {
        let faults = Faults()
        var total = 0
        for (kind, id) in [(IslandWidgetKind.volume, ElementID.levelIcon), (.worldClock, .symbol), (.clipboard, .clipSymbol(1))] {
            let widget = WidgetPlacementTests.widget(kind)
            let stored = Self.edited(widget)
            guard let start = stored.frames[id] else { continue }
            let asked = CGRect(
                x: start.minX, y: start.minY, width: start.width + 8, height: (start.height * (start.width + 8) / start.width).rounded())
            var shown = stored.shown
            var sizes: [CGSize] = []
            for _ in 0..<6 {
                total += 1
                // What the editor does at each drawing: the stored widget with what was last drawn, the dragged part put where it is dragged.
                let now = EditedParts(widget, room: stored.room, shown: shown).putting(id, at: asked, isSized: true)
                sizes.append(now.parts[id]!.frame.size)
                shown = Self.edited(now.widget).shown
            }
            if Set(sizes.map { $0.width.rounded() }).count > 1 {
                faults.add("flickers", "\(kind) \(id.rawValue) \(start) to \(asked): \(sizes.map { "\($0.width.rounded())" })")
            }
        }
        faults.report(of: total, "symbol")
    }

    static func drawn(_ widget: IslandWidget) -> [ElementID: PlacedPart] {
        Dictionary(uniqueKeysWithValues: WidgetPlacement.parts(of: widget, in: WidgetLayoutTests.room(widget)).map { ($0.id, $0) })
    }
}
