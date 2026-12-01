import Testing
@testable import NotchIslandKit

/// The tour's steps in Customize: each asks for something a widget as it comes has not got, and
/// together they ask for everything that shows on the tour's island.
@MainActor @Suite struct TourBlueprintTests {
    private func comes(_ kind: IslandWidgetKind) throws -> IslandWidget {
        var widget = try #require(TourBlueprint.widget(kind))
        widget.options = kind.defaultOptions
        TourBlueprint.clearLooks(of: &widget)
        return widget
    }

    @Test(arguments: [IslandWidgetKind.nowPlaying, .timer, .screenRecording])
    func everyStepChangesSomethingAndTheBlueprintHasItAll(_ kind: IslandWidgetKind) throws {
        let goal = try #require(TourBlueprint.widget(kind))
        let plain = try comes(kind)
        for step in TourFocus.allCases where step.customizes == kind && !step.opensCustomize && !step.closesCustomize {
            #expect(!TourBlueprint.isDone(step, plain), "\(step) is done before it is asked for")
            #expect(TourBlueprint.isDone(step, goal), "\(step) is not what the island has")
        }
    }

    @Test(arguments: [IslandWidgetKind.nowPlaying, .timer, .screenRecording])
    func theStepsTogetherLeadToTheBlueprint(_ kind: IslandWidgetKind) throws {
        let goal = try #require(TourBlueprint.widget(kind))
        var widget = try comes(kind)
        for step in TourFocus.allCases { TourBlueprint.dress(&widget, after: step) }
        #expect(widget.options.subtracting([.seekButtons]) == goal.options.subtracting([.seekButtons]))
        #expect(widget.textStyles.keys == goal.textStyles.keys)
        // Fitted to the edges the cover's own place is the fit's, and with Auto lines the lines set wait
        // unused: neither shows.
        var goalOffsets = goal.offsets, goalScales = goal.scales
        goalOffsets[.artwork] = nil
        goalScales[.artwork] = nil
        widget.offsets[.artwork] = nil
        widget.scales[.artwork] = nil
        #expect(widget.offsets == goalOffsets)
        #expect(widget.scales == goalScales)
        for (part, style) in goal.textStyles {
            var wanted = style
            var got = try #require(widget.textStyles[part])
            if style.linesFillBox {
                wanted.maxLines = nil
                got.maxLines = nil
            }
            #expect(got == wanted, "\(part)")
        }
        for (part, look) in goal.buttonLooks {
            // A colour kept for the symbol shows only with Symbol at Colour.
            var wanted = look
            wanted.iconColor = nil
            #expect(widget.buttonLook(of: part) == wanted, "\(part)")
        }
        #expect(widget.imageLook(of: .artwork) == goal.imageLook(of: .artwork))
        #expect(widget.progressLook(of: .progress) == goal.progressLook(of: .progress))
    }

    /// A box too low for more than 15 pt leaves Largest at the top of its slider, nothing stored: the
    /// step is done, or it could never be (seen with the artist's box 18 high).
    @Test func largestCountsTheSizeTheBoxAllows() throws {
        var widget = try comes(.nowPlaying)
        widget.textStyles[.artist, default: .plain].overflow = .shrink
        widget.textStyles[.artist]?.box = TextStyle.BoxSize(width: 150, height: 18.3)
        #expect(TourBlueprint.isDone(.artistLargest, widget))
        widget.textStyles[.artist]?.box = TextStyle.BoxSize(width: 150, height: 40)
        #expect(!TourBlueprint.isDone(.artistLargest, widget))
        widget.textStyles[.artist]?.maximumSize = 15
        #expect(TourBlueprint.isDone(.artistLargest, widget))
        widget.textStyles[.artist]?.maximumSize = 10
        #expect(!TourBlueprint.isDone(.artistLargest, widget))
    }

    /// System has no steps: on the tour's island it is as it comes.
    @Test func systemIsAsItComes() throws {
        let system = try #require(TourBlueprint.widget(.systemStats))
        #expect(system.options == IslandWidgetKind.systemStats.defaultOptions)
        #expect(system.frame.size == IslandWidgetKind.systemStats.defaultSize)
        #expect(system.offsets.isEmpty && system.scales.isEmpty && system.textStyles.isEmpty && system.buttonLooks.isEmpty)
    }

    @Test func customizeComesLast() throws {
        let all = TourFocus.allCases
        let first = try #require(all.firstIndex(of: .customizeNowPlaying))
        #expect(all[first...].allSatisfy { $0.customizes != nil })
        #expect(all.firstIndex(of: .colourOne)! < first)
    }

    /// Every part a step rings is one Customize lets the user pick and set.
    @Test func lookPartsBelongToTheirWidget() {
        for step in TourFocus.allCases {
            guard let part = step.lookPart?.part, let kind = step.customizes else { continue }
            #expect(kind.spec.movable.contains(part), "\(step)")
        }
    }
}
