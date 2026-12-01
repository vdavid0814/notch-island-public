import Foundation

/// The Home the tour's widget steps build, widget by widget: the developer's own of November 2026 —
/// Now Playing, Timer, Screen Recording and System — each where it is there, its plate at the strength
/// it comes with (the tour's plate step lowers it). They are Added as they come (Now Playing's ± seconds
/// on) and given their look by hand in Customize's steps (`look`); System's is as it comes.
///
/// Then the page the tour makes, a copy of the developer's battery page: Battery Chart, Daily Usage,
/// Usage by App, Battery and Battery Health, their plates at 20 %.
@MainActor enum TourBlueprint {
    static let home: WidgetBoard? = try? JSONDecoder().decode(WidgetBoard.self, from: Data(json.utf8))
    static let battery: WidgetBoard? = try? JSONDecoder().decode(WidgetBoard.self, from: Data(batteryJSON.utf8))

    /// The widget of `kind` on either, as it has it: place, parts and look.
    static func widget(_ kind: IslandWidgetKind) -> IslandWidget? { home?.first(of: kind) ?? battery?.first(of: kind) }

    /// Where an Add step puts `kind` when that is not its place, for a later step to put it there:
    /// Battery Chart at its kind's own size (made bigger), Battery beside where it goes (moved).
    static func start(_ kind: IslandWidgetKind) -> GridRect? {
        switch kind {
        case .batteryChart: GridRect(column: 0, row: 0, width: kind.defaultSize.width, height: kind.defaultSize.height)
        case .battery: GridRect(column: 7, row: 2, width: 2, height: 1)
        default: nil
        }
    }

    /// Where a stage step wants its widget: Battery Chart's size, Battery's place (outlined there).
    static func goal(_ focus: TourFocus?) -> GridRect? {
        switch focus {
        case .resizeChart: widget(.batteryChart)?.frame
        case .moveBattery: widget(.battery)?.frame
        default: nil
        }
    }

    /// Added as it comes, every part on, for a later step to set (Battery, down to its time left).
    static func comesReset(_ kind: IslandWidgetKind) -> Bool { kind == .battery || comesPlain(kind) }

    /// Added with nothing of Customize's on it, for Customize's steps to set.
    static func comesPlain(_ kind: IslandWidgetKind) -> Bool { kind == .nowPlaying || kind == .timer || kind == .screenRecording }

    /// `widget` as Customize finds a new one: every part where the widget's layout puts it, as it draws it.
    static func clearLooks(of widget: inout IslandWidget) {
        widget.offsets = [:]
        widget.scales = [:]
        widget.textStyles = [:]
        widget.buttonLooks = [:]
        widget.imageLooks = [:]
        widget.progressLooks = [:]
        widget.designSize = nil
    }

    /// What a step in Customize asks for: whether a widget has it (by the user's hand, a slider near
    /// enough), and that change alone, made (only for a step opened by its link, to try it: the steps
    /// before it done; the tour itself never sets any of it).
    struct Look {
        let isDone: @MainActor (IslandWidget) -> Bool
        let apply: (inout IslandWidget) -> Void
    }

