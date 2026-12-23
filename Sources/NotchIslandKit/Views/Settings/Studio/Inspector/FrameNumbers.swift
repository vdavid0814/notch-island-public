import SwiftUI

/// A part's numbers in one small capsule — its width and height, its place, or all four — a faint line between
/// them, each typed over to set it: a whole number of points.
struct FrameNumbers: View {
    /// One value: its name, its number (nil: several parts, and not all have the same) and what typing one sets.
    typealias Value = (name: String, number: CGFloat?, set: (CGFloat) -> Void)

    let values: [Value]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(values.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle().fill(Color.white.opacity(0.14)).frame(width: 1, height: 14)
                }
                value(values[index]).frame(maxWidth: .infinity)
            }
        }
        .frame(height: 26)
        .background(Color.white.opacity(0.06), in: .capsule)
        .overlay { Capsule().strokeBorder(SettingsPalette.cardStroke) }
    }

    private func value(_ value: Value) -> some View {
        HStack(spacing: 4) {
            Text(value.name).font(.caption.weight(.semibold)).foregroundStyle(SettingsPalette.secondary)
            // Typed over, and set on Return or on leaving it: a whole number of points. Only looked at, it is not
            // set: a text would get a box.
            TextField(value.name, value: Binding(get: { value.number.map { Double($0.rounded()) } }, set: { new in
                guard let new, new.isFinite, new.rounded() != value.number.map({ Double($0.rounded()) }) else { return }
                value.set(CGFloat(new.rounded()))
            }), format: .number.precision(.fractionLength(0)).grouping(.never), prompt: Text(verbatim: "–"))
            .textFieldStyle(.plain)
            .font(.callout)
            .monospacedDigit()
            .multilineTextAlignment(.leading)
            .frame(width: 32)
        }
        .help(help(value))
    }

    private func help(_ value: Value) -> String {
        guard value.number != nil else { return String(localized: "They differ. Type a number and press Return to give all of them the same") }
        return switch value.name {
        case "W": String(localized: "Width: type a number and press Return")
        case "H": String(localized: "Height: type a number and press Return")
        case "X": String(localized: "From the left: type a number and press Return")
        default: String(localized: "From the top: type a number and press Return")
        }
    }
}
