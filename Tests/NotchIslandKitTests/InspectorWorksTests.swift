import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// No setting of the inspector that does nothing: each one offered for a part changes what its widget draws, for
/// every kind. In a process of its own as `TextFuzzTests` are (`NI_DRIVE`).
@Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_DRIVE"] != nil)) @MainActor struct InspectorWorksTests {
    typealias Change = (name: String, apply: (inout IslandWidget) -> Void)
    /// (With a level to draw: on an empty slider there is no filled part to colour. Only the app's reading.)
    static let model: AppModel = {
        let model = AppModel()
        for kind in [LevelKind.volume, .brightness] { model.levels.injectDemo(kind, value: 0.6) }
        return model
    }()
    static let green = IslandTheme.RGB(red: 0.1, green: 0.9, blue: 0.3)

    /// The widget as the editor draws it: with the parts shown only while something runs.
    static func pixels(_ widget: IslandWidget) throws -> [UInt8] {
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard)
        let size = PlacementFuzzTests.size(widget)
        let view = IslandWidgetView(widget: widget, size: size).frame(width: size.width, height: size.height).background(.black)
            .environment(model).environment(\.isWidgetPreview, true)
            .environment(\.widgetRenderMode, .canvas).environment(\.isElementEditing, true)
            .environment(\.widgetBoard, WidgetBoardShape(grid: .standard, cornerRadius: ConcentricGeometry.boardCornerRadius(layout)))
            .environment(\.widgetDate, WidgetSnapshotTests.date).environment(\.locale, Locale(identifier: "en_US@hours=h23"))
            .environment(\.timeZone, TimeZone(identifier: "Europe/Budapest")!).environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        bytes.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
                .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return bytes
    }

    /// But for the renderer's rounding (`WidgetSnapshotTests`).
    static func isAlike(_ one: [UInt8], _ other: [UInt8]) -> Bool {
        one.count == other.count && !zip(one, other).contains { max($0, $1) - min($0, $1) > 2 }
    }

    static func text(_ id: ElementID, _ name: String, _ change: @escaping (inout TextStyle) -> Void) -> Change {
        (name, { widget in
            // Set at the size it has (`AppModel.editInPoints`).
            (widget.designSize, widget.designPoints) = (widget.frame.size, PlacementFuzzTests.size(widget))
            var style = widget.textStyle(of: id)
            change(&style)
            style.sanitize()
            widget.setTextStyle(style, of: id)
        })
    }

    static func type(_ id: ElementID, _ slot: TextSlot?) -> [Change] {
        // Figures are rounded by themselves.
        (slot?.design == .rounded ? [] : [text(id, "rounded") { $0.design = .rounded }])
            + [text(id, "italic") { $0.isItalic = true }, text(id, "bold") { $0.isBold.toggle() }, text(id, "underlined") { $0.isUnderlined = true },
         text(id, "struck through") { $0.isStruckThrough = true }, text(id, "serif") { $0.design = .serif }, text(id, "mono") { $0.design = .monospaced },
         text(id, "colour") { $0.color = .custom(green) },
         text(id, "size") { $0.size = 6 }, text(id, "size, cut") { ($0.overflow, $0.size) = (.truncate, 6) }]
    }

    static func line(_ id: ElementID, isRing: Bool) -> [Change] {
        func look(_ name: String, _ change: @escaping (inout ProgressLook) -> Void) -> Change {
            (name, { widget in
                var look = widget.progressLook(of: id)
                change(&look)
                widget.setProgressLook(look, of: id)
            })
        }
        return [look("bar's colour") { $0.trackColor = .custom(green) }, look("filled colour") { $0.fillColor = .custom(green) },
                look("sharp ends") { $0.ends = .sharp }, look("rounded ends") { $0.ends = .rounded }, look("thickness") { $0.barThickness = 1.6 }]
            + ProgressLook.Knob.allCases.filter { $0 != .base }.map { knob in look("\(knob) knob") { $0.knob = knob } }
    }

    /// Everything the inspector offers for `id`, and what the panel under the editor does.
    static func changes(_ id: ElementID, of widget: IslandWidget, _ edited: EditedParts) -> [Change] {
        let spec = widget.kind.spec
        var changes: [Change] = []
        if spec.texts.contains(id) {
            changes = type(id, edited.parts[id]?.text) + [text(id, "background") { $0.background = ElementBackground(kind: .colour, color: green) }]
            let part = edited.parts[id]!, frame = part.frame.insetBy(dx: -30, dy: -20)
            for alignment in TextStyle.Alignment.allCases where alignment != (part.text?.alignment ?? .leading) && alignment != .justified {
                changes.append(("\(alignment) in a box", { widget in
                    var style = widget.textStyle(of: id)
                    style.box = TextStyle.BoxSize(width: Double(frame.width), height: Double(frame.height))
                    (style.overflow, style.size, style.alignment) = (.truncate, 6, alignment)
                    (widget.designSize, widget.designPoints) = (widget.frame.size, PlacementFuzzTests.size(widget))
                    widget.setTextStyle(style, of: id)
                }))
            }
        }
        if spec.buttons.contains(id) {
            func look(_ name: String, _ change: @escaping (inout ButtonLook) -> Void) -> Change {
                (name, { widget in
                    var look = widget.buttonLook(of: id)
                    look.material = .solid
                    look.fill = .plate
                    change(&look)
                    look.sanitize()
                    widget.setButtonLook(look, of: id)
                })
            }
            let hasRing = spec.rings.contains(id), isFull = widget.isFixed(id) || edited.parts[id]?.button?.keepsFrame == true
            changes = [look("symbol alone") { $0.material = .regular }, look("colour") { ($0.fill, $0.fillColor) = (.colour, green) },
                       look("no fill") { $0.fill = .none }, look("sharp corners") { $0.corners = .sharp }, look("rounded corners") { $0.corners = .rounded },
                       look("smaller") { $0.size = 0.7 }, look("symbol's size") { $0.iconScale = 0.6 },
                       look("symbol's place") { $0.iconOffset = ElementOffset(x: 3, y: 2) }, look("symbol's colour") { ($0.iconFill, $0.iconColor) = (.colour, green) },
                       look("symbol's outline") { $0.iconFill = .none }]
            if !hasRing { changes += ButtonLook.Shape.allCases.map { shape in look("\(shape)") { $0.shape = shape } } }
            if !isFull { changes.append(look("larger") { $0.size = 1.3 }) }
            if hasRing { changes += line(id, isRing: true) }
        }
        if spec.progressBars.contains(id) {
            changes = line(id, isRing: edited.isRound(id))
            for text in ProgressLook.Part.allCases.compactMap({ $0.textID(in: id) }) where edited.shown[text] != nil {
                changes += type(text, edited.slot(of: text)).map { ("\(text.rawValue)'s \($0.name)", $0.apply) }
            }
        }
        if spec.images.contains(id) {
            func look(_ name: String, _ change: @escaping (inout ImageLook) -> Void) -> Change {
                (name, { widget in
                    var look = widget.imageLook(of: id)
                    change(&look)
                    widget.setImageLook(look, of: id)
                })
            }
            changes = ImageLook.Fit.allCases.filter { $0 != widget.imageLook(of: id).fit }.map { fit in look("\(fit)") { $0.fit = fit } } + [look("opacity") { $0.opacity = 0.4 }]
        }
        if spec.charts.contains(id) {
            func look(_ name: String, _ change: @escaping (inout ChartLook) -> Void) -> Change {
                (name, { widget in
                    var look = widget.chartLook(of: id)
                    change(&look)
                    look.sanitize()
                    widget.setChartLook(look, of: id)
                })
            }
            changes = [look("square corners") { $0.corners = .square }, look("high colour") { $0.highColor = .custom(green) }]
            // (The battery's sample day runs low for one bar, which wide or few bars average away.)
            if widget.kind != .batteryChart { changes.append(look("low colour") { $0.lowColor = .custom(green) }) }
            if id != .tempGraph { changes.append(look("medium colour") { $0.mediumColor = .custom(green) }) }
            changes += id == .tempGraph ? [look("range") { ($0.rangeMinimum, $0.rangeMaximum) = (20, 60) }]
                : [look("no percentages") { $0.percentStep = 0 }, look("quarters") { $0.percentStep = 25 }]
            if let texts: ElementID = id == .tempGraph ? .tempGraphText : id == .statsGraph ? .statsGraphText : nil {
                changes += [text(texts, "texts' colour") { $0.color = .custom(green) }, text(texts, "texts bold") { $0.isBold = true },
                            text(texts, "texts' size") { $0.size = 6 }]
                changes += [look("no names") { $0.showsNames = false }, look("time without glass") { $0.time = .plain },
                            look("no time") { $0.time = .none }, look("key above") { $0.keyPlace = .above }]
            }
        }
        if spec.dayGrids.contains(id) {
            changes = [("days' background", { widget in
                var look = widget.dayGridLook(of: id)
                look.day.material = .solid
                widget.setDayGridLook(look, of: id)
            }), ("grid's background", { widget in
                var look = widget.dayGridLook(of: id)
                look.grid.material = .solid
                widget.setDayGridLook(look, of: id)
            })] + type(.monthDays, nil).filter { $0.name != "largest" }
        }
        if spec.rulers.contains(id) {
            func look(_ name: String, _ change: @escaping (inout RulerLook) -> Void) -> Change {
                (name, { widget in
                    var look = widget.rulerLook(of: id)
                    change(&look)
                    widget.setRulerLook(look, of: id)
                })
            }
            changes = [look("colour") { $0.color = .custom(green) }, look("sharp ticks") { $0.ends = .sharp }, look("rounded ticks") { $0.ends = .rounded },
                       look("background") { $0.material = .solid }, look("round background") { ($0.material, $0.corners) = (.solid, .round) }]
        }
        return changes
    }

    /// The largest size too: what a small widget has no room for.
    static func widgets(_ kind: IslandWidgetKind) -> [IslandWidget] {
        [kind.defaultSize, kind.minimumSize, kind.maximumSize].reduce(into: [GridSize]()) { if !$0.contains($1) { $0.append($1) } }.map {
            IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: $0.width, height: $0.height), options: Set(kind.options))
        }
    }

    /// The kinds this process takes: all, or with `NI_PART=2/4` every fourth from the second on, so four can share them.
    static var kinds: [IslandWidgetKind] {
        let part = (ProcessInfo.processInfo.environment["NI_PART"] ?? "1/1").split(separator: "/").compactMap { Int($0) }
        guard part.count == 2, part[1] > 0 else { return PlacementFuzzTests.kinds }
        return PlacementFuzzTests.kinds.enumerated().filter { $0.offset % part[1] == part[0] % part[1] }.map(\.element)
    }

    @Test func everySettingShows() throws {
        var idle: [String] = [], total = 0
        for kind in Self.kinds {
            for widget in Self.widgets(kind) {
                let edited = PlacementFuzzTests.edited(widget)
                let before = try Self.pixels(widget)
                // Drawn alike twice: what differs after a change is the change's.
                #expect(Self.isAlike(try Self.pixels(widget), before), "\(kind.rawValue)")
                for id in edited.parts.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
                    var solid: [UInt8]?
                    if widget.kind.spec.buttons.contains(id) {
                        var plain = widget
                        var look = widget.buttonLook(of: id)
                        (look.material, look.fill) = (.solid, .plate)
                        plain.setButtonLook(look, of: id)
                        solid = try Self.pixels(plain)
                    }
                    for change in Self.changes(id, of: widget, edited) {
                        var changed = widget
                        change.apply(&changed)
                        // Already so.
                        if widget.kind.spec.buttons.contains(id), changed.buttonLook(of: id).shape == widget.buttonLook(of: id).shape,
                           change.name == "circle" || change.name == "capsule" { continue }
                        // A cover standing in the corner has no edges to go to: of its own size as it is.
                        if change.name == "own", let slot = edited.parts[id]?.slot, slot.edges == slot.frame { continue }
                        total += 1
                        if Self.isAlike(try Self.pixels(changed), solid ?? before) {
                            idle.append("\(kind.rawValue) \(widget.frame.width)×\(widget.frame.height) \(id.rawValue): \(change.name)")
                        }
                    }
                }
            }
        }
        for line in idle { print("IDLE", line) }
        #expect(idle.isEmpty, "\(idle.count) of \(total) settings change nothing")
    }
}
