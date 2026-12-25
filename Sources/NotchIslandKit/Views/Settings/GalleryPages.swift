import SwiftUI

nonisolated extension IslandWidgetKind {
    /// The sizes the gallery shows of a kind on `grid`, the smallest first: its own size, its smallest one, and those in
    /// between where a widget is arranged differently — a row, a square, wide, tall.
    func gallerySizes(on grid: BoardGrid) -> [GridSize] {
        let own = grid.defaultSize(for: self)
        let steps = ([(1, 1), (2, 1), (4, 1), (2, 2), (4, 2), (4, 3), (6, 3)] + (self == .lyrics ? [(3, 2), (2, 3)] : [])).map { GridSize(width: $0.0, height: $0.1) }
        // (One a cell longer than its own size, or shorter, shows nothing new.)
        let others = ([grid.minimum(for: self)] + steps).filter { size in
            grid.fits(size, self) && !(size.height == own.height && abs(size.width - own.width) <= 1)
        }
        var sizes: [GridSize] = []
        for size in [own] + others where !sizes.contains(size) { sizes.append(size) }
        return sizes.sorted { ($0.height, $0.width) < ($1.height, $1.width) }
    }
}

/// A gallery card's well: the widget at one size after another, swiped with two fingers, picked by the dots under it or
/// stepped through by the arrows at its sides — as large as it is added.
///
/// Each picture is a whole widget in a graph of its own (`WidgetPreview`): only the one shown is there, and under the pointer
/// the row it is scrolled in, with the two beside it. (All the gallery's rows at once took 17 MB more. Not a lazy row: that
/// builds what AppKit says is visible, and a scroll of the page is drawn before AppKit knows of it, `ScrollCoalescer`.)
struct GalleryPages: View {
    let kind: IslandWidgetKind
    let grid: BoardGrid
    let sizes: [GridSize]
    @Binding var shown: GridSize
    let isHovered: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The row is there; and it was before: the picture shown in its place, or in it, is no new one, and does not fade in.
    @State private var isLive = false
    @State private var hasLived = false
    /// The pictures built beside the one shown.
    @State private var beside: Set<GridSize> = []

    /// The well's height, and the picture's share of it: the dots have the rest.
    static let height: CGFloat = 90
    static let pictureHeight: CGFloat = 76
    static let picture = CGSize(width: 176, height: 60)

    private struct Near: Equatable {
        let size: GridSize
        let isHovered: Bool
    }

    private var index: Int { sizes.firstIndex(of: shown) ?? 0 }

