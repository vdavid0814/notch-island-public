import SwiftUI

/// The inspector for a button: what it is made of, its shape, its fill, its symbol — and, round some, a ring.
extension ElementInspector {
    @ViewBuilder func button(_ id: ElementID) -> some View {
        let look = widget.buttonLook(of: id)
        InspectorHeader(title: widget.title(of: id), sort: "Button") {
            WidgetSymbol(symbol: buttonSymbol(id), points: 16, style: AnyShapeStyle(.secondary))
        } action: {
            InspectorReset(help: "This button as the widget draws it", action: resetAction(id))
        }
        if id == .seekBackButton || id == .seekForwardButton {
            StudioDivider()
            // One setting for both: back and forward jump as far.
            InspectorSection("Jump", caption: "How far back and forward jump, both alike.") {
                InspectorMenu(title: "By", value: widget.effectiveSeekSeconds, values: IslandWidget.seekChoices,
                              name: { String(localized: "\($0) seconds") }) { seconds in
                    model.editedWidgets.update(widget.id) { $0.seekSeconds = seconds == 15 ? nil : seconds }
                }
            }
        }
        StudioDivider()
        frame(id)
        StudioDivider()
        InspectorSection("Material") {
            InspectorChoice("Material", look.material, of: ButtonLook.Material.allCases, name: \.title) { material in
                updateLook(id) { $0.material = material }
            }
            .help("The symbol alone, on an opaque shape, or on Liquid Glass")
        }
        if look.material.hasShape {
            // Inside a ring it is round as that is.
            let hasRing = widget.kind.spec.rings.contains(id)
            // There, on a dial and in one cell it has all of its room as it is: only smaller.
            let isFull = widget.isFixed(id) || edited.parts[id]?.button?.keepsFrame == true
            StudioDivider()
            if !hasRing {
                InspectorSection("Shape") {
                    InspectorChoice("Shape", look.shape, of: ButtonLook.Shape.allCases, name: \.title) { shape in
                        updateLook(id) { $0.shape = shape }
                    }
                }
                StudioDivider()
            }
            InspectorSection("Corners") {
                InspectorChoice("Corners", look.corners, of: ButtonLook.Corners.allCases, name: \.title) { corners in
                    updateLook(id) { $0.corners = corners }
                }
                .help("Round: a circle or a capsule. Sharp or rounded: a square or a rectangle")
            }
            StudioDivider()
            InspectorSection("Background", caption: Self.fillCaption(look.fill)) {
                InspectorChoice("Background", look.fill, of: ButtonLook.Fill.allCases, name: \.title) { fill in
                    updateLook(id) { look in
                        look.fill = fill
                        if fill == .colour, look.fillColor == nil { look.fillColor = model.preferences.theme.rgb }
                    }
                    mixing = fill == .colour ? .buttonFill : nil
                }
                if look.fill == .colour {
                    mixer(look.fillColor ?? model.preferences.theme.rgb, .buttonFill) { rgb in updateLook(id) { $0.fillColor = rgb } }
                }
                let most = isFull ? 1 : ButtonLook.sizes.upperBound
                InspectorSlider.share("Size", min(look.size, most), in: ButtonLook.sizes.lowerBound...most) { size in
                    updateLook(id) { $0.size = size }
                }
                .help(isFull ? "The button's shape smaller than the room it has here; its symbol keeps its size"
                      : "The button's shape larger or smaller; its symbol keeps its size")
            }
            .tourAnchor(spot: .row(id, .background))
        }
        StudioDivider()
        InspectorSection("Symbol", caption: "Its colour; its size and place are set under the editor.") {
            InspectorChoice("Symbol colour", look.iconFill, of: ButtonLook.IconFill.allCases, name: \.title) { fill in
                updateLook(id) { look in
                    look.iconFill = fill
                    if fill == .colour, look.iconColor == nil { look.iconColor = model.preferences.theme.rgb }
                }
                mixing = fill == .colour ? .icon : nil
            }
            .help("Auto: as the button's state colours it. None: its outline alone. Cover: the artwork's colour")
            if look.iconFill == .colour {
                mixer(look.iconColor ?? model.preferences.theme.rgb, .icon) { rgb in updateLook(id) { $0.iconColor = rgb } }
            }
        }
        // The ring round it (the battery's charge), set as a line is.
        if widget.kind.spec.rings.contains(id) {
            let ring = widget.progressLook(of: id)
            StudioDivider()
            InspectorInnerHeader(title: String(localized: "Charge"), caption: "The ring round it, filled as far as the battery is.",
                                 help: "The ring as the widget draws it", reset: ring == .plain ? nil : { updateLine(id) { $0 = .plain } })
            lineLook(id, ring, isRing: true)
            ringThickness(id, ring)
        }
    }

    /// The symbol in the header: the one it shows now, but play and pause as one.
    private func buttonSymbol(_ id: ElementID) -> String {
        switch id {
        case .playbackButtons, .stopwatchButton: "playpause.fill"
        case .seekBackButton: "gobackward"
        case .seekForwardButton: "goforward"
        default: edited.button(id)?.symbol ?? widget.kind.spec.element(id)?.symbol ?? "circle"
        }
    }

    func updateLook(_ id: ElementID, _ change: (inout ButtonLook) -> Void) {
        model.editedWidgets.update(widget.id) { widget in
            var look = widget.buttonLook(of: id)
            change(&look)
            look.sanitize()
            widget.setButtonLook(look, of: id)
        }
    }

    // MARK: What is behind a part

    /// What the fill picked is.
    static func fillCaption(_ fill: ButtonLook.Fill) -> LocalizedStringKey {
        switch fill {
        case .automatic: "Auto: in the widget's colour where it is the main button or on, otherwise clear."
        case .plate: "Plate: clear on glass, grey on a solid shape."
        case .colour: "Colour: tinted in the colour you mix."
        case .none: "None: a faint grey edge only."
        case .artwork: "Cover: the artwork's colour while something plays."
        }
    }

    /// What is behind a ruler or a day, as a button's shape is set: its material, and with one its corners
    /// and its fill.
    @ViewBuilder func surface(_ title: LocalizedStringKey, caption: LocalizedStringKey? = nil, _ look: SurfaceLook, mixing key: Mixing,
                              update: @escaping ((inout SurfaceLook) -> Void) -> Void) -> some View {
        InspectorSection(title, caption: caption) {
            InspectorChoice("Material", look.material, of: ButtonLook.Material.allCases, name: { $0 == .regular ? "None" : $0.title }) { material in
                update { $0.material = material }
            }
            .help("Nothing, an opaque shape, or Liquid Glass")
            if look.material.hasShape {
                Text("Corners").font(.callout)
                InspectorChoice("Corners", look.corners, of: ButtonLook.Corners.allCases, name: \.title) { corners in update { $0.corners = corners } }
                    .help("Its corners: Round makes it a capsule, or a circle")
                Text("Fill").font(.callout)
                InspectorChoice("Fill", look.fill, of: ButtonLook.Fill.allCases.filter { $0 != .automatic }, name: \.title) { fill in
                    update { look in
                        look.fill = fill
                        if fill == .colour, look.fillColor == nil { look.fillColor = model.preferences.theme.rgb }
                    }
                    mixing = fill == .colour ? key : nil
                }
                .help("Its fill. None: a faint grey edge only. Cover: the artwork's colour")
                if look.fill == .colour {
                    mixer(look.fillColor ?? model.preferences.theme.rgb, key) { rgb in update { $0.fillColor = rgb } }
                }
            }
        }
    }
}
