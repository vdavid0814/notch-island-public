import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The tour's island and Customize's steps that lead to it: each asks for something a widget as it comes
/// has not got, and together they ask for everything that is not as it comes.
@MainActor @Suite struct TourBlueprintTests {
    private nonisolated static let kinds: [IslandWidgetKind] = [.nowPlaying, .timer, .screenRecording]

    /// `kind` as it comes, where the tour's island has it: Now Playing without the looks its steps make.
    private func comes(_ kind: IslandWidgetKind) throws -> IslandWidget {
        var widget = IslandWidget(kind: kind, frame: try #require(TourBlueprint.widget(kind)).frame, options: kind.defaultOptions)
        guard kind == .nowPlaying, let added = TourBlueprint.added(kind) else { return widget }
        (widget.textStyles, widget.progressLooks, widget.imageLooks) = (added.textStyles, added.progressLooks, added.imageLooks)
        return widget
    }

    /// The room Customize lays `widget` out in, with the island at `scale`.
    private func room(_ widget: IslandWidget, _ scale: IslandScale) -> WidgetRoom {
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: scale), grid = TourBlueprint.home.grid
        let size = WidgetBoardGeometry(size: WidgetsSettingsPage.boardSize(layout), grid: grid).laidSize(for: widget.frame)
        return IslandWidgetView.room(widget, size: size,
                                     board: WidgetBoardShape(grid: grid, cornerRadius: ConcentricGeometry.boardCornerRadius(layout)))
    }

    /// The steps done in Customize on `kind`.
    private func steps(_ kind: IslandWidgetKind) -> [TourFocus] {
        TourFocus.allCases.filter { $0.customizes == kind && !$0.opensCustomize && !$0.closesCustomize }
    }

    @Test(arguments: kinds, IslandScale.allCases)
    func everyStepChangesSomethingAndTheBlueprintHasItAll(_ kind: IslandWidgetKind, _ scale: IslandScale) throws {
        let goal = try #require(TourBlueprint.widget(kind)), plain = try comes(kind)
        for step in steps(kind) {
            #expect(!TourBlueprint.isDone(step, plain, in: room(plain, scale)), "\(step) is done before it is asked for")
            #expect(TourBlueprint.isDone(step, goal, in: room(goal, scale)), "\(step) is not what the island has")
        }
    }

