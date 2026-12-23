import SwiftUI

/// Customize's right panel: how the part picked in the editor is set. Every sort of part starts with where
/// it is and how large (`InspectorFrame`), then its look — a text's type, lines, colour and background
/// (`TextStyle`), a button's material, shape, fill and symbol (`ButtonLook`; the symbol is placed in the
/// panel under the editor), a line's, a picture's, a chart's own.
///
/// What it says is what is drawn: it reads the widget through `EditedParts`, as the editor does, and
/// writes through it.
struct ElementInspector: View, Equatable {
    let widget: IslandWidget
    let editing: ElementEditing

    /// The same but for where a line's parts are (`IslandWidget.withoutLinePlacement`): nothing here
    /// shows that. What it reads of `editing` and the model it follows by itself.
    nonisolated static func == (old: ElementInspector, new: ElementInspector) -> Bool {
        old.editing === new.editing && old.widget.withoutLinePlacement == new.widget.withoutLinePlacement
    }

    @Environment(AppModel.self) var model
    /// The colour whose mixer is open.
    @State var mixing: Mixing?
    /// Which of a chart's colours is set; nil: its first.
    @State var chartColour: Mixing?

    enum Mixing: Hashable {
        /// A text's letters (the title's, a time's), a shape's lines.
        case text(ElementID)
        case background, buttonFill, icon, track, played
        case chartLow, chartMedium, chartHigh
        case ruler, rulerFill
        case dayFill, gridFill
    }

    /// The panel's inside: its bars are made exactly as wide.
    static let innerWidth = WidgetCustomizeView.panelWidth - 32

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: StudioDivider.spacing) {
                if editing.group.count >= 2 {
                    groupSettings(editing.group)
                } else if let id = editing.selected {
                    settings(of: id)
                } else {
                    placeholder
                }
            }
            .frame(width: Self.innerWidth, alignment: .leading)
            .padding(16)
            // A section coming or going makes its room smoothly.
            .animation(.spring(duration: 0.35, bounce: 0.12), value: widget.withoutLinePlacement)
            .animation(.spring(duration: 0.35, bounce: 0.12), value: mixing)
        }
        .scrollIndicators(.never)
        .onChange(of: editing.selected) { (mixing, chartColour) = (nil, nil) }
    }

    @ViewBuilder private func settings(of id: ElementID) -> some View {
        let spec = widget.kind.spec
        if spec.texts.contains(id) {
            text(id)
        } else if spec.buttons.contains(id) {
            button(id)
        } else if spec.progressBars.contains(id) {
            line(id)
        } else if spec.images.contains(id) {
            picture(id)
        } else if spec.charts.contains(id) {
            chart(id)
        } else if spec.rulers.contains(id) {
            ruler(id)
        } else if spec.dayGrids.contains(id) {
            dayGrid(id)
        } else if let figure = widget.figure(id) {
            figureSettings(figure)
        } else if spec.movable.contains(id) {
            // A part with a look of its own only (Usage by App's rows, the shelf's files).
            InspectorHeader(widget.title(of: id), sort: "Part", symbol: spec.element(id)?.symbol ?? "square.dashed",
                            reset: resetAction(id), help: "This part where the widget has it, at its own size")
            StudioDivider()
            frame(id)
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "cursorarrow.click")
                .font(.system(size: 26))
                .foregroundStyle(SettingsPalette.secondary)
            Text("Click a part in the editor to set how it looks.")
                .font(.callout)
                .foregroundStyle(SettingsPalette.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // MARK: Reading and writing

    /// The widget's parts as they are drawn.
    var edited: EditedParts { editing.edited(widget, in: model) }

    /// The widget as `change` leaves its parts: as it stands in the store, not the one the panel was last
    /// drawn for, which where a line's parts were placed since (`==`) does not know of it.
    func place(_ change: (EditedParts) -> EditedParts) {
        let current = model.editedWidgets.board.widget(widget.id) ?? widget
        let new = change(editing.edited(current, in: model)).widget
        model.editedWidgets.update(widget.id) { $0 = new }
    }

    /// `id` as the widget has it of its own, moved and sized back too.
    func reset(_ id: ElementID) {
        mixing = nil
        model.editedWidgets.update(widget.id) { $0.resetPart(id) }
    }

    /// Reset, where `id` has anything to put back.
    func resetAction(_ id: ElementID) -> (() -> Void)? { widget.isPartChanged(id) ? { reset(id) } : nil }

    func updateText(_ id: ElementID, _ change: (inout TextStyle) -> Void) {
        model.editInPoints(widget) { widget in
            var style = widget.textStyle(of: id)
            change(&style)
            style.sanitize()
            widget.setTextStyle(style, of: id)
        }
    }

    // MARK: Colours

    /// Automatic, Custom (with its mixer) or Artwork: every colour picked the same way.
    @ViewBuilder func colour(_ color: TextStyle.TextColor, mixing key: Mixing, set: @escaping (TextStyle.TextColor) -> Void) -> some View {
        InspectorChoice("Colour", ColourChoice(color), of: ColourChoice.allCases, name: \.title) { choice in
            switch choice {
            case .automatic: set(.automatic)
            case .artwork: set(.artwork)
            case .custom:
                if case .custom = color { break }
                set(.custom(model.preferences.theme.rgb))
            }
            mixing = choice == .custom ? key : nil
        }
        if case .custom(let rgb) = color { mixer(rgb, key) { set(.custom($0)) } }
    }

    private enum ColourChoice: Hashable, CaseIterable {
        case automatic, custom, artwork

        init(_ color: TextStyle.TextColor) {
            self = switch color {
            case .automatic: .automatic
            case .custom: .custom
            case .artwork: .artwork
            }
        }

        var title: String {
            switch self {
            case .automatic: "Automatic"
            case .custom: "Custom"
            case .artwork: "Artwork"
            }
        }
    }

    /// A colour's swatch and hex, the button that opens its mixer, and the mixer.
    @ViewBuilder func mixer(_ rgb: IslandTheme.RGB, _ key: Mixing, set: @escaping (IslandTheme.RGB) -> Void) -> some View {
        let isOpen = mixing == key
        HStack(spacing: 10) {
            Circle()
                .fill(rgb.color)
                .overlay { Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1) }
                .frame(width: 24, height: 24)
            Text(rgb.hex).font(.callout).monospaced()
            Spacer(minLength: 8)
            MixButton(isOpen: isOpen, toggle: { mixing = isOpen ? nil : key })
        }
        if isOpen {
            ColorMixer(rgb: Binding(get: { rgb }, set: set), compact: true)
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.04), in: .rect(cornerRadius: 16, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1) }
                .transition(.scale(scale: 0.9, anchor: .top).combined(with: .opacity))
        }
    }
}
