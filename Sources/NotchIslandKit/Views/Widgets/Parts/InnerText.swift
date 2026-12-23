import SwiftUI

/// A text inside a drawing — a time under a playback line, a value in a ring, the unit beside a ruler's
/// marker: a `WidgetText` like every other text of a widget, fitted, boxed and styled the same, at the
/// place its drawing gives it (`PlacedPart.innerText`), from the drawing's top-leading corner. It takes no
/// room of the drawing, and no clicks from it.
struct InnerText: View {
    let part: PlacedPart
    let text: String
    /// The text in parts, some faded (`WidgetText.segments`).
    var segments: [LabelSegment]?
    /// Shorter wordings of it (`WidgetText.shorter`).
    var shorter: [String] = []
    /// The drawing's colour, for a text in it (`TextSlot.Tone.accent`).
    var tint: Color?
    /// false: set in the type of the part it is named after, but none of its own (a dial's word, a graph's
    /// captions): it is not picked, and goes with the rest of the drawing.
    var isPart = true

    var body: some View {
        let text = WidgetText(part: part, text: text, segments: segments, shorter: shorter, tint: tint)
            .offset(x: part.frame.minX, y: part.frame.minY)
            .frame(width: 0, height: 0, alignment: .topLeading)
            .allowsHitTesting(false)
        if isPart {
            text.innerPart(.text(part.id), seen: WidgetText.seen(part, text: WidgetText.shown(part, self.text, shorter: shorter).1))
        } else {
            text.besideInnerParts().environment(\.isElementEditing, false)
        }
    }
}

nonisolated extension PlacedPart {
    /// A drawing's text as a part of its own: in its slot, or in its box from Customize, `offset` from
    /// there. It shares the place with no other part, so letters set larger than the slot's own
    /// (`TextStyle.size`) get the room they need, from where the text stands — no wider than `widest` (the
    /// inside of a ring, which they shrink to).
    static func innerText(_ id: ElementID, _ frame: CGRect, _ slot: TextSlot, style: TextStyle?, offset: ElementOffset = .zero,
                          widest: CGFloat = .infinity) -> PlacedPart {
        let style = style ?? .plain
        let points = max(CGFloat(style.size ?? 0), slot.size)
        let room = style.box.map { CGSize(width: $0.width, height: $0.height) }
            ?? CGSize(width: min(frame.width * points / slot.size, max(widest, frame.width)),
                      height: max(frame.height, LayoutKit.band(points, lines: style.maxLines ?? slot.lines)))
        let place = WidgetPlacement.boxFrame(room, slot: frame, text: slot).offsetBy(dx: offset.x, dy: offset.y)
        return PlacedPart(id: id, slot: .text(id, frame, slot), frame: place, style: style, isInner: true)
    }
}

// MARK: Told to the panel under the editor

/// Where the parts inside a drawing are seen, in `space`.
struct InnerPartFramesKey: PreferenceKey {
    static let space = "innerParts"

    static var defaultValue: [InnerPart: CGRect] { [:] }

    static func reduce(value: inout [InnerPart: CGRect], nextValue: () -> [InnerPart: CGRect]) { value.merge(nextValue()) { $1 } }
}

/// What of a drawing is seen in the panel's picture of it: all of it, all but a part (the one being
/// dragged), or that part alone.
nonisolated enum InnerPartFilter: Equatable, Sendable {
    case all
    case hiding(InnerPart)
    case only(InnerPart)

    func shows(_ part: InnerPart) -> Bool {
        switch self {
        case .all: true
        case .hiding(let hidden): hidden != part
        case .only(let only): only == part
        }
    }

    /// What is no part of its own (a dial's fan, its thermometer) is drawn with the others.
    var showsTheRest: Bool { if case .only = self { false } else { true } }
}

extension EnvironmentValues {
    /// Set only in the panel's picture (`InnerPartsPanel`): a drawing's parts tell where they are and heed
    /// it. nil anywhere else: they do neither.
    @Entry var innerPartFilter: InnerPartFilter?
}

extension View {
    /// One of a drawing's inner parts. `seen`: from this view's corner, where that is not all of it.
    func innerPart(_ part: InnerPart, seen: @escaping @autoclosure () -> CGRect? = nil) -> some View { modifier(InnerPartReport(part: part, seen: seen)) }

    /// What is drawn with a line but is none of its parts: left out of a picture of one part alone.
    func besideInnerParts() -> some View { modifier(BesideInnerParts()) }
}

private struct InnerPartReport: ViewModifier {
    let part: InnerPart
    let seen: () -> CGRect?
    @Environment(\.innerPartFilter) private var filter

    func body(content: Content) -> some View {
        content
            .background(alignment: .topLeading) {
                // One part alone is a second picture of it: the whole one says where it is.
                if let filter, filter.showsTheRest {
                    let seen = seen()
                    GeometryReader { proxy in
                        Color.clear.preference(key: InnerPartFramesKey.self, value: [part: proxy.frame(in: .named(InnerPartFramesKey.space))])
                    }
                    .frame(width: seen?.width, height: seen?.height)
                    .offset(x: seen?.minX ?? 0, y: seen?.minY ?? 0)
                }
            }
            .opacity(filter?.shows(part) == false ? 0 : 1)
    }
}

private struct BesideInnerParts: ViewModifier {
    @Environment(\.innerPartFilter) private var filter

    func body(content: Content) -> some View { content.opacity(filter?.showsTheRest == false ? 0 : 1) }
}
