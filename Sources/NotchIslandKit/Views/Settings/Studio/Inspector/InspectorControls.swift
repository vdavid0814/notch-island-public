import SwiftUI

/// What Customize's panels are made of: each kind of setting looks and answers the same wherever it is.

/// A group of settings under its name, with a line on what it is where that is not plain; what is done with
/// all of it at once (its number copied, put back) in small buttons at the end of the name's line.
struct InspectorSection<Content: View, Actions: View>: View {
    let title: LocalizedStringKey
    var caption: LocalizedStringKey?
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    init(_ title: LocalizedStringKey, caption: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content,
         @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title
        self.caption = caption
        self.content = content()
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    // On the name's line, which is no taller for them.
                    actions.padding(.vertical, -6)
                }
                if let caption { InspectorCaption(caption) }
            }
            content
        }
    }
}

/// A small button at the end of a section's name (`InspectorSection`): its symbol, what it does in its tooltip.
struct InspectorAction: View {
    let title: LocalizedStringKey
    let symbol: String
    let help: LocalizedStringKey
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false

    init(_ title: LocalizedStringKey, _ symbol: String, help: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.help = help
        self.action = action
    }

    var body: some View {
        Button { withAnimation(.spring(duration: 0.4, bounce: 0.18)) { action() } } label: {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(isHovering && isEnabled ? AnyShapeStyle(.primary) : AnyShapeStyle(SettingsPalette.secondary))
                .opacity(isEnabled ? 1 : 0.35)
                .frame(width: 26, height: 26)
                .background(.white.opacity(isHovering && isEnabled ? 0.08 : 0), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(help)
        .accessibilityLabel(Text(title))
    }
}

/// Settings of one line each: every control's name before it, the controls one under the other.
struct InspectorRows<Content: View>: View {
    /// As wide as the names are given room.
    static var names: CGFloat { 72 }

    @ViewBuilder let content: Content

    var body: some View { content.environment(\.inspectorNames, Self.names) }
}

private extension EnvironmentValues {
    /// The room of the names before the controls (`InspectorRows`); nil: each as wide as it is, a bar's not shown.
    @Entry var inspectorNames: CGFloat?
}

/// A control's name before it.
private struct InspectorName: View {
    let title: LocalizedStringKey
    @Environment(\.inspectorNames) private var width

    var body: some View { Text(title).font(.callout).frame(width: width, alignment: .leading) }
}

/// A piece of the inspector that says how a part is drawn now, in a view of its own: the editor tells that at
/// every step of a drag, and only what shows it is gone over again, not the whole panel.
struct InspectorLive<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}

struct InspectorCaption: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsPalette.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A part inside the picked one, set from here on: its name, what it is, its Reset, and a line that marks
/// where it begins.
struct InspectorInnerHeader: View {
    let title: String
    var caption: LocalizedStringKey?
    let help: LocalizedStringKey
    /// nil while there is nothing to put back.
    let reset: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    if let caption { InspectorCaption(caption) }
                }
                Spacer(minLength: 0)
                InspectorReset(help: help, action: reset).controlSize(.small)
            }
            Capsule()
                .fill(Color.white.opacity(0.14))
                .frame(height: 1)
        }
    }
}

/// What a control does with what is picked in it, always the newest: the panel is gone over at every step of a
/// slider, and a control that shows the same as before is left as it is (`Equatable`), AppKit's bars and
/// switches measured again only where they changed.
@MainActor final class LatestAction<Value> {
    private var action: (Value) -> Void = { _ in }

    /// Called as the panel is gone over.
    func following(_ action: @escaping (Value) -> Void) -> LatestAction {
        self.action = action
        return self
    }

    func callAsFunction(_ value: Value) { action(value) }
}

/// The picked part's name, its symbol and what sort of part it is, with Reset (or Delete) at the end.
struct InspectorHeader<Icon: View, Action: View>: View {
    let title: String
    let sort: LocalizedStringKey
    @ViewBuilder let icon: Icon
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 10) {
            icon
                .foregroundStyle(SettingsPalette.secondary)
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.06), in: .rect(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline)
                Text(sort).font(.caption).foregroundStyle(SettingsPalette.secondary)
            }
            Spacer(minLength: 8)
            action
        }
    }
}

