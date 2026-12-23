import SwiftUI

/// Customize's band under the editor: the part picked there, larger — a line's or a dial's parts and a shape placed
/// and sized, a text short and long, a button's symbol. With nothing picked, or a part all of which is set beside the
/// editor, a line that says so.
struct CustomizeBand: View {
    let widget: IslandWidget
    let editing: ElementEditing

    @Environment(AppModel.self) private var model

    var body: some View {
        let spec = widget.kind.spec
        if let picked = editing.selected, editing.group.count < 2 {
            if (spec.progressBars + spec.rulers).contains(picked) {
                InnerPartsPanel(widget: widget, editing: editing, id: picked).id(picked)
            } else if let figure = widget.figure(picked) {
                FigurePanel(widget: widget, figure: figure)
            } else if spec.texts.contains(picked) {
                TextSamplesPanel(widget: widget, editing: editing, id: picked)
            } else if editing.edited(widget, in: model).button(picked) != nil {
                ButtonSymbolPanel(widget: widget, editing: editing)
            } else {
                line("hand.draw", "Drag this part in the editor to place it, its handles to size it. The rest is on the right.")
            }
        } else if editing.group.count > 1 {
            line("square.on.square.dashed", "Drag these parts together, or line them up on the right.")
        } else {
            line("cursorarrow.click", "Pick a part in the editor: it is here larger, to set what is in it.")
        }
    }

    private func line(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 22))
            Text(text).font(.callout).multilineTextAlignment(.center)
        }
        .foregroundStyle(SettingsPalette.secondary)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