    /// From the widget as its Add step puts it there, step by step: none undoes one before it.
    @Test(arguments: kinds) func theStepsTogetherLeadToTheBlueprint(_ kind: IslandWidgetKind) throws {
        let goal = try #require(TourBlueprint.widget(kind))
        var widget = try #require(TourBlueprint.added(kind)), done: [TourFocus] = []
        for step in TourFocus.allCases {
            TourBlueprint.dress(&widget, after: step)
            if steps(kind).contains(step) { done.append(step) }
            for step in done { #expect(TourBlueprint.isDone(step, widget, in: room(widget, .standard)), "\(step)") }
        }
        widget.id = goal.id
        #expect(widget == goal)
    }

    /// Nothing on the tour's island that no step asks for: each part changed is one a step sets, and
    /// without any one of the steps the widget is another.
    @Test(arguments: kinds) func nothingElseIsAskedFor(_ kind: IslandWidgetKind) throws {
        let goal = try #require(TourBlueprint.widget(kind)), asked = Set(steps(kind).compactMap(\.lookPart?.part))
        let plain = try comes(kind), parts = Set(kind.spec.elements.map(\.id)).union(goal.movableElements)
        let changed = parts.filter { id in
            goal.offsets[id] != plain.offsets[id] || goal.scales[id] != plain.scales[id] || goal.textStyle(of: id) != plain.textStyle(of: id)
                || goal.buttonLooks[id] != plain.buttonLooks[id] || goal.imageLook(of: id) != plain.imageLook(of: id)
                || goal.progressLook(of: id) != plain.progressLook(of: id) || goal.rulerLooks[id] != plain.rulerLooks[id]
        }
        #expect(changed == asked)
        for missing in steps(kind) {
            var widget = plain
            for step in TourFocus.allCases where step != missing { TourBlueprint.dress(&widget, after: step) }
            #expect(widget != goal, "\(missing)")
        }
    }

    /// The place outlined in the editor is what the step wants: a hand that puts Play there is done, near
    /// it too, and Play stays clear of the buttons beside it.
    @Test(arguments: IslandScale.allCases) func playGoesWhereItIsOutlined(_ scale: IslandScale) throws {
        let widget = try comes(.nowPlaying), room = room(widget, scale)
        let edited = EditedParts(widget, room: room, shown: [:])
        let outline = try #require(TourBlueprint.goal(.playbackButtons, in: edited))
        let now = try #require(edited.frames[.playbackButtons])
        #expect(outline.width >= now.width * 1.2 && outline.contains(now))
        let placed = edited.putting(.playbackButtons, at: outline)
        #expect(TourBlueprint.isDone(.playPlace, placed.widget, in: room))
        #expect(TourBlueprint.isDone(.playPlace, edited.putting(.playbackButtons, at: outline.insetBy(dx: 1, dy: 1)).widget, in: room))
        #expect(TourBlueprint.goal(.playbackButtons, in: placed) == outline)
        let play = try #require(placed.frames[.playbackButtons]), line = try #require(placed.frames[.progress])
        #expect(placed.frames.allSatisfy { $0.key == .playbackButtons || $0.key == .progress || !$0.value.intersects(play) })
        // Between the times, under the line itself.
        #expect(play.minY >= line.midY, "\(play) \(line)")
        #expect(CGRect(origin: .zero, size: room.outer).contains(outline))
    }

    /// System has no steps: on the tour's island it is as it comes.
    @Test func systemIsAsItComes() throws { #expect(TourBlueprint.widget(.systemStats) == (try comes(.systemStats))) }

    /// Every widget has its cells free, and is Added as it comes: only the elements a step switches are the
    /// other way, for it to switch.
    @Test func widgetsAreAddedAsTheyCome() throws {
        for (board, count) in [(TourBlueprint.home, 4), (TourBlueprint.battery, 5)] {
            #expect(board.widgets.count == count && board.parked.isEmpty)
            for goal in board.widgets {
                let added = try #require(TourBlueprint.added(goal.kind))
                var plain = try comes(goal.kind)
                plain.id = added.id
                plain.frame = TourBlueprint.start(goal.kind) ?? goal.frame
                plain.backgroundOpacity = goal.backgroundOpacity
                for element in TourFocus.switched(on: goal.kind) {
                    #expect(added.shows(element.id) != element.on && goal.shows(element.id) == element.on, "\(element)")
                    if element.on { plain.options.remove(element.id) } else { plain.options.insert(element.id) }
                }
                #expect(added == plain)
            }
        }
    }

    /// Last, and short.
    @Test func customizeComesLast() throws {
        let all = TourFocus.allCases
        let first = try #require(all.firstIndex(of: .customizeNowPlaying))
        #expect(all[first...].allSatisfy { $0.customizes != nil })
        #expect(all[first...].count <= 15)
        #expect(all.firstIndex(of: .colourOne)! < first)
    }

    /// Every part a step rings is one Customize lets the user pick, and its panel has the row the step sets it in.
    @Test func lookPartsBelongToTheirWidget() throws {
        for step in TourFocus.allCases {
            guard let look = step.lookPart, let spec = step.customizes?.spec else { continue }
            #expect(spec.movable.contains(look.part), "\(step)")
            let parts = switch look.row {
            case .fit: spec.images
            case .letterColour, .bold: spec.texts
            case .played: spec.progressBars
            case .background, .symbolSize: spec.buttons
            case .place: spec.movable
            }
            #expect(parts.contains(look.part), "\(step)")
        }
    }

    /// Of the mixer's circles the red one alone is red, and so is the island's.
    @Test func onlyRedIsRed() {
        for preset in IslandTheme.Preset.allCases { #expect(TourBlueprint.isRed(preset.color) == (preset == .red), "\(preset)") }
        #expect(TourBlueprint.isRed(TourBlueprint.widget(.screenRecording)?.buttonLook(of: .controlButton).fillColor))
        #expect(!TourBlueprint.isRed(nil))
    }

    /// What a step rings is really there: its part in the editor to be picked, and once it is, the row that
    /// sets it, beside the editor or under it, no wider than its panel.
    @Test(arguments: kinds) func whatAStepRingsIsThere(_ kind: IslandWidgetKind) async throws {
        let model = AppModel(), widget = try comes(kind), size = room(widget, .standard).outer
        for step in steps(kind) {
            guard let look = step.lookPart else { continue }
            model.tour.focus = step
            let editing = ElementEditing()
            let host = NSHostingView(rootView: HStack {
                WidgetElementEditor(widget: widget, natural: size, scale: 2, isIn: true, editing: editing)
                ElementInspector(widget: widget, editing: editing)
                CustomizeBand(widget: widget, editing: editing)
            }.environment(model))
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1600, height: 900), styleMask: .borderless, backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            #expect(TourAnchorView.shown(.editorPart(look.part), in: window) != nil, "\(step): its part")
            if look.row != .place { #expect(TourAnchorView.shown(step, in: window) == nil, "\(step): not picked yet") }
            editing.selected = look.part
            host.layoutSubtreeIfNeeded()
            // The system's bars in it find their own width a moment later.
            try await Task.sleep(for: .seconds(0.2))
            host.layoutSubtreeIfNeeded()
            guard look.row != .place else { continue }
            #expect((TourAnchorView.shown(step, in: window)?.frame.width).map { $0 <= ElementInspector.innerWidth + 1 } == true, "\(step): its row")
        }
    }
}
