import SwiftUI

/// The inspector for a text: its size and type, its lines and where they stand, its colour, a background of its own.
///
/// One size for a text, set by one slider; `Auto` is the widget's own, or as large as fills its box. What a long
/// text does is one choice. How small letters may get and how large they grow by themselves is not asked: it
/// follows from the size (`TextFit`).
extension ElementInspector {
    @ViewBuilder func text(_ id: ElementID) -> some View {
        let style = widget.textStyle(of: id)
        InspectorHeader(widget.title(of: id), sort: "Text", symbol: widget.kind.spec.element(id)?.symbol ?? "textformat",
                        reset: resetAction(id), help: "This text as the widget sets it")
        StudioDivider()
        frame(id)
        StudioDivider()
        font(id, style) { InspectorLive { size(id, style) } }
        StudioDivider()
        InspectorLive {
            lines(id, style)
            alignment(id, style, edited.parts[id]?.text)
        }
        StudioDivider()
        letters(id, style)
        StudioDivider()
        background(id, style)
    }

    // MARK: Type

    /// Its size, style and typeface. `size`: none where it is sized elsewhere (in the panel under the editor).
    func font<Size: View>(_ id: ElementID, _ style: TextStyle, @ViewBuilder size: () -> Size = { EmptyView() }) -> some View {
        InspectorSection("Font") {
            size()
            HStack(spacing: 4) {
                HStack(spacing: 4) {
                    styleToggle("Bold", "bold", id, \.isBold)
                    styleToggle("Italic", "italic", id, \.isItalic)
                    styleToggle("Underline", "underline", id, \.isUnderlined)
                    styleToggle("Strikethrough", "strikethrough", id, \.isStruckThrough)
                }
                .tourAnchor(spot: .row(id, .bold))
                Spacer(minLength: 6)
                Picker("Typeface", selection: Binding(get: { style.design }, set: { design in updateText(id) { $0.design = design } })) {
                    ForEach(TextStyle.Design.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
                .help("The typeface")
            }
        }
    }

    /// The letters' size, one slider: moved, that size; Auto, as large as the widget has them, or as fill the
    /// text's box. A size its box has no room for makes the box larger.
    private func size(_ id: ElementID, _ style: TextStyle) -> some View {
        let edited = edited
        let now = edited.points(id).map(Double.init) ?? 12
        // (Its box made smaller since, it is drawn smaller than it was set: the slider says what is seen.)
        return InspectorSize(size: style.size.map { min($0, now) }, now: now, in: edited.sizes(of: id),
                             auto: "Auto: as large as fills the text's box, or as the widget has it without one") { size in
            place { $0.styling(id) { $0.size = size } }
        }
    }

    private func styleToggle(_ title: LocalizedStringKey, _ symbol: String, _ id: ElementID, _ keyPath: WritableKeyPath<TextStyle, Bool>) -> some View {
        Toggle(isOn: Binding(get: { widget.textStyle(of: id)[keyPath: keyPath] }, set: { on in updateText(id) { $0[keyPath: keyPath] = on } })) {
            Image(systemName: symbol).frame(width: 14, height: 14)
        }
        .toggleStyle(.button)
        .help(Text(title))
        .accessibilityLabel(Text(title))
    }

    // MARK: Lines

    /// How many lines it may take, and what a text too long for them does. A figure is on one, and never cut: it would
    /// say something else; in a box, its unit may go under it.
    @ViewBuilder private func lines(_ id: ElementID, _ style: TextStyle) -> some View {
        let edited = edited, isFigure = edited.parts[id]?.text?.hasEvenDigits == true
        let set = style.maxLines
        if !isFigure || set != nil || style.box != nil && edited.text(id)?.contains(" ") == true {
            InspectorSection("Lines") {
                InspectorChoice("Lines", LineChoice(set), of: LineChoice.all(isFigure: isFigure, set: set), name: \.title) { choice in
                    place { $0.with(editing.setting(lines: choice.lines, of: id, in: $0.widget, model)) }
                }
                .help("At most this many lines. Auto: the widget's own, or as many as the text's box holds")
                if !isFigure {
                    InspectorRows {
                        let own = edited.parts[id]?.text?.overflow(.plain, isBox: style.box != nil) ?? .shrink
                        InspectorChoice("Too long", style.overflow ?? own, of: TextStyle.Overflow.allCases, name: \.title) { overflow in
                            place { $0.styling(id) { $0.overflow = overflow == own ? nil : overflow } }
                        }
                        .help("A text too long for its room. Shrink: as much smaller as it takes to be whole. Cut: always at its size, and “…” at the end")
                    }
                }
            }
            StudioDivider()
        }
    }

    /// Auto, or a number of lines.
    private struct LineChoice: Hashable {
        /// nil: Auto.
        var lines: Int?

        init(_ lines: Int?) { self.lines = lines }

        /// A figure is on one line, or, set so, its unit under it.
        static func all(isFigure: Bool, set: Int?) -> [LineChoice] {
            let most = max(isFigure ? 2 : 4, set ?? 1)
            return [LineChoice(nil)] + (1...most).map { LineChoice($0) }
        }

        var title: String { lines.map(String.init) ?? String(localized: "Auto") }
    }

    /// Where a text stands in its room, until set where its `slot` has it: across, and up and down in a box of its own,
    /// which may be taller than its letters. Only what changes something is offered.
    func alignment(_ id: ElementID, _ style: TextStyle, _ slot: TextSlot?) -> some View {
        // Full lines alone are spread to the edges.
        let isSpread = style.alignment == .justified || slot?.hasEvenDigits != true && (style.box != nil || (style.maxLines ?? slot?.lines ?? 1) > 1)
        let across = TextStyle.Alignment.allCases.filter { $0 != .justified || isSpread }
        let down = style.box != nil || style.verticalAlignment != nil ? TextStyle.VerticalAlignment.allCases : []
        let gap: CGFloat = down.isEmpty ? 0 : 10
        let each = (Self.innerWidth - gap) / CGFloat(across.count + down.count)
        return InspectorSection("Alignment") {
            HStack(spacing: gap) {
                InspectorChoice("Across", style.alignment ?? slot?.alignment ?? .leading, of: across, width: (each * CGFloat(across.count)).rounded(),
                                name: \.title, symbol: \.symbol) { alignment in
                    updateText(id) { $0.alignment = alignment == slot?.alignment ? nil : alignment }
                }
                .help(isSpread ? "Left, centre, right, or justified: every full line as wide as the room" : "Left, centre or right in its room")
                if !down.isEmpty {
                    InspectorChoice("Up and down", style.verticalAlignment ?? slot?.vertical ?? .center, of: down, width: (each * CGFloat(down.count)).rounded(),
                                    name: \.title, symbol: \.symbol) { alignment in
                        updateText(id) { $0.verticalAlignment = alignment == slot?.vertical ? nil : alignment }
                    }
                    .help("At the top, in the middle or at the bottom of its box")
                }
            }
        }
    }

    // MARK: Colour and background

    @ViewBuilder func letters(_ id: ElementID, _ style: TextStyle, caption: LocalizedStringKey? = nil) -> some View {
        InspectorSection("Colour", caption: caption) {
            colour(style.color, mixing: .text(id)) { color in updateText(id) { $0.color = color } }
        }
        .tourAnchor(spot: .row(id, .letterColour))
    }

    /// A background behind this text alone: none, or its kind, with how strong it is and its corners.
    private func background(_ id: ElementID, _ style: TextStyle) -> some View {
        InspectorSection("Background") {
            InspectorChoice("Background", BackgroundChoice(style.background), of: BackgroundChoice.allCases, name: \.title) { choice in
                updateText(id) { style in
                    guard let kind = choice.kind else { return style.background = nil }
                    if style.background == nil { style.background = ElementBackground() }
                    style.background?.kind = kind
                }
                mixing = choice == .colour ? .background : mixing == .background ? nil : mixing
            }
            .help("Behind this text only, not the whole widget")
            if let background = style.background {
                if background.kind == .colour {
                    mixer(background.color ?? model.preferences.theme.rgb, .background) { rgb in updateText(id) { $0.background?.color = rgb } }
                }
                InspectorRows {
                    InspectorSlider.share("Opacity", background.effectiveOpacity, in: 0...1, step: 0.01) { opacity in
                        updateText(id) { $0.background?.opacity = opacity }
                    }
                }
                InspectorChoice("Corners", background.corners, of: ElementBackground.Corners.allCases, name: \.title) { corners in
                    updateText(id) { $0.background?.corners = corners }
                }
                .help("The background's corners")
            }
        }
    }

    private enum BackgroundChoice: Hashable, CaseIterable {
        case none, plate, colour, artwork

        init(_ background: ElementBackground?) {
            self = switch background?.kind {
            case nil: .none
            case .plate: .plate
            case .colour: .colour
            case .artwork: .artwork
            }
        }

        var kind: ElementBackground.Kind? {
            switch self {
            case .none: nil
            case .plate: .plate
            case .colour: .colour
            case .artwork: .artwork
            }
        }

        var title: String { kind?.title ?? String(localized: "None") }
    }
}