    static func look(_ focus: TourFocus) -> Look? {
        let orange = IslandTheme.RGB(red: 1, green: 0.5725490196078431, blue: 0.18823529411764706)
        switch focus {
        case .coverFit: return image(\.fit, .edges)
        case .coverOpacity:
            return Look(isDone: { abs($0.imageLook(of: .artwork).opacity - 0.7) < 0.03 },
                        apply: { $0.imageLooks[.artwork, default: .plain].opacity = 0.7 })
        case .titleAutoSize: return autoSize(.trackInfo)
        case .titleAutoLines: return text(.trackInfo, \.linesFillBox, true)
        case .titleColour: return text(.trackInfo, \.color, .artwork)
        case .titlePlace: return place(.trackInfo)
        case .titleLargest: return largest(.trackInfo, 15)
        case .artistAutoSize: return autoSize(.artist)
        case .artistAutoLines: return text(.artist, \.linesFillBox, true)
        case .artistBold: return text(.artist, \.isBold, true)
        case .artistPlace: return place(.artist)
        case .artistLargest: return largest(.artist, 15)
        case .progressColour:
            return Look(isDone: { $0.progressLook(of: .progress).fillColor == .artwork },
                        apply: { $0.progressLooks[.progress, default: .plain].fillColor = .artwork })
        case .playGlass: return button(.playbackButtons, \.material, .glass)
        case .previousGlass: return button(.previousButton, \.material, .glass)
        case .previousShape: return button(.previousButton, \.shape, .capsule)
        case .previousPlace: return place(.previousButton)
        case .nextGlass: return button(.nextButton, \.material, .glass)
        case .nextShape: return button(.nextButton, \.shape, .capsule)
        case .nextPlace: return place(.nextButton)
        case .timerElements:
            return Look(isDone: { $0.shows(.timerSeconds) && !$0.shows(.rulerUnit) },
                        apply: { $0.options.insert(.timerSeconds); $0.options.remove(.rulerUnit) })
        case .rulerPlace: return place(.ruler)
        case .timeSize: return points(.readout, \.size, 27)
        case .timeAlign: return text(.readout, \.alignment, .trailing)
        case .timePlace: return place(.readout)
        case .timerGlass: return button(.timerActions, \.material, .glass)
        case .timerShape: return button(.timerActions, \.shape, .capsule)
        case .timerColour:
            return Look(isDone: { $0.buttonLook(of: .timerActions).fill == .colour && near($0.buttonLook(of: .timerActions).fillColor, orange) },
                        apply: {
                            $0.buttonLooks[.timerActions, default: .plain].fill = .colour
                            $0.buttonLooks[.timerActions, default: .plain].fillColor = orange
                        })
        case .timerPlace: return place(.timerActions)
        case .cancelGlass: return button(.timerCancel, \.material, .glass)
        case .cancelSize: return share(.timerCancel, \.size, 0.8)
        case .cancelSymbol: return share(.timerCancel, \.iconScale, 1.05)
        case .cancelPlace: return place(.timerCancel, within: 1.5)
        case .recordingGlass: return button(.controlButton, \.material, .glass)
        case .recordingSize: return share(.controlButton, \.size, 1.9)
        case .recordingSymbol: return share(.controlButton, \.iconScale, 2.3)
        case .recordingAutoSize: return autoSize(.controlName)
        case .recordingLines: return text(.controlName, \.maxLines, 2)
        case .recordingSmallest: return points(.controlName, \.minimumSize, 4)
        case .recordingPlace: return place(.controlName)
        default: return nil
        }
    }

    /// `focus` asked for this and `widget` has it.
    static func isDone(_ focus: TourFocus, _ widget: IslandWidget) -> Bool { look(focus)?.isDone(widget) ?? false }

    /// A step opened by its link: what `focus`, before it, leaves on `widget`.
    static func dress(_ widget: inout IslandWidget, after focus: TourFocus) {
        guard focus.customizes == widget.kind || focus.elements.first?.kind == widget.kind else { return }
        for element in focus.elements {
            if element.on { widget.options.insert(element.id) } else { widget.options.remove(element.id) }
        }
        look(focus)?.apply(&widget)
    }

    /// Where a step's part goes, in the widget's points, from its layout `box` (a text's box hangs
    /// from its corner, the end of its row where it is drawn from there), or nil: `drawn` for the rest.
    /// A text not fitted to its box is seen, and handled, by its letters (`ink`): they are what goes
    /// there, as wide as its box.
    static func goalBox(_ part: ElementID, of kind: IslandWidgetKind, layout box: CGRect, ink: CGRect?) -> CGRect? {
        guard let goal = widget(kind), let style = goal.textStyles[part], let size = style.box else { return nil }
        let offset = goal.offset(of: part)
        let x = (kind.spec.trailingTexts.contains(part) ? box.maxX - size.width : box.minX) + offset.x
        if style.overflow != .shrink, let ink {
            return CGRect(x: x, y: ink.minY + offset.y, width: size.width, height: ink.height)
        }
        return CGRect(x: x, y: box.minY + offset.y, width: size.width, height: size.height)
    }

    /// `widget` with `part` moved and sized as the tour's island has it.
    static func placed(_ part: ElementID, on widget: IslandWidget) -> IslandWidget {
        var placed = widget
        guard let goal = Self.widget(widget.kind) else { return widget }
        placed.offsets[part] = goal.offsets[part]
        placed.scales[part] = goal.scales[part]
        return placed
    }

    private static func near(_ color: IslandTheme.RGB?, _ goal: IslandTheme.RGB) -> Bool {
        guard let color else { return false }
        return abs(color.red - goal.red) < 0.03 && abs(color.green - goal.green) < 0.03 && abs(color.blue - goal.blue) < 0.03
    }

    private static func image<Value: Equatable>(_ path: WritableKeyPath<ImageLook, Value>, _ value: Value) -> Look {
        Look(isDone: { $0.imageLook(of: .artwork)[keyPath: path] == value },
             apply: { $0.imageLooks[.artwork, default: .plain][keyPath: path] = value })
    }