extension InspectorHeader where Icon == Image, Action == InspectorReset {
    /// `reset`: nil while there is nothing to put back.
    init(_ title: String, sort: LocalizedStringKey, symbol: String, reset: (() -> Void)?, help: LocalizedStringKey) {
        self.init(title: title, sort: sort, icon: { Image(systemName: symbol) }, action: { InspectorReset(help: help, action: reset) })
    }
}

/// Puts a look back as the widget has it of its own; gone while it is.
struct InspectorReset: View {
    let help: LocalizedStringKey
    let action: (() -> Void)?

    var body: some View {
        if let action {
            Button("Reset") { withAnimation(.spring(duration: 0.4, bounce: 0.18)) { action() } }
                .help(help)
        }
    }
}

/// One of a few choices, on the system's bar, made as wide as the panel (in `InspectorRows`, as what its name
/// leaves); each by its name, or by a symbol.
struct InspectorChoice<Value: Hashable>: View {
    let title: LocalizedStringKey
    let value: Value
    let values: [Value]
    var width: CGFloat = ElementInspector.innerWidth
    let name: (Value) -> String
    var symbol: ((Value) -> String)?
    let set: (Value) -> Void
    @State private var latest = LatestAction<Value>()
    @Environment(\.inspectorNames) private var names

    init(_ title: LocalizedStringKey, _ value: Value, of values: [Value], width: CGFloat = ElementInspector.innerWidth,
         name: @escaping (Value) -> String, symbol: ((Value) -> String)? = nil, set: @escaping (Value) -> Void) {
        self.title = title
        self.value = value
        self.values = values
        self.width = width
        self.name = name
        self.symbol = symbol
        self.set = set
    }

    var body: some View {
        HStack(spacing: Self.gap) {
            if names != nil { InspectorName(title: title) }
            Bar(title: title, value: value, values: values, width: width - (names.map { $0 + Self.gap } ?? 0), name: name, symbol: symbol,
                set: latest.following(set))
                .equatable()
        }
    }

    private static var gap: CGFloat { 10 }

    private struct Bar: View, Equatable {
        let title: LocalizedStringKey
        let value: Value
        let values: [Value]
        let width: CGFloat
        let name: (Value) -> String
        let symbol: ((Value) -> String)?
        let set: LatestAction<Value>

        nonisolated static func == (old: Bar, new: Bar) -> Bool {
            old.value == new.value && old.values == new.values && old.title == new.title && old.width == new.width
        }

        var body: some View {
            Picker(title, selection: Binding(get: { value }, set: { new in
                withAnimation(.spring(duration: 0.4, bounce: 0.18)) { set(new) }
            })) {
                ForEach(values, id: \.self) { value in
                    if let symbol {
                        Label(name(value), systemImage: symbol(value)).labelStyle(.iconOnly).tag(value)
                    } else {
                        Text(name(value)).tag(value)
                    }
                }
            }
            .choiceBar(width: width)
            .labelsHidden()
            .fixedSize()
        }
    }
}

/// A few choices in the system's menu, right after their name.
struct InspectorMenu<Value: Hashable>: View {
    let title: LocalizedStringKey
    /// All there is of its section: named as one.
    var isSection = false
    let value: Value
    let values: [Value]
    let name: (Value) -> String
    let set: (Value) -> Void

