import SwiftUI

/// The shelf, the base of a row of files: the files dropped on the notch as pictures to drag out, with the tray, the
/// count ("3 items", "Drop files here") and, where there is something on it, AirDrop and Clear (`ShelfLayout`). The tray
/// or the count opens the shelf page.
///
/// The files are as large as there is room for (`ShelfGrid`): a few in a large widget are large and have their names
/// under them, a few in a low, wide one have them beside them. A picture (the gallery, the editor) shows as many sample
/// files as its size is made for, and reads nothing from the disk.
struct ShelfWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(\.shelfThumbnails) private var sharedThumbnails
    @State private var ownThumbnails = ThumbnailCache()

    /// A picture's files: what each is, and its name.
    static let samples = [("doc.richtext.fill", "Plan.pdf"), ("photo.fill", "Beach.jpg"), ("folder.fill", "Projects"), ("doc.text.fill", "Notes.txt"),
                          ("film.fill", "Clip.mov"), ("chart.pie.fill", "Costs.xlsx"), ("music.note", "Song.m4a"), ("archivebox.fill", "Fonts.zip"),
                          ("photo.fill", "Dog.png"), ("doc.richtext.fill", "Bill.pdf"), ("folder.fill", "Icons"), ("chart.bar.fill", "Sales.csv"),
                          ("doc.text.fill", "Letter.txt"), ("photo.fill", "Team.jpg"), ("film.fill", "Intro.mp4"), ("archivebox.fill", "Old.zip"),
                          ("doc.text.fill", "Trip.docx"), ("photo.fill", "Cover.png")]

    /// How many files may share its room (Customize's Settings).
    static let fileCounts = WidgetConfig.countRange

    /// How many share it: as many as set, else as many as the widget's size is made for.
    static func fileCount(_ widget: IslandWidget) -> Int {
        let room = WidgetRoom(outer: WidgetZoom.designSize(span: widget.frame.size), padding: WidgetMetrics.padding(for: widget))
        return fileCount(widget, in: room) ?? widget.config.count ?? sampleCount
    }

    /// nil where the widget shows no files.
    private static func fileCount(_ widget: IslandWidget, in room: WidgetRoom) -> Int? {
        ShelfLayout.layout(widget, room)[.previews].map { widget.config.count ?? ShelfGrid.count(in: $0.frame.size) }
    }

    /// The items a picture without files tells; with them, those in it.
    static let sampleCount = 3

    /// "3 items", or "Drop files here" on an empty shelf.
    nonisolated static func countText(_ count: Int) -> String {
        count == 0 ? String(localized: "Drop files here")
            : String(AttributedString(localized: "^[\(count) item](inflect: true)").characters)
    }

    /// The same shorter, where it does not fit.
    static func shorterTexts(_ count: Int) -> [String] {
        count == 0 ? [String(localized: "Drop files\nhere"), String(localized: "Drop files"), String(localized: "Drop")] : ["\(count)"]
    }

    var body: some View {
        let items = model.shelf.items
        let count = isPreview ? Self.fileCount(widget, in: room) ?? Self.sampleCount : items.count
        // Nothing to send or clear on an empty shelf: the words have the buttons' room.
        WidgetCanvas(widget: widget, room: count == 0 ? room.hiding([.shelfAirDrop, .shelfClear]) : room) { part in
            switch part.id {
            case .previews: files(part, items, isEmpty: count == 0)
            case .shelfTray:
                WidgetButton(part: part, symbol: count > 0 ? "tray.full.fill" : "tray", title: String(localized: "Open Shelf"), role: .symbol,
                             action: openShelf)
            case .shelfCount: countLabel(part, count)
            case .shelfAirDrop:
                WidgetButton(part: part, symbol: DrawnSymbol.airDropName, title: String(localized: "AirDrop")) { model.shelf.airDrop() }
            default:
                WidgetButton(part: part, symbol: "xmark", title: String(localized: "Clear")) { model.shelf.clear() }
            }
        }
        .animation(Motion.content, value: items.count)
    }

    /// The count, in the shortest wording that fits; a click opens the shelf.
    private func countLabel(_ part: PlacedPart, _ count: Int) -> some View {
        Button(action: openShelf) {
            WidgetText(part: part, text: Self.countText(count), shorter: Self.shorterTexts(count))
                .contentTransition(.opacity)
                // Its letters alone are a low target.
                .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
        .help("Open Shelf")
    }

    // MARK: The files

    /// The files, to drag out (their context menu has the Finder's verbs), laid out again in the size Customize gives
    /// them, not stretched; more than it holds scroll. An empty shelf's place for them; a picture's samples.
    @ViewBuilder private func files(_ part: PlacedPart, _ items: [ShelfItem], isEmpty: Bool) -> some View {
        // Concentric with the widget's corner the first file stands in.
        let radius = max(room.corners.topLeading - room.padding - part.slot.frame.minX, 6), size = part.frame.size
        if isEmpty {
            dropZone(part, radius: radius)
        } else if isPreview {
            let count = widget.config.count ?? ShelfGrid.count(in: part.slot.frame.size), samples = Self.samples.prefix(count)
            let grid = widget.drawsAsBefore ? .before(count, in: size) : ShelfGrid(count, in: size, names: samples.map(\.1))
            tiles(grid, Array(samples.indices), size: size) { index in
                let sample = Self.samples[index]
                RoundedRectangle(cornerRadius: min(radius, grid.side * 0.28), style: .continuous)
                    .fill(.white.opacity(0.1))
                    .overlay {
                        Image(systemName: sample.0)
                            .font(.system(size: grid.side * 0.4))
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: grid.side, height: grid.side)
            } name: { Self.samples[$0].1 }
        } else {
            let thumbnails = sharedThumbnails ?? ownThumbnails
            // As large as those there are can be, no smaller than so many as set, or as it shows at once, are.
            let count = widget.config.count ?? min(items.count, ShelfGrid.most(in: size))
            let grid = widget.drawsAsBefore ? .before(count, in: size) : ShelfGrid(count, in: size, names: items.map(\.displayName))
            ScrollView(.horizontal) {
                tiles(grid, items, size: size) { item in
                    FileTile(item: item, thumbnails: thumbnails, scale: grid.side / Metrics.Expanded.thumbnailSize, showsName: false)
                } name: { $0.displayName }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }

    /// `files` where `grid` puts them, in the middle of the height they have — in a narrow widget, as far from its top as from
    /// its sides — and of the width with their names under them, beside a column, one alone in a narrow room, or with nothing
    /// else in the widget; each keeps to its place as others come and go.
    private func tiles<File: Hashable, Tile: View>(_ grid: ShelfGrid, _ files: [File], size: CGSize, @ViewBuilder tile: @escaping (File) -> Tile,
                                                   name: @escaping (File) -> String) -> some View {
        let whole = grid.size(of: files.count), isBeside = grid.names == .beside
        let isAlone = !widget.shows(.shelfCount) && !widget.shows(.shelfActions) || grid.columns == 1 && grid.names == .none
        let isCentered = grid.names == .under || isAlone || ShelfLayout.arrangement(widget, room) == .column
        let isAtTop = room.width < 100 && widget.shows(.shelfCount)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(files.enumerated()), id: \.element) { index, file in
                let origin = grid.origin(of: index, count: files.count)
                let layout = isBeside ? AnyLayout(HStackLayout(spacing: ShelfGrid.nameGap + 1)) : AnyLayout(VStackLayout(spacing: ShelfGrid.nameGap))
                layout {
                    tile(file)
                    if grid.names != .none { FileName(name: name(file), grid: grid) }
                }
                .frame(width: grid.cell, height: grid.height, alignment: isBeside ? .leading : .top)
                .offset(x: origin.x, y: origin.y)
            }
        }
        .frame(width: max(whole.width, 1), height: whole.height, alignment: .topLeading)
        .frame(minWidth: size.width, minHeight: size.height,
               alignment: Alignment(horizontal: isCentered ? .center : .leading, vertical: isAtTop ? .top : .center))
    }

    /// Where files are dropped: an outline round the tray and the words, or, with neither, round an arrow.
    private func dropZone(_ part: PlacedPart, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: min(radius, part.frame.height / 2), style: .continuous)
            .strokeBorder(.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .overlay {
                if !widget.shows(.shelfCount) || widget.hasPlacedParts {
                    Image(systemName: "arrow.down")
                        .font(.system(size: min(part.frame.height * 0.36, 22), weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .transition(.opacity)
    }

    private func openShelf() {
        guard !isPreview, model.availablePages.contains(.shelf) else { return }
        model.island.show(.shelf)
    }
}

/// A file's name under its picture or beside it, all of it, or without its extension; its first letters, the last of them
/// fading out, where that is too long too.
private struct FileName: View {
    let name: String
    let grid: ShelfGrid

    var body: some View {
        let slot = grid.name, frame = CGRect(x: 0, y: 0, width: grid.nameWidth, height: LayoutKit.band(slot.size, lines: slot.lines))
        FadingText(part: PlacedPart(id: .previews, slot: .text(.previews, frame, slot), frame: frame), wording: ClipboardWording(file: name))
            // The files are one part, a picture, in Customize: a name is no text of its own there.
            .environment(\.isElementEditing, false)
            .accessibilityHidden(true)
    }
}