    private static func text<Value: Equatable>(_ part: ElementID, _ path: WritableKeyPath<TextStyle, Value>, _ value: Value) -> Look {
        Look(isDone: { $0.textStyle(of: part)[keyPath: path] == value },
             apply: { $0.textStyles[part, default: .plain][keyPath: path] = value })
    }

    private static func points(_ part: ElementID, _ path: WritableKeyPath<TextStyle, Double?>, _ value: Double) -> Look {
        Look(isDone: { abs(($0.textStyle(of: part)[keyPath: path] ?? 0) - value) < 0.75 },
             apply: { $0.textStyles[part, default: .plain][keyPath: path] = value })
    }

    /// Its letters at most `value` large. A box too low for more already holds them to that: Largest
    /// stands at the top of its slider then and stores nothing (`ElementInspector.font`), so what
    /// counts is the size it comes to, not the number stored, or the step could never be done.
    private static func largest(_ part: ElementID, _ value: Double) -> Look {
        Look(isDone: { widget in
            let style = widget.textStyle(of: part)
            guard let limit = LabelFit.boxLimit(style, size: CGFloat(value), weight: WidgetParts.weight(of: part, in: widget)) else { return false }
            let top = min(max(Double(limit), TextStyle.sizes.lowerBound + 1), TextStyle.sizes.upperBound)
            return abs(min(style.maximumSize ?? top, top) - min(value, top)) < 0.75
        }, apply: { $0.textStyles[part, default: .plain].maximumSize = value })
    }

    /// Auto size on: fitted to a box of its own, which it is given as it is switched on.
    private static func autoSize(_ part: ElementID) -> Look {
        Look(isDone: { $0.textStyle(of: part).overflow == .shrink },
             apply: { widget in
                 widget.textStyles[part, default: .plain].overflow = .shrink
                 if widget.textStyles[part]?.box == nil {
                     widget.textStyles[part]?.box = Self.widget(widget.kind)?.textStyles[part]?.box
                 }
             })
    }

    private static func button<Value: Equatable>(_ part: ElementID, _ path: WritableKeyPath<ButtonLook, Value>, _ value: Value) -> Look {
        Look(isDone: { $0.buttonLook(of: part)[keyPath: path] == value },
             apply: { $0.buttonLooks[part, default: .plain][keyPath: path] = value })
    }

    private static func share(_ part: ElementID, _ path: WritableKeyPath<ButtonLook, Double>, _ value: Double) -> Look {
        Look(isDone: { abs($0.buttonLook(of: part)[keyPath: path] - value) < 0.026 },
             apply: { $0.buttonLooks[part, default: .plain][keyPath: path] = value })
    }

    /// Moved and sized as the tour's island has it, as near as a hand gets it on the outline (`within`
    /// points; a text's box a little more, a button's scale to a point or two).
    private static func place(_ part: ElementID, within tolerance: Double = 2.5) -> Look {
        Look(isDone: { widget in
            guard let goal = Self.widget(widget.kind) else { return false }
            let offset = widget.offset(of: part), wanted = goal.offset(of: part)
            guard abs(offset.x - wanted.x) <= tolerance, abs(offset.y - wanted.y) <= tolerance else { return false }
            if let box = goal.textStyles[part]?.box {
                guard let now = widget.textStyle(of: part).box else { return false }
                // Not fitted to it, its height is room nothing shows.
                let fitted = goal.textStyle(of: part).overflow == .shrink
                return abs(now.width - box.width) <= (fitted ? 3 : 5) && (!fitted || abs(now.height - box.height) <= 3)
            }
            let scale = widget.scale(of: part), wantedScale = goal.scale(of: part)
            return abs(scale.x - wantedScale.x) <= 0.07 && abs(scale.y - wantedScale.y) <= 0.07
        }, apply: { widget in
            guard let goal = Self.widget(widget.kind) else { return }
            widget.offsets[part] = goal.offsets[part]
            widget.scales[part] = goal.scales[part]
            if let box = goal.textStyles[part]?.box { widget.textStyles[part, default: .plain].box = box }
            widget.designSize = goal.designSize
        })
    }

