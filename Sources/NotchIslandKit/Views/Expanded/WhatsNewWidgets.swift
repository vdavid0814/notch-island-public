import SwiftUI

/// 0.9.5's tiles: the widgets themselves, as the island draws them, with the gallery's made-up content
/// (`isWidgetSample`) — nothing of what is on this Mac. Each scene is drawn at the widgets' own size and
/// scaled into its tile; with Reduce Motion, or while the page is hidden, it stands at its fullest.
struct WidgetPictureView: View {
    let picture: ReleaseNotes.Highlight.WidgetPicture

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelHiding) private var panelHiding
    private var hidden: Bool { panelHiding?.isHidden == true }

    var body: some View {
        let animate = !reduceMotion && !hidden
        Group {
            switch picture {
            case .sizes: SizesDemo(animate: animate)
            case .gallery: GalleryDemo(animate: animate)
            case .titles: TitlesDemo(animate: animate)
            case .textSize: TextSizeDemo()
            case .kept: KeptPicture()
            case .layouts: LayoutsDemo(animate: animate)
            case .labels: LabelsPicture()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.controlActiveState, .key)
        // The slider alone is there to be tried.
        .allowsHitTesting(picture == .textSize)
        .accessibilityHidden(picture != .textSize)
    }
}

/// A widget at `widget.frame`'s size on the standard island, on its dark plate.
private struct DemoWidget: View {
    let widget: IslandWidget

    init(_ widget: IslandWidget) { self.widget = widget }

    init(_ kind: IslandWidgetKind, _ width: Int, _ height: Int, adding: Set<ElementID> = []) {
        widget = Self.widget(kind, width, height, adding: adding)
    }

    static func widget(_ kind: IslandWidgetKind, _ width: Int, _ height: Int, adding: Set<ElementID> = []) -> IslandWidget {
        IslandWidget(kind: kind, frame: GridRect(column: 0, row: 0, width: width, height: height),
                     options: kind.defaultOptions.union(adding))
    }

    /// A cell and the gap after it.
    static let pitch: CGFloat = 46
    static let gap: CGFloat = 8

    static func size(_ width: Int, _ height: Int) -> CGSize {
        CGSize(width: CGFloat(width) * pitch - gap, height: CGFloat(height) * pitch - gap)
    }

    var body: some View {
        let size = Self.size(widget.frame.width, widget.frame.height)
        IslandWidgetView(widget: widget, size: size)
            .environment(\.isWidgetPreview, true)
            .environment(\.isWidgetSample, true)
            .environment(\.widgetsOnCenterGlass, false)
            .environment(\.widgetDate, Self.date)
            .modifier(GalleryPreviewStyle())
            .background(.black.opacity(0.5), in: .rect(cornerRadius: 19, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(.white.opacity(0.16)) }
            .frame(width: size.width, height: size.height)
    }

    /// 9:41 on the day the version came.
    static let date = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 9, minute: 41)) ?? .now
}

private extension View {
    /// A scene drawn `canvas` large, as large as its tile lets it be. Never at nothing: a tile has no room for a moment as
    /// the page comes and goes, and AppKit ends the app over a scroll view (the gallery's) scaled to zero.
    func scaled(_ canvas: CGSize, most: CGFloat = 1.4) -> some View {
        GeometryReader { proxy in
            frame(width: canvas.width, height: canvas.height)
                .scaleEffect(max(0.01, min(most, proxy.size.width / canvas.width, proxy.size.height / canvas.height)))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// Runs `step` after each of `holds`, over and over, while `animate`.
    func looping(_ animate: Bool, holds: [Double], reset: @escaping () -> Void, step: @escaping (Int) -> Void) -> some View {
        task(id: animate) {
            guard animate else { return reset() }
            var index = 0
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(holds[index])) } catch { return }
                index = (index + 1) % holds.count
                step(index)
            }
        }
    }
}

/// One widget dragged through its sizes by its corner: bars, then rings, then its graph too.
private struct SizesDemo: View {
    let animate: Bool
    private static let sizes = [GridSize(width: 6, height: 3), GridSize(width: 2, height: 1), GridSize(width: 3, height: 2)]
    @State private var index = 0

