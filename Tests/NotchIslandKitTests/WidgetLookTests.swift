import CoreGraphics
import Foundation
import Testing
@testable import NotchIslandKit

/// What a widget looks right by, whatever its size: names whole, a value larger than its caption, and what
/// stands in a corner as far from the side as from the end.
@MainActor struct WidgetLookTests {
    private static func fitted(_ id: ElementID, _ text: String, _ item: WidgetLayoutTests.Case, shorter: [String] = [], widest: String? = nil) -> FittedText? {
        guard let part = WidgetPlacement.parts(of: item.widget, in: item.room).first(where: { $0.id == id }) else { return nil }
        let (shown, wording) = WidgetText.shown(part, text, shorter: shorter, widest: widest)
        return WidgetText.fitted(shown, text: wording)
    }

    private static let scales: [IslandScale] = [.extraSmall, .compact, .standard, .large]

    /// A control's name is never cut, and never smaller than the state under it but by the half point its weight makes up for.
    @Test(arguments: IslandWidgetKind.allCases.filter { $0.control != nil }) func controlNamesAreWhole(_ kind: IslandWidgetKind) throws {
        let control = try #require(kind.control)
        for item in WidgetLayoutTests.cases(kind, scales: Self.scales) {
            guard let part = WidgetPlacement.parts(of: item.widget, in: item.room).first(where: { $0.id == .controlName }) else { continue }
            let name = WidgetText.fitted(part, text: ControlWidget.wording(control.names, for: part))
            #expect(!name.isCut, "\(item.name): \(name.lines)")
            guard control != .system(.soundOutput), let state = Self.fitted(.controlStatus, control.longestStatus, item) else { continue }
            #expect(name.points >= state.points - 0.5, "\(item.name): the name at \(name.points), its state at \(state.points)")
        }
    }

    /// A readout's value is whole and larger than its caption, with what a real Mac reads.
    @Test(arguments: ["9.6 GB", "13.36 GB", "212 GB", "10:58 PM", "22:58", "11h 59m", "100%", "188 W"]) func valuesLead(_ value: String) {
        for item in WidgetLayoutTests.cases(.memory, scales: Self.scales) {
            guard let text = Self.fitted(.value, value, item) else { continue }
            #expect(!text.isCut, "\(item.name): \(value) is \(text.lines)")
            guard let caption = Self.fitted(.label, "Free", item) else { continue }
            #expect(text.points > caption.points, "\(item.name): \(value) at \(text.points), its caption at \(caption.points)")
        }
    }

    /// Free space reads in whole units from a hundred up, and its widest reading is the widest.
    @Test func diskSpaceIsShort() {
        let locale = Locale(identifier: "en_US")
        let reading = SystemReadings.disk((212_340_000_000, 994_660_000_000), locale: locale)
        #expect(reading.value == "212\u{a0}GB" && reading.caption == "Free Space")
        #expect(reading.detail == ["995\u{a0}GB Total", "of 995\u{a0}GB"])
        #expect(SystemReadings.disk((21_340_000_000, 994_660_000_000), locale: locale).value == "21.3\u{a0}GB")
        #expect(SystemReadings.disk((1_234_000_000_000, 1_994_660_000_000), locale: locale).value == "1.23\u{a0}TB")
        for free: Int64 in [999, 1_000, 99_990_000_000, 100_000_000_000, 999_400_000_000, 999_900_000_000, 7_990_000_000_000] {
            let reading = SystemReadings.disk((free, 8_000_000_000_000), locale: locale)
            #expect(reading.value.count <= (reading.widest ?? "").count, "\(reading.value) is longer than \(reading.widest ?? "")")
            #expect((reading.brief?.value ?? "").count <= (reading.brief?.widest ?? "").count, "\(String(describing: reading.brief))")
        }
    }

    /// The timer's time ends as far from the side as from the bottom, as its button starts.
    @Test func timerCornersMatch() {
        for item in WidgetLayoutTests.cases(.timer, scales: Self.scales) where TimerLayout.arrangement(item.widget, item.room) == .ruled {
            let layout = WidgetLayouts.layout(item.widget, item.room)
            guard layout[.ruler] != nil, let time = layout[.readout]?.letters, let button = layout[.timerActions]?.frame else { continue }
            #expect(abs((item.room.width - time.maxX) - (item.room.height - time.maxY)) <= 1.5, "\(item.name): the time ends at \(time) in \(item.room.size)")
            #expect(abs((item.room.width - time.maxX) - button.minX) <= 1.5, "\(item.name): \(time) and \(button) in \(item.room.size)")
        }
    }

    /// Buttons with nothing beside or over them stand in the middle, whichever of them show now.
    @Test(arguments: [IslandWidgetKind.timer, .stopwatch, .shelf]) func loneButtonsAreInTheMiddle(_ kind: IslandWidgetKind) {
        for item in WidgetLayoutTests.cases(kind, scales: Self.scales) {
            for hidden in [Set<ElementID>(), [.timerCancel, .resetButton]] {
                let room = item.room.hiding(hidden), parts = WidgetPlacement.parts(of: item.widget, in: room).filter { !hidden.contains($0.id) }
                guard !parts.isEmpty, parts.allSatisfy({ $0.button != nil }), !item.widget.isOneElement else { continue }
                let all = parts.reduce(CGRect.null) { $0.union($1.frame) }
                #expect(abs(all.midX - room.width / 2) <= 1 && abs(all.midY - room.height / 2) <= 1, "\(item.name): \(all) in \(room.size)")
            }
        }
    }

    /// A larger shelf never has fewer buttons than a smaller one.
    @Test func largerShelvesKeepTheirButtons() {
        for scale in Self.scales {
            for options in WidgetLayoutTests.options(.shelf) {
                func buttons(_ width: Int, _ height: Int) -> Int {
                    let widget = IslandWidget(kind: .shelf, frame: GridRect(column: 0, row: 0, width: width, height: height), options: options)
                    let layout = WidgetLayouts.layout(widget, WidgetLayoutTests.room(widget, scale: scale))
                    return [ElementID.shelfAirDrop, .shelfClear].count { layout[$0] != nil }
                }
                for height in 1...3 {
                    for width in 2...7 {
                        if width > 2 { #expect(buttons(width, height) >= buttons(width - 1, height), "\(width)×\(height) \(scale) \(options)") }
                        if height == 3 { #expect(buttons(width, 3) >= buttons(width, 2), "\(width)×3 \(scale) \(options)") }
                    }
                }
            }
        }
    }
}