    var body: some View {
        HStack(spacing: 10) {
            if isSection { Text(title).font(.subheadline.weight(.semibold)) } else { InspectorName(title: title) }
            Picker(title, selection: Binding(get: { value }, set: set)) {
                ForEach(values, id: \.self) { Text(name($0)).tag($0) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
        }
    }
}

/// A row with its name and its switch right after it.
struct InspectorSwitch: View {
    let title: LocalizedStringKey
    let isOn: Bool
    let help: LocalizedStringKey
    let set: (Bool) -> Void
    @State private var latest = LatestAction<Bool>()

    init(_ title: LocalizedStringKey, isOn: Bool, help: LocalizedStringKey, set: @escaping (Bool) -> Void) {
        self.title = title
        self.isOn = isOn
        self.help = help
        self.set = set
    }

    var body: some View {
        Row(title: title, isOn: isOn, help: help, set: latest.following(set)).equatable()
    }

    private struct Row: View, Equatable {
        let title: LocalizedStringKey
        let isOn: Bool
        let help: LocalizedStringKey
        let set: LatestAction<Bool>

        nonisolated static func == (old: Row, new: Row) -> Bool { old.isOn == new.isOn && old.title == new.title && old.help == new.help }

        var body: some View {
            HStack(spacing: 10) {
                InspectorName(title: title)
                Toggle(title, isOn: Binding(get: { isOn }, set: { on in
                    withAnimation(.spring(duration: 0.35, bounce: 0.12)) { set(on) }
                }))
                .toggleStyle(.switch)
                .tint(Color.islandControlAccent)
                .labelsHidden()
                .controlSize(.small)
            }
            .help(help)
        }
    }
}

/// A number by a slider, written beside it: points, or a share.
struct InspectorSlider: View {
    let title: LocalizedStringKey
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let text: String
    /// The widest it comes to say: the slider keeps its length.
    let widest: String
    var showsTitle = true
    let set: (Double) -> Void

    /// In whole points.
    static func points(_ title: LocalizedStringKey, _ value: Double, in range: ClosedRange<Double>,
                       set: @escaping (Double) -> Void) -> InspectorSlider {
        InspectorSlider(title: title, value: value, range: range, step: 1, text: pointsText(value), widest: range.upperBound < 100 ? "88 pt" : "200 pt", set: set)
    }

    /// A size as it is kept once set: letters that fill their room at 56.75 points are 56 set by hand.
    static func pointsText(_ value: Double) -> String { "\(Int((value + 0.01).rounded(.down))) pt" }

    /// In hundredths, or as many as `step` says.
    static func share(_ title: LocalizedStringKey, _ value: Double, in range: ClosedRange<Double>, step: Double = 0.05, showsTitle: Bool = true,
                      set: @escaping (Double) -> Void) -> InspectorSlider {
        func percent(_ value: Double) -> String { value.formatted(.percent.precision(.fractionLength(0))) }
        return InspectorSlider(title: title, value: value, range: range, step: step, text: percent(value), widest: percent(max(range.upperBound, 1)),
                               showsTitle: showsTitle, set: set)
    }

    var body: some View {
        let shown = min(max(value, range.lowerBound), range.upperBound)
        HStack(spacing: 10) {
            if showsTitle { InspectorName(title: title) }
            StepSlider(Binding(get: { shown }, set: { new in
                let snapped = min(max((new / step).rounded() * step, range.lowerBound), range.upperBound)
                if abs(snapped - value) > step / 1000 { set(snapped) }
            }), in: range, step: step) { Text(title) }
            .labelsHidden()
            .tint(Color.islandAccent)
            ReservedWidthText(text, fitting: [widest])
                .foregroundStyle(SettingsPalette.secondary)
                .monospacedDigit()
        }
        // A slider follows the pointer: never eased to where it was put.
        .transaction { $0.animation = nil }
    }
}

/// A text's size: its slider, its number and Auto (`size` nil), on one row.
struct InspectorSize: View {
    let size: Double?
    /// The size it is drawn at, set or not.
    let now: Double
    let range: ClosedRange<Double>
    /// What Auto does, on hover.
    let auto: LocalizedStringKey
    let set: (Double?) -> Void

    init(size: Double?, now: Double, in range: ClosedRange<Double>, auto: LocalizedStringKey, set: @escaping (Double?) -> Void) {
        (self.size, self.now, self.range, self.auto, self.set) = (size, now, range, auto, set)
    }

    var body: some View {
        HStack(spacing: 8) {
            InspectorSlider.points("Size", size ?? now, in: range) { set($0) }
            Toggle("Auto", isOn: Binding(get: { size == nil }, set: { on in
                withAnimation(.spring(duration: 0.35, bounce: 0.12)) { set(on ? nil : min(max(now.rounded(.down), range.lowerBound), range.upperBound)) }
            }))
            .toggleStyle(.button)
            .controlSize(.small)
            .help(auto)
        }
    }
}