    private static let batteryJSON = #"""
{
 "foreign": [],
 "grid": { "columns": 12, "gap": 5, "rows": 3 },
 "parked": [],
 "version": 3,
 "widgets": [
  { "background": "plate", "backgroundOpacity": 0.2, "frame": { "column": 0, "row": 0, "width": 5, "height": 3 },
    "id": "00000000-0000-0000-0000-000000000011", "kind": "batteryChart", "options": ["label", "value"], "version": 5 },
  { "background": "plate", "backgroundOpacity": 0.2, "frame": { "column": 5, "row": 0, "width": 4, "height": 2 },
    "id": "00000000-0000-0000-0000-000000000012", "kind": "batteryUsage", "options": ["label", "usageDay", "value"], "version": 5 },
  { "background": "plate", "backgroundOpacity": 0.2, "frame": { "column": 9, "row": 0, "width": 3, "height": 3 },
    "id": "00000000-0000-0000-0000-000000000013", "kind": "appUsage", "options": ["label", "usageDay"], "version": 5 },
  { "background": "plate", "backgroundOpacity": 0.2, "frame": { "column": 5, "row": 2, "width": 2, "height": 1 },
    "id": "00000000-0000-0000-0000-000000000014", "kind": "battery", "options": ["timeRemaining"], "version": 5 },
  { "background": "plate", "backgroundOpacity": 0.2, "frame": { "column": 7, "row": 2, "width": 2, "height": 1 },
    "id": "00000000-0000-0000-0000-000000000015", "kind": "batteryHealth", "options": ["label", "symbol"], "version": 5 }
 ]
}
"""#

    private static let json = #"""
{
 "foreign": [],
 "grid": {
  "columns": 12,
  "gap": 5,
  "rows": 3
 },
 "parked": [],
 "version": 3,
 "widgets": [
  {
   "background": "plate",
   "buttonLooks": {
    "nextButton": {
     "corners": "round",
     "fill": "plate",
     "iconEdges": "rounded",
     "iconFill": "automatic",
     "iconOffset": {
      "x": 0,
      "y": 0
     },
     "iconScale": 1,
     "material": "glass",
     "shape": "capsule",
     "size": 1
    },
    "playbackButtons": {
     "corners": "round",
     "fill": "plate",
     "iconEdges": "rounded",
     "iconFill": "automatic",
     "iconOffset": {
      "x": 0,
      "y": 0
     },
     "iconScale": 1,
     "material": "glass",
     "shape": "circle",
     "size": 1
    },
    "previousButton": {
     "corners": "round",
     "fill": "plate",
     "iconEdges": "rounded",
     "iconFill": "automatic",
     "iconOffset": {
      "x": 0,
      "y": 0
     },
     "iconScale": 1,
     "material": "glass",
     "shape": "capsule",
     "size": 1
    }
   },
   "designSize": {
    "height": 3,
    "width": 7
   },
   "imageLooks": {
    "artwork": {
     "fit": "edges",
     "keepsShape": false,
     "opacity": 0.7
    }
   },
   "offsets": {
    "artist": {
     "x": 0,
     "y": 15
    },
    "artwork": {
     "x": -5,
     "y": -123
    },
    "previousButton": {
     "x": 0,
     "y": -1
    },
    "trackInfo": {
     "x": 0,
     "y": 12
    }
   },
   "progressLooks": {
    "progress": {
     "barLength": 1,
     "barOffset": {
      "x": 0,
      "y": 0
     },
     "barThickness": 1,
     "elapsedOffset": {
      "x": 0,
      "y": 0
     },
     "ends": "round",
     "fillColor": {
      "artwork": {}
     },
     "knob": "base",
     "remainingOffset": {
      "x": 0,
      "y": 0
     },
     "trackColor": {
      "automatic": {}
     }
    }
   },
   "scales": {
    "artwork": {
     "x": 2.5057471264367814,
     "y": 2.5057471264367814
    },
    "nextButton": {
     "x": 1.0074074074074073,
     "y": 0.9166666666666666
    },
    "previousButton": {
     "x": 1,
     "y": 0.9166666666666666
    }
   },
   "textStyles": {
    "artist": {
     "alignment": "leading",
     "box": {
      "height": 20,
      "width": 179
     },
     "color": {
      "automatic": {}
     },
     "design": "standard",
     "isBold": true,
     "isItalic": false,
     "isStruckThrough": false,
     "isUnderlined": false,
     "linesFillBox": true,
     "maxLines": 2,
     "maximumSize": 15,
     "overflow": "shrink"
    },
    "trackInfo": {
     "alignment": "leading",
     "box": {
      "height": 22,
      "width": 179
     },
     "color": {
      "artwork": {}
     },
     "design": "standard",
     "isBold": false,
     "isItalic": false,
     "isStruckThrough": false,
     "isUnderlined": false,
     "linesFillBox": true,
     "maxLines": 2,
     "maximumSize": 15,
     "overflow": "shrink"
    }
   },
   "frame": {
    "column": 0,
    "height": 3,
    "row": 0,
    "width": 7
   },
   "id": "00000000-0000-0000-0000-000000000001",
   "kind": "nowPlaying",
   "options": [
    "artist",
    "artwork",
    "playbackButtons",
    "progress",
    "seekButtons",
    "skipButtons",
    "trackInfo"
   ],
   "version": 5
  },
  {
   "background": "plate",
   "buttonLooks": {
    "timerActions": {
     "corners": "round",
     "fill": "colour",
     "fillColor": {
      "blue": 0.18823529411764706,
      "green": 0.5725490196078431,
      "red": 1
     },
     "iconColor": {
      "blue": 1,
      "green": 1,
      "red": 1
     },
     "iconEdges": "rounded",
     "iconFill": "automatic",
     "iconOffset": {
      "x": 0,
      "y": 0
     },
     "iconScale": 1,
     "material": "glass",
     "shape": "capsule",
     "size": 1
    },
    "timerActions.cancel": {
     "corners": "round",
     "fill": "plate",
     "iconEdges": "rounded",
     "iconFill": "automatic",
     "iconOffset": {
      "x": 0,
      "y": 0
     },
     "iconScale": 1.05,
     "material": "glass",
     "shape": "circle",
     "size": 0.8
    }
   },
   "designSize": {
    "height": 2,
    "width": 5
   },
   "frame": {
    "column": 7,
    "height": 2,
    "row": 0,
    "width": 5
   },
   "id": "00000000-0000-0000-0000-000000000002",
   "kind": "timer",
   "offsets": {
    "readout": {
     "x": -1,
     "y": -6.000000000000007
    },
    "ruler": {
     "x": 2,
     "y": 0
    },
    "timerActions": {
     "x": 4,
     "y": 1
    },
    "timerActions.cancel": {
     "x": 2,
     "y": 2
    }
   },
   "options": [
    "readout",
    "ruler",
    "timerSeconds"
   ],
   "scales": {
    "ruler": {
     "x": 0.9797979797979798,
     "y": 1.3055555555555556
    }
   },
   "textStyles": {
    "readout": {
     "alignment": "trailing",
     "box": {
      "height": 32.02446483180427,
      "width": 86.9755351681957
     },
     "color": {
      "automatic": {}
     },
     "design": "standard",
     "isBold": false,
     "isItalic": false,
     "isStruckThrough": false,
     "isUnderlined": false,
     "linesFillBox": false,
     "overflow": "truncate",
     "size": 27
    }
   },
   "version": 5
  },
  {
   "background": "plate",
   "backgroundColor": {
    "blue": 0.9490196078431372,
    "green": 0.20392156862745098,
    "red": 0.8588235294117647
   },
   "buttonLooks": {
    "controlButton": {
     "corners": "round",
     "fill": "plate",
     "iconColor": {
      "blue": 0.27058823529411763,
      "green": 0.25882352941176473,
      "red": 1
     },
     "iconEdges": "rounded",
     "iconFill": "automatic",
     "iconOffset": {
      "x": 0,
      "y": 0
     },
     "iconScale": 2.3,
     "material": "glass",
     "shape": "circle",
     "size": 1.9
    }
   },
   "designSize": {
    "height": 1,
    "width": 2
   },
   "frame": {
    "column": 7,
    "height": 1,
    "row": 2,
    "width": 2
   },
   "id": "00000000-0000-0000-0000-000000000003",
   "kind": "screenRecording",
   "offsets": {
    "controlName": {
     "x": -1,
     "y": -4
    }
   },
   "options": [
    "controlName",
    "controlStatus"
   ],
   "textStyles": {
    "controlName": {
     "alignment": "leading",
     "box": {
      "height": 18,
      "width": 37.53333333333333
     },
     "color": {
      "automatic": {}
     },
     "design": "standard",
     "isBold": false,
     "isItalic": false,
     "isStruckThrough": false,
     "isUnderlined": false,
     "linesFillBox": false,
     "maxLines": 2,
     "minimumSize": 4,
     "overflow": "shrink"
    }
   },
   "version": 5
  },
  {
   "background": "plate",
   "designSize": {
    "height": 1,
    "width": 3
   },
   "frame": {
    "column": 9,
    "height": 1,
    "row": 2,
    "width": 3
   },
   "id": "00000000-0000-0000-0000-000000000004",
   "kind": "systemStats",
   "options": [
    "cpuLoad",
    "memoryLoad",
    "statsGraph"
   ],
   "version": 5
  }
 ]
}
"""#
}