    var body: some View {
        ZStack {
            if isLive { pages } else { picture(shown, fadeIn: hasLived ? nil : WidgetPreview.fadeIn) }
        }
        .frame(height: Self.pictureHeight)
        .frame(height: Self.height, alignment: .top)
        .overlay { if isHovered { arrows.transition(.opacity) } }
        .overlay(alignment: .bottom) { dots.padding(.bottom, 2) }
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .task(id: Near(size: shown, isHovered: isHovered)) {
            // Not under a pointer the page is only scrolled past; gone from it, kept for a moment.
            try? await Task.sleep(for: isHovered ? .milliseconds(isLive ? 0 : 80) : .seconds(4))
            guard !Task.isCancelled else { return }
            guard isHovered else { return isLive = false }
            (isLive, hasLived) = (true, true)
            let index = index
            beside.formIntersection([index - 1, index + 1].filter(sizes.indices.contains).map { sizes[$0] })
            for page in [index + 1, index - 1] where sizes.indices.contains(page) && !beside.contains(sizes[page]) {
                await GalleryPreviewQueue.turn()
                guard !Task.isCancelled else { return }
                beside.insert(sizes[page])
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Size")
        .accessibilityValue("\(shown.width) by \(shown.height)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
    }

    private func picture(_ size: GridSize, fadeIn: TimeInterval?) -> some View {
        WidgetPreview(kind: kind, grid: grid, cells: size, maxSize: Self.picture, fadeIn: fadeIn)
    }

    private var pages: some View {
        GeometryReader { well in
            PageRow(count: sizes.count, width: well.size.width, page: Binding { index } set: { shown = sizes[$0] }) { page in
                if page == index || beside.contains(sizes[page]) { picture(sizes[page], fadeIn: nil) }
            }
        }
    }

    private func step(_ by: Int) { show(min(max(index + by, 0), sizes.count - 1)) }

    private func show(_ page: Int) {
        guard sizes.indices.contains(page), sizes[page] != shown else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { shown = sizes[page] }
    }

    /// Between two dots, from middle to middle.
    private static let pitch: CGFloat = 12

    /// One for each size, the one shown bright; a click takes the nearest.
    private var dots: some View {
        ZStack {
            PageDots(count: sizes.count, pitch: Self.pitch).fill(.white.opacity(0.28))
            PageDots(count: sizes.count, pitch: Self.pitch, only: index).fill(.white.opacity(0.75))
        }
        .frame(width: CGFloat(sizes.count) * Self.pitch, height: 14)
        .contentShape(.rect)
        .onTapGesture { place in show(min(max(Int(place.x / Self.pitch), 0), sizes.count - 1)) }
    }

    /// Under the pointer: how large it is there, and to the size before and the one after.
    private var arrows: some View {
        HStack {
            if index > 0 { arrow("chevron.left", "Smaller Size", by: -1) }
            Spacer()
            if index < sizes.count - 1 { arrow("chevron.right", "Larger Size", by: 1) }
        }
        .padding(.horizontal, 5)
        .frame(height: Self.pictureHeight)
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topLeading) {
            Text("\(shown.width) × \(shown.height)")
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(SettingsPalette.secondary)
                .padding(8)
        }
    }

    private func arrow(_ symbol: String, _ title: LocalizedStringKey, by step: Int) -> some View {
        Button { self.step(step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 20, height: 20)
                .background(Color(white: 0.24).opacity(0.94), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(title)
    }
}

/// Pages side by side, each `width` wide, swiped one at a time: at `page`, which follows the fingers.
private struct PageRow<Page: View>: View {
    let count: Int
    let width: CGFloat
    @Binding var page: Int
    @ViewBuilder let content: (Int) -> Page

    @State private var position: ScrollPosition
    /// The fingers move it: which page is shown goes by where it is; else it goes to the one that was picked.
    @State private var isSwiped = false

    init(count: Int, width: CGFloat, page: Binding<Int>, @ViewBuilder content: @escaping (Int) -> Page) {
        (self.count, self.width, self.content) = (count, width, content)
        _page = page
        _position = State(initialValue: ScrollPosition(x: CGFloat(page.wrappedValue) * width))
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { page in ZStack { content(page) }.frame(width: width).frame(maxHeight: .infinity) }
            }
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.never)
        .scrollEdgeEffectHidden(true)
        .scrollPosition($position)
        .onScrollPhaseChange { _, phase in isSwiped = phase == .interacting || phase == .decelerating || phase == .tracking }
        .onScrollGeometryChange(for: Int.self) { min(max(Int(($0.contentOffset.x / max(width, 1)).rounded()), 0), count - 1) } action: { _, now in
            if isSwiped, now != page { page = now }
        }
        .onChange(of: page) { if !isSwiped { position.scrollTo(x: CGFloat(page) * width) } }
        .onChange(of: width) { position.scrollTo(x: CGFloat(page) * width) }
    }
}

/// A row of page dots, or the one of them that is shown.
private nonisolated struct PageDots: Shape {
    let count: Int
    let pitch: CGFloat
    var only: Int?

    func path(in rect: CGRect) -> Path {
        Path { path in
            for page in 0..<count where only == nil || only == page {
                path.addEllipse(in: CGRect(x: (CGFloat(page) + 0.5) * pitch - 2.5, y: rect.midY - 2.5, width: 5, height: 5))
            }
        }
    }
}