    var body: some View {
        let cells = Self.sizes[index], whole = DemoWidget.size(6, 3), size = DemoWidget.size(cells.width, cells.height)
        ZStack(alignment: .topLeading) {
            // The board's cells, free where the widget is not.
            VStack(spacing: DemoWidget.gap) {
                ForEach(0..<3, id: \.self) { _ in
                    HStack(spacing: DemoWidget.gap) {
                        ForEach(0..<6, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.white.opacity(0.07))
                                .frame(width: DemoWidget.pitch - DemoWidget.gap, height: DemoWidget.pitch - DemoWidget.gap)
                        }
                    }
                }
            }
            DemoWidget(.systemStats, cells.width, cells.height)
                .id(index)
                .transition(.opacity)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .clipShape(.rect(cornerRadius: 19, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(Color.islandAccent, lineWidth: 1.5) }
                .overlay(alignment: .bottomTrailing) { HandleDot().offset(x: 9, y: 9) }
                .shadow(color: .blue.opacity(0.55), radius: 13)
        }
        .frame(width: whole.width, height: whole.height, alignment: .topLeading)
        .scaled(CGSize(width: whole.width + 14, height: whole.height + 14))
        .looping(animate, holds: [3.4, 1.7, 1.9]) { index = 0 } step: { next in
            withAnimation(.spring(duration: 0.5, bounce: 0.12)) { index = next }
        }
    }
}

/// A card of the gallery, its picture turned from size to size (`GalleryPages`, the gallery's own).
private struct GalleryDemo: View {
    let animate: Bool
    private static let kind = IslandWidgetKind.analogClock
    private static let sizes = kind.gallerySizes(on: .standard)
    @State private var shown = GridSize(width: 3, height: 2)

