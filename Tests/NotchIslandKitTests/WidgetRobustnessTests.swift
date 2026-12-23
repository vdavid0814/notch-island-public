import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Nothing a widget may be stored with or shrunk to stops the app: every kind, in rooms down to none at all, with every part
/// switched on, its texts and drawings at the ends of what Customize lets them be set to.
@MainActor struct WidgetRobustnessTests {
    static let sides: [CGFloat] = [0, 1, 7, 13, 30, 64, 140, 420]

    static func isFinite(_ rect: CGRect) -> Bool { [rect.minX, rect.minY, rect.width, rect.height].allSatisfy(\.isFinite) }

    enum Look: CaseIterable { case plain, everything, smallest, largest, odd }

    static func widget(_ kind: IslandWidgetKind, _ look: Look) -> IslandWidget {
        var options = kind.defaultOptions
        if look != .plain { options.formUnion(kind.spec.elements.map(\.id)) }
        var widget = IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: 4, height: 2), options: options)
        guard look != .plain, look != .everything else { return widget }
        let texts = kind.spec.texts + kind.spec.innerTexts
        for id in texts {
            var style = TextStyle()
            switch look {
            case .smallest:
                style.size = TextStyle.sizes.lowerBound; style.box = .init(width: 1, height: 1)
            case .largest:
                style.size = TextStyle.sizes.upperBound; style.maxLines = TextStyle.lines.upperBound
                style.alignment = .justified; style.box = .init(width: 4000, height: 4000)
            default:
                // Words that do not fit their box, limits of an earlier version at odds, a background.
                style.size = 90; style.legacy = LegacySizing(linesFillBox: true, maximumSize: 8, minimumSize: 90); style.box = .init(width: 12, height: 300)
                style.alignment = .justified; style.verticalAlignment = .bottom; style.background = ElementBackground(); style.isItalic = true
            }
            style.sanitize()
            widget.setTextStyle(style, of: id)
        }
        for id in kind.spec.buttons {
            var button = widget.buttonLook(of: id)
            button.material = look == .largest ? .glass : .regular
            button.iconScale = look == .smallest ? -5 : 1e6
            button.iconOffset = ElementOffset(x: look == .smallest ? -9 : 9, y: 9)
            button.sanitize()
            widget.setButtonLook(button, of: id)
        }
        for id in kind.spec.progressBars {
            var line = widget.progressLook(of: id)
            line.barThickness = look == .smallest ? 0 : 1000
            line.barLength = look == .smallest ? 0 : 1000
            line.barOffset = ElementOffset(x: -5000, y: 5000)
            line.knob = ProgressLook.Knob.allCases.last!
            line.sanitize()
            widget.setProgressLook(line, of: id)
        }
        return widget
    }

    @Test(arguments: IslandWidgetKind.allCases) func partsAreFinite(_ kind: IslandWidgetKind) {
        for look in Look.allCases {
            let widget = Self.widget(kind, look)
            for width in Self.sides {
                for height in Self.sides {
                    let room = IslandWidgetView.room(widget, size: CGSize(width: width, height: height), board: nil)
                    for part in WidgetPlacement.parts(of: widget, in: room) {
                        let frame = part.frame
                        #expect(Self.isFinite(frame), "\(kind) \(look) \(width)x\(height) \(part.id): \(frame)")
                    }
                    let edited = EditedParts(widget, room: room, shown: [:])
                    for (id, frame) in edited.frames {
                        #expect(Self.isFinite(frame), "\(kind) \(look) \(width)x\(height) \(id): \(frame)")
                    }
                }
            }
        }
    }

    /// Laid out and drawn, as a picture (nothing read from the system) and as Customize's editor has it.
    @Test(arguments: IslandWidgetKind.allCases) func drawsAtAnySize(_ kind: IslandWidgetKind) {
        let model = AppModel()
        for look in Look.allCases {
            let widget = Self.widget(kind, look)
            for size in [(0, 0), (1, 1), (13, 13), (30, 64), (64, 30), (420, 20), (20, 420), (420, 140)].map({ CGSize(width: $0.0, height: $0.1) }) {
                for isEditing in [false, true] {
                    let view = IslandWidgetView(widget: widget, size: size)
                        .environment(\.isWidgetPreview, true)
                        .environment(\.isElementEditing, isEditing)
                        .environment(\.widgetDate, Date(timeIntervalSince1970: 1_790_235_660))
                        .environment(model)
                    let renderer = ImageRenderer(content: view.frame(width: 440, height: 440))
                    renderer.scale = 1
                    #expect(renderer.cgImage != nil)
                }
            }
        }
    }

    /// What Customize writes at the ends of its fields and handles.
    @Test(arguments: IslandWidgetKind.allCases) func sizesTypedInAreTaken(_ kind: IslandWidgetKind) {
        let widget = Self.widget(kind, .everything)
        let room = IslandWidgetView.room(widget, size: CGSize(width: 200, height: 90), board: nil)
        let edited = EditedParts(widget, room: room, shown: [:])
        for id in edited.frames.keys {
            for value: CGFloat in [-1e6, -1, 0, 1, 1e6] {
                for result in [edited.sizing(id, width: value), edited.sizing(id, height: value), edited.moving([id], by: CGSize(width: value, height: -value)),
                               edited.boxing(id), edited.aligning([id], to: .right),
                               edited.styling(id) { $0.size = Double(value) }] {
                    let frame = result.frames[id] ?? .zero
                    #expect(Self.isFinite(frame), "\(kind) \(id) \(value): \(frame)")
                }
            }
        }
    }
}
