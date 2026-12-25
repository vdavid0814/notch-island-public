import SwiftUI

/// A part's numbers in one small capsule — its width and height, its place, or all four — a faint line between
/// them, each typed over to set it: a whole number of points.
struct FrameNumbers: View {
    /// One value: its name, its number (nil: several parts, and not all have the same) and what typing one sets.
    typealias Value = (name: String, number: CGFloat?, set: (CGFloat) -> Void)

    /// What the numbers are of: with another part picked, what was being typed is still this one's.
    let part: AnyHashable
    let values: [Value]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(values.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle().fill(Color.white.opacity(0.14)).frame(width: 1, height: 14)
                }
                FrameNumber(part: part, value: values[index]).frame(maxWidth: .infinity)
            }
        }
        .frame(height: 26)
        .background(Color.white.opacity(0.06), in: .capsule)
        .overlay { Capsule().strokeBorder(SettingsPalette.cardStroke) }
    }

    /// `number` as its field shows it: nothing where the parts differ.
    static func shown(_ number: CGFloat?) -> String {
        number.map { Double($0.rounded()).formatted(.number.precision(.fractionLength(0)).grouping(.never)) } ?? ""
    }

    /// What `text`, typed over `number`, sets: a whole number of points; nil: no number, or the one it is.
    static func typed(_ text: String, over number: CGFloat?) -> CGFloat? {
        guard let new = try? Double(text, format: .number), new.isFinite, new.rounded() != number.map({ Double($0.rounded()) })
        else { return nil }
        return CGFloat(new.rounded())
    }
}

/// One of them. Typed over, and set on Return or on leaving it (a field bound to the number itself set it at every
/// digit: 120 made the part 1 and 12 points wide on the way). Only looked at, it is not set: a text would get a box.
private struct FrameNumber: View {
    let part: AnyHashable
    let value: FrameNumbers.Value

    /// What is being typed, and what for; nil: the number as it is, live.
    @State private var typing: (text: String, part: AnyHashable, value: FrameNumbers.Value)?
    @FocusState private var isEditing: Bool

    var body: some View {
        let shown = FrameNumbers.shown(value.number)
        HStack(spacing: 4) {
            Text(value.name).font(.caption.weight(.semibold)).foregroundStyle(SettingsPalette.secondary)
            TextField(value.name, text: Binding(get: { typing?.text ?? shown }, set: { new in
                if new != typing?.text ?? shown { typing = (new, part, value) }
            }), prompt: Text(verbatim: "–"))
            .textFieldStyle(.plain)
            .font(.callout)
            .monospacedDigit()
            .multilineTextAlignment(.leading)
            .frame(width: 32)
            .focused($isEditing)
            .onSubmit(commit)
            .onChange(of: isEditing) { _, editing in if !editing { commit() } }
            .onChange(of: part, commit)
            .onDisappear(perform: commit)
        }
        .help(help)
    }

    /// Sets what was typed, on the part it was typed for: another may be picked by now.
    private func commit() {
        guard let typing else { return }
        self.typing = nil
        let value = typing.part == part ? value : typing.value
        if let new = FrameNumbers.typed(typing.text, over: value.number) { value.set(new) }
    }

    private var help: String {
        guard value.number != nil else { return String(localized: "They differ. Type a number and press Return to give all of them the same") }
        return switch value.name {
        case "W": String(localized: "Width: type a number and press Return")
        case "H": String(localized: "Height: type a number and press Return")
        case "X": String(localized: "From the left: type a number and press Return")
        default: String(localized: "From the top: type a number and press Return")
        }
    }
}