    var body: some View {
        VStack(spacing: 9) {
            GalleryPages(kind: Self.kind, grid: .standard, sizes: Self.sizes, shown: $shown, isHovered: true)
                .environment(\.sharesWidgetPictures, true)
                .environment(\.widgetDate, DemoWidget.date)
                .background(.black.opacity(0.42), in: .rect(cornerRadius: 11, style: .continuous))
                .clipShape(.rect(cornerRadius: 11, style: .continuous))
            HStack(spacing: 7) {
                WidgetIcon(kind: Self.kind, side: 22)
                Text(Self.kind.title).font(.system(size: 12.5, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Button("Add", systemImage: "plus") {}
                    .buttonStyle(.glass).buttonBorderShape(.capsule).controlSize(.small).fixedSize()
            }
        }
        .foregroundStyle(.white)
        .padding(9)
        .background(.white.opacity(0.1), in: .rect(cornerRadius: 19, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(.white.opacity(0.13)) }
        .shadow(color: .cyan.opacity(0.4), radius: 13)
        .scaled(CGSize(width: 194, height: 139))
        .looping(animate, holds: Self.sizes.map { _ in 1.9 }) { shown = GridSize(width: 3, height: 2) } step: { _ in
            let now = Self.sizes.firstIndex(of: shown) ?? 0
            withAnimation(.smooth(duration: 0.35)) { shown = Self.sizes[(now + 1) % Self.sizes.count] }
        }
    }
}

/// Now Playing with a short song and a long one: the letters fit the song.
private struct TitlesDemo: View {
    let animate: Bool
    private static let songs = [
        NowPlayingItem(title: "Every Little Light on the Island Shines Tonight", artist: "The Notches & the Menu Bar Orchestra", album: "",
                       duration: 214, artworkData: nil, bundleIdentifier: nil),
        SampleSong.item,
    ]
    @State private var index = 0

    var body: some View {
        DemoWidget(.nowPlaying, 4, 3)
            .environment(\.widgetSampleSong, Self.songs[index])
            .id(index)
            .transition(.opacity)
            .shadow(color: .pink.opacity(0.5), radius: 14)
            .scaled(DemoWidget.size(4, 3))
            .looping(animate, holds: [4.2, 2.2]) { index = 0 } step: { next in withAnimation(.easeInOut(duration: 0.35)) { index = next } }
    }
}

/// The time on Date & Time, as large as the slider under it says: Customize's Size.
struct TextSizeDemo: View {
    @State private var size = 44.0
    static let sizes = 16.0...56

    var body: some View {
        VStack(spacing: 8) {
            DemoWidget(Self.widget(size)).shadow(color: .purple.opacity(0.5), radius: 12)
            HStack(spacing: 8) {
                Text("Size")
                StepSlider($size, in: Self.sizes, step: 1) { Text("Preview text size") }.tint(.islandAccent)
                Text(verbatim: "\(Int(size)) pt").monospacedDigit().frame(width: 34, alignment: .trailing)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
        }
        .frame(width: DemoWidget.size(4, 2).width)
        .scaled(CGSize(width: 176, height: 116))
    }

    static func widget(_ size: Double) -> IslandWidget {
        var widget = DemoWidget.widget(.dateTime, 4, 2)
        // Set at this size, as Customize notes it: a text size counts only where it was set.
        widget.designSize = widget.frame.size
        widget.textStyles[.readout, default: TextStyle()].size = size
        return widget
    }
}

/// The Timer as someone arranged it at two sizes, each its own: Start on the right, the time in their colour.
private struct KeptPicture: View {
    var body: some View {
        VStack(spacing: 7) {
            DemoWidget(Self.large)
            HStack(spacing: 8) {
                label("5 × 2")
                Image(systemName: "arrow.up.arrow.down").font(.system(size: 13, weight: .bold)).foregroundStyle(.white.opacity(0.8))
                label("3 × 1")
            }
            DemoWidget(Self.small)
        }
        .shadow(color: .mint.opacity(0.4), radius: 12)
        .scaled(CGSize(width: 222, height: 160))
    }

    private func label(_ size: String) -> some View {
        Text(verbatim: size).font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundStyle(.white.opacity(0.75))
    }

    private static let large = arranged(5, 2), small = arranged(3, 1)

    /// Turned round in Customize's own steps (`EditedParts`).
    private static func arranged(_ width: Int, _ height: Int) -> IslandWidget {
        var widget = DemoWidget.widget(.timer, width, height)
        let mint = TextStyle.TextColor.custom(IslandTheme.RGB(red: 0.35, green: 0.93, blue: 0.78))
        widget.textStyles[.readout, default: TextStyle()].color = mint
        let room = IslandWidgetView.room(widget, size: DemoWidget.size(width, height), board: nil)
        let shown = WidgetPlacement.parts(of: widget, in: room).reduce(into: [ElementID: ShownPart]()) { shown, part in
            if part.id == .readout {
                shown[part.id] = .text("5:00", part: part.told, points: WidgetText.fitted(part, text: "5:00").points)
            } else if part.button != nil {
                shown[part.id] = .button(symbol: "play.fill", part: part.told, icon: CGRect(origin: .zero, size: part.frame.size))
            }
        }
        return EditedParts(widget, room: room, shown: shown).aligning([.timerActions], to: .right).aligning([.readout], to: .left).widget
    }
}

/// Other widgets in their new layouts, two at a time.
private struct LayoutsDemo: View {
    let animate: Bool
    private static let pairs: [[IslandWidgetKind]] = [[.battery, .diskSpace], [.monthCalendar, .worldClock]]
    @State private var index = 0

    var body: some View {
        HStack(spacing: DemoWidget.gap) {
            ForEach(Self.pairs[index], id: \.self) { DemoWidget($0, 3, 2) }
        }
        .id(index)
        .transition(.opacity)
        .shadow(color: .teal.opacity(0.45), radius: 12)
        .scaled(CGSize(width: 268, height: 84))
        .looping(animate, holds: [3.1, 3.1]) { index = 0 } step: { next in withAnimation(.easeInOut(duration: 0.4)) { index = next } }
    }
}

/// System's graph alone on a small widget, every line's name under it.
private struct LabelsPicture: View {
    private static let widget: IslandWidget = {
        var widget = DemoWidget.widget(.systemStats, 4, 2, adding: [.gpuLoad, .statsGraph])
        widget.options.remove(.statsValues)
        return widget
    }()

    var body: some View {
        DemoWidget(Self.widget)
            .shadow(color: .green.opacity(0.4), radius: 12)
            .scaled(DemoWidget.size(4, 2))
    }
}
