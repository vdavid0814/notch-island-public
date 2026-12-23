import SwiftUI

/// The inspector for the parts that draw themselves: a picture, a line or a ring, a ruler, a shape.
extension ElementInspector {
    // MARK: A picture

    @ViewBuilder func picture(_ id: ElementID) -> some View {
        let look = widget.imageLook(of: id)
        InspectorHeader(widget.title(of: id), sort: "Picture", symbol: widget.kind.spec.element(id)?.symbol ?? "photo",
                        reset: resetAction(id), help: "The picture as the widget draws it")
        StudioDivider()
        frame(id)
        StudioDivider()
        InspectorSection("Fit", caption: "To Edges grows it to the widget's edges, Fill over all of it, never stretched.") {
            InspectorChoice("Fit", look.fit, of: ImageLook.Fit.allCases, name: \.title) { fit in updatePicture(id) { $0.fit = fit } }
        }
        .tourAnchor(spot: .row(id, .fit))
        StudioDivider()
        InspectorSection("Opacity") {
            InspectorSlider.share("Opacity", look.opacity, in: 0...1, step: 0.01, showsTitle: false) { opacity in updatePicture(id) { $0.opacity = opacity } }
                .help("How strongly the picture is drawn: less lets the widget's background show through")
        }
        StudioDivider()
        InspectorSection("Resize") {
            InspectorSwitch("Keep shape", isOn: look.keepsShape, help: "On: it only grows or shrinks. Off: it stretches as it is resized") { on in
                setKeepsShape(id, on)
            }
        }
    }

    private func updatePicture(_ id: ElementID, _ change: (inout ImageLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.imageLook(of: id)
            change(&look)
            look.sanitize()
            widget.setImageLook(look, of: id)
        }
    }

    /// Kept in shape from now on: one stretched gets its proportions back, as wide as it is.
    private func setKeepsShape(_ id: ElementID, _ on: Bool) {
        let scale = widget.scale(of: id)
        if on, widget.imageLook(of: id).fit == .own, scale.x != scale.y, let drawn = edited.frames[id] {
            place { $0.sizing(id, height: drawn.height / scale.y * scale.x) }
        }
        updatePicture(id) { $0.keepsShape = on }
    }

    // MARK: A line or a ring

    @ViewBuilder func line(_ id: ElementID) -> some View {
        let look = widget.progressLook(of: id)
        // Bent round at this size (a dial, a load's or a level's ring): set the same.
        let isRing = edited.isRound(id)
        InspectorHeader(widget.title(of: id), sort: id == .progress ? "Playback line" : isRing ? "Ring" : "Line",
                        symbol: isRing ? "circle.dashed" : "slider.horizontal.below.rectangle",
                        reset: resetAction(id), help: "This line as the widget draws it")
        StudioDivider()
        frame(id)
        StudioDivider()
        lineLook(id, look, isRing: isRing)
        if isRing { ringThickness(id, look) }
        // The text picked in the panel under the editor: its type and colour.
        if let text = editing.innerPart?.text, let part = ProgressLook.Part.allCases.first(where: { $0.textID(in: id) == text }) {
            innerText(text, of: id, title: part.title(in: id))
        }
    }

    /// A text inside a part, picked in the panel under the editor (where it is placed and sized).
    @ViewBuilder func innerText(_ id: ElementID, of part: ElementID, title: String, caption: LocalizedStringKey? = nil) -> some View {
        let style = widget.textStyle(of: id), isChanged = widget.textStyles[id] != nil || widget.isPlaced(.text(id), in: part)
        StudioDivider()
        InspectorInnerHeader(title: title, help: "This text as the widget sets it, where it has it",
                             reset: isChanged ? { model.editInPoints(widget) { $0.resetText(id, in: part) } } : nil)
        font(id, style)
        // In a box of its own there is room to stand in.
        if style.box != nil {
            StudioDivider()
            alignment(id, style, edited.slot(of: id))
        }
        StudioDivider()
        letters(id, style, caption: caption)
    }

    /// A line's look, the same for one bent round (a ring, a dial): the colour of all of it and of
    /// the part filled, its ends and the knob where it stands.
    @ViewBuilder func lineLook(_ id: ElementID, _ look: ProgressLook, isRing: Bool) -> some View {
        InspectorSection(isRing ? "Ring" : "Bar", caption: isRing ? "The whole ring, under the part filled." : "The whole line, under the part filled.") {
            colour(look.trackColor, mixing: .track) { color in updateLine(id) { $0.trackColor = color } }
        }
        StudioDivider()
        InspectorSection(id == .progress ? "Progress" : "Filled",
                         caption: id == .progress ? "The part played." : id == .levelSlider ? "The part filled, up to the level."
                             : "The part filled. Automatic: the colour of its value.") {
            colour(look.fillColor, mixing: .played) { color in updateLine(id) { $0.fillColor = color } }
        }
        .tourAnchor(spot: .row(id, .played))
        StudioDivider()
        InspectorSection("Ends") {
            InspectorChoice("Ends", look.ends, of: ProgressLook.Ends.allCases, name: \.title) { ends in updateLine(id) { $0.ends = ends } }
        }
        StudioDivider()
        InspectorSection("Knob", caption: "What marks where it stands.") {
            InspectorChoice("Knob", look.knob, of: ProgressLook.Knob.allCases, name: \.title, symbol: \.symbol) { knob in updateLine(id) { $0.knob = knob } }
                .help("The end of the part filled alone, a circle, a capsule or a square")
        }
    }

    /// A ring's thickness (a line's is set by its handles in the panel under the editor; a button's
    /// ring has none).
    @ViewBuilder func ringThickness(_ id: ElementID, _ look: ProgressLook) -> some View {
        StudioDivider()
        InspectorSection("Thickness") {
            InspectorSlider.share("Thickness", look.barThickness, in: ProgressLook.barThicknesses, showsTitle: false) { thickness in
                updateLine(id) { $0.barThickness = thickness }
            }
        }
    }

    func updateLine(_ id: ElementID, _ change: (inout ProgressLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.progressLook(of: id)
            change(&look)
            look.sanitize()
            widget.setProgressLook(look, of: id)
        }
    }

    // MARK: A ruler

    /// A ruler (the timer's): the colour of its ticks, their ends, and what is behind it.
    @ViewBuilder func ruler(_ id: ElementID) -> some View {
        let look = widget.rulerLook(of: id)
        InspectorHeader(widget.title(of: id), sort: "Ruler", symbol: widget.kind.spec.element(id)?.symbol ?? "ruler",
                        reset: resetAction(id), help: "The ruler as the widget draws it")
        StudioDivider()
        frame(id)
        StudioDivider()
        InspectorSection("Colour", caption: "The ticks, the marker under them and the numbers. Automatic is the timer's orange.") {
            colour(look.color, mixing: .ruler) { color in updateRuler(id) { $0.color = color } }
        }
        StudioDivider()
        InspectorSection("Tick Ends") {
            InspectorChoice("Ticks", look.ends, of: ButtonLook.Corners.allCases, name: \.title) { ends in updateRuler(id) { $0.ends = ends } }
        }
        StudioDivider()
        surface("Background", look.surface, mixing: .rulerFill) { change in
            updateRuler(id) { change(&$0.surface) }
        }
        if editing.innerPart == .text(.rulerUnit), widget.shows(.rulerUnit) {
            innerText(.rulerUnit, of: id, title: String(localized: "Unit Name"), caption: "Automatic is the ruler's.")
        }
    }

    private func updateRuler(_ id: ElementID, _ change: (inout RulerLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.rulerLook(of: id)
            change(&look)
            look.sanitize()
            widget.setRulerLook(look, of: id)
        }
    }

    // MARK: A shape

    @ViewBuilder func figureSettings(_ figure: WidgetFigure) -> some View {
        let id = figure.id
        InspectorHeader(title: figure.kind.title, sort: "Shape") {
            Image(systemName: figure.kind.symbol)
        } action: {
            Button("Delete", role: .destructive) {
                withAnimation(.spring(duration: 0.35, bounce: 0.12)) {
                    model.editedWidgets.update(widget.id) { $0.removeFigure(id) }
                }
                editing.selected = nil
            }
            .help("Take this shape off the widget (or press Delete in the editor)")
        }
        StudioDivider()
        frame(id)
        StudioDivider()
        InspectorSection("Colour") {
            colour(figure.color, mixing: .text(id)) { color in updateFigure(id) { $0.color = color } }
        }
        if figure.kind.hasCorners {
            StudioDivider()
            InspectorSection(figure.kind == .line ? "Ends" : "Corners") {
                InspectorChoice("Corners", figure.effectiveCorners, of: WidgetFigure.Corners.allCases, name: \.title) { corners in
                    updateFigure(id) { $0.corners = corners == $0.kind.corners ? nil : corners }
                }
                if figure.kind.canFill {
                    InspectorSwitch("Filled", isOn: figure.isFilled, help: "On: drawn solid. Off: its outline alone") { on in
                        updateFigure(id) { $0.isFilled = on }
                    }
                }
            }
        }
    }

    private func updateFigure(_ id: ElementID, _ change: (inout WidgetFigure) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            guard let index = widget.figures.firstIndex(where: { $0.id == id }) else { return }
            change(&widget.figures[index])
        }
    }
}
