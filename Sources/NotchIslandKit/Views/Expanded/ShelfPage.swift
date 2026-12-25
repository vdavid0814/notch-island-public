import CoreTransferable
import SwiftUI

/// Files dropped on the notch, waiting to be dragged somewhere else. The pointer over a file lights
/// it; a double click opens it; ⌘-click picks files (⇧-click a run of them) to drag out or act on
/// together. The menu has Quick Look, Copy, AirDrop, Combine PDFs and Move To Folder (`ShelfMenu`).
///
/// The row does not scroll under two fingers (they turn the panel's page, as everywhere on it) and
/// not at all while every file fits: once it is fuller than the panel, a small scroller rides on the
/// faint line under the files, dragged or clicked.
///
/// Space on a file shows it under the shelf (`ShelfPreview`), the panel growing for it; a click on
/// another file, or Space on it, shows that one instead; Space again, or Esc, closes it. The keys
/// are taken by `ShelfKeyTap` only while the pointer is on a file, or on the island with a preview
/// open. The menu's Quick Look is still the system's own window.
struct ShelfPage: View {
    let scale: CGFloat
    let thumbnails: ThumbnailCache

    @Environment(AppModel.self) private var model
    @Environment(\.panelHiding) private var panelHiding
    private var isPanelHidden: Bool { panelHiding?.isHidden == true }
    @State private var keyTap = ShelfKeyTap()
    @State private var selection: Set<ShelfItem.ID> = []
    /// Where a ⇧-click's run starts.
    @State private var anchor: ShelfItem.ID?
    /// The file under the pointer.
    @State private var hovered: ShelfItem.ID?
    /// Each file's place in the row (the plate included).
    @State private var tileFrames: [ShelfItem.ID: CGRect] = [:]
    /// How far the row is moved to the left; asked for, kept inside `maxOffset` where it is used
    /// (`.infinity` asks for the end).
    @State private var offset: CGFloat = 0
    @State private var rowWidth: CGFloat = 0
    @State private var viewportWidth: CGFloat = 0
    /// The pointer over the visible row (viewport coordinates).
    @State private var pointer: CGPoint?

    private var maxOffset: CGFloat { max(0, (rowWidth - viewportWidth).rounded(.up)) }
    private var shownOffset: CGFloat { min(max(0, offset), maxOffset) }

    /// Esc is the shelf's while a preview is shown and the pointer is on the open island.
    private var takesKeys: Bool {
        guard !isPanelHidden, model.island.page == .shelf, model.island.presentation.isExpanded else { return false }
        return model.shelf.preview != nil && model.island.isHovering
    }

    var body: some View {
        content
            .onAppear { keyTap.onKey = { pressed($0) } }
            .onDisappear { keyTap.stop() }
            .onChange(of: takesKeys, initial: true) { _, takes in keyTap.setWanted(takes) }
            .onChange(of: model.island.page) { _, page in
                if page != .shelf { model.shelf.preview = nil }
            }
            .onChange(of: isPanelHidden) { _, hidden in
                guard hidden else { return }
                // Picked, then left for another page: not still picked when next here, unseen until then.
                if model.island.page != .shelf { (selection, anchor) = ([], nil) }
                // Closed with a preview open: it goes once the island has closed, so the closing
                // island does not change size on the way.
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.6))
                    guard !(model.island.presentation.isExpanded && model.island.page == .shelf) else { return }
                    withoutAnimation { model.shelf.preview = nil }
                }
            }
    }

    @ViewBuilder private var content: some View {
        let items = model.shelf.items
        if items.isEmpty {
            IslandEmptyState(
                title: "Drop Files Here",
                systemImage: "tray.and.arrow.down",
                message: "Files, links, pictures and text you drop on the notch wait here until you drag them out."
            )
        } else {
            VStack(spacing: Metrics.Spacing.medium) {
                strip(items)
                    // In the gap between the files and the buttons, taking no room from either.
                    .overlay(alignment: .bottom) {
                        ShelfScroller(offset: shownOffset, maxOffset: maxOffset, rowWidth: rowWidth,
                                      viewportWidth: viewportWidth) { target, animated in
                            let clamped = min(max(0, target), maxOffset)
                            if animated {
                                withAnimation(Motion.content) { offset = clamped }
                            } else {
                                offset = clamped
                            }
                        }
                        .alignmentGuide(.bottom) { $0[VerticalAlignment.center] - Metrics.Spacing.medium / 2 }
                    }
                ShelfActions(items: items, selection: items.filter { selection.contains($0.id) },
                             closePreview: { showPreview(nil) })
                if let id = model.shelf.preview, let item = items.first(where: { $0.id == id }) {
                    ShelfPreview(item: item, cornerRadius: previewRadius)
                        .frame(height: model.layout.shelfPreviewHeight)
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                }
            }
            .onChange(of: items.map(\.id)) { old, ids in
                selection.formIntersection(ids)
                tileFrames = tileFrames.filter { ids.contains($0.key) }
                // New files arrive at the end: bring them into view.
                if ids.count > old.count { withAnimation(Motion.content) { offset = .infinity } }
                if let preview = model.shelf.preview, !ids.contains(preview) { showPreview(nil) }
            }
        }
    }

    /// The files in one row, moved by the scroller and cut off by the panel's own edges with a
    /// short fade on the side where more files wait.
    private func strip(_ items: [ShelfItem]) -> some View {
        HStack(alignment: .top, spacing: (Metrics.Spacing.large - 2 * Metrics.Spacing.xSmall) * scale) {
            ForEach(items) { item in
                FileTile(item: item, thumbnails: thumbnails, scale: scale,
                         isSelected: selection.contains(item.id) || model.shelf.preview == item.id,
                         isHovered: hovered == item.id,
                         dragsItself: false)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.rowSpace)) } action: { frame in
                        tileFrames[item.id] = frame
                        updateHovered()
                    }
                    .draggable(containerItemID: item.id)
                    // Beside the click, not before it: a click waited for a second one that might come, and
                    // its preview came late enough to be clicked again — which opened the file.
                    .onTapGesture { pick(item, in: items) }
                    .simultaneousGesture(TapGesture(count: 2).onEnded { model.shelf.open(item) })
                    .islandMenu { ShelfMenu.items(ids: menuIDs(for: item, in: model.shelf.items), model: model) }
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .coordinateSpace(.named(Self.rowSpace))
        .animation(Motion.content, value: items)
        .dragContainer(for: ShelfItem.self) { ids in
            // Flag the drag as ours so the drag monitor does not answer it with a drop banner.
            model.shelf.isDraggingOut = true
            return ids.compactMap { id in model.shelf.items.first { $0.id == id } }
        }
        .dragContainerSelection(items.map(\.id).filter { selection.contains($0) })
        .onDragSessionUpdated { session in
            switch session.phase {
            case .ended(let operation):
                model.shelf.isDraggingOut = false
                let dragged = session.draggedItemIDs(for: ShelfItem.ID.self)
                if operation != .cancel, operation != .forbidden, model.preferences.shelfClearing == .afterDrag {
                    model.shelf.forget(Set(dragged))
                    selection.subtract(dragged)
                }
            case .dataTransferCompleted:
                model.shelf.isDraggingOut = false
            default:
                break
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
        .offset(x: -shownOffset)
        // The panel's width, never the row's (min and ideal 0: a long row does not widen the page).
        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        .mask { edgeFade }
        // A click beside the files lets them go.
        .background { Color.clear.contentShape(.rect).onTapGesture { selection = [] } }
        .overlay {
            PointerFollower { point in
                pointer = point
                updateHovered()
            }
        }
        .onChange(of: shownOffset) { updateHovered() }
    }

    /// Opaque where files show whole; fading out over the last few points on a side with more files
    /// beyond it.
    private var edgeFade: some View {
        let fade = viewportWidth > 0 ? min(0.2, Metrics.Spacing.xLarge * scale / viewportWidth) : 0
        let before = shownOffset > 0.5, after = shownOffset < maxOffset - 0.5
        return LinearGradient(stops: [
            .init(color: before ? .clear : .black, location: 0),
            .init(color: .black, location: fade),
            .init(color: .black, location: 1 - fade),
            .init(color: after ? .clear : .black, location: 1),
        ], startPoint: .leading, endPoint: .trailing)
        .animation(.easeOut(duration: 0.2), value: before)
        .animation(.easeOut(duration: 0.2), value: after)
    }

    /// The file under the pointer, found in the row's own coordinates.
    private func updateHovered() {
        var found: ShelfItem.ID?
        if let pointer {
            let inRow = CGPoint(x: pointer.x + shownOffset, y: pointer.y)
            found = tileFrames.first { $0.value.contains(inRow) }?.key
        }
        if found != hovered { hovered = found }
    }

    nonisolated private static let rowSpace = "shelf.row"

    // MARK: Preview

    /// Concentric with the panel's bottom corners, the page's bottom inset in from them.
    private var previewRadius: CGFloat {
        max(8, model.layout.bottomRadius(for: model.island.presentation) - Metrics.Expanded.pageBottomInset)
    }

    /// Esc closes the preview.
    private func pressed(_ key: ShelfKeyTap.Key) {
        guard takesKeys, key == .escape else { return }
        showPreview(nil)
    }

    /// Opening and closing grow and shrink the panel (`IslandLayout.shelfPreview`); another file in
    /// an open preview only swaps the picture.
    private func showPreview(_ id: ShelfItem.ID?) {
        let shelf = model.shelf
        guard shelf.preview != id else { return }
        if (shelf.preview == nil) != (id == nil) {
            withAnimation(Self.previewAnimation) { shelf.preview = id }
        } else {
            shelf.preview = id
        }
    }

    private static let previewAnimation = Animation.spring(duration: 0.38, bounce: 0.12)

    /// A plain click lets picked files go and shows the file in the preview (opening it, or swapping
    /// the one shown; Dec 14, the user's word: a click, not Space); ⌘ adds a file or takes it out;
    /// ⇧ picks the run from the last one picked. (The plate follows the pointer, not a click.)
    private func pick(_ item: ShelfItem, in items: [ShelfItem]) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            if selection.remove(item.id) == nil { selection.insert(item.id) }
            anchor = item.id
        } else if flags.contains(.shift), let anchor, let from = items.firstIndex(where: { $0.id == anchor }),
                  let to = items.firstIndex(where: { $0.id == item.id }) {
            selection = Set(items[min(from, to)...max(from, to)].map(\.id))
        } else if flags.contains(.shift) {
            selection = [item.id]
            anchor = item.id
        } else {
            selection = []
            anchor = item.id
            showPreview(item.id)
        }
    }

    /// The menu acts on the picked files when it opens on one of them, else on that file alone.
    private func menuIDs(for item: ShelfItem, in items: [ShelfItem]) -> [ShelfItem.ID] {
        selection.contains(item.id) ? items.map(\.id).filter { selection.contains($0) } : [item.id]
    }
}

/// A shelf file goes out of the island as itself (Finder copies or moves it, an app opens it).
extension ShelfItem: Transferable {
    nonisolated static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.url)
    }
}

/// The tiles' menu, on one file or the picked ones (the island's own menu, `islandMenu`).
@MainActor private enum ShelfMenu {
    @IslandMenuBuilder static func items(ids: [ShelfItem.ID], model: AppModel) -> [IslandMenuItem] {
        let shelf = model.shelf
        let items = ids.compactMap { id in shelf.items.first { $0.id == id } }
        let urls = items.map(\.url)
        IslandMenuItem("Open", systemImage: "arrow.up.forward.app") { items.forEach(shelf.open) }
        if let first = items.first {
            IslandMenuItem("Quick Look", systemImage: "eye") { shelf.quickLook(first) }
            IslandMenuItem("Show in Finder", systemImage: "folder") { shelf.reveal(first) }
        }
        IslandMenuItem("Copy", systemImage: "doc.on.doc") { shelf.copy(ids) }
        IslandMenuItem("AirDrop", systemImage: "dot.radiowaves.up.forward") { shelf.airDrop(items) }
        IslandMenuItem.divider
        for tool in ShelfTools.tools(for: urls) where inMenu(tool) {
            IslandMenuItem(title(tool, count: items.count), systemImage: symbol(tool)) { run(tool, ids: ids, model: model) }
        }
        IslandMenuItem.divider
        IslandMenuItem(items.count > 1 ? String(localized: "Remove \(items.count) from Shelf") : String(localized: "Remove from Shelf"),
                       systemImage: "minus.circle", role: .destructive) {
            shelf.remove(Set(ids))
        }
    }

    /// Compress, Convert to JPEG, Convert to PNG and Make Half Size are left out of the menu (Dec 14,
    /// the user's word).
    private static func inMenu(_ tool: ShelfTool) -> Bool {
        switch tool {
        case .compress, .convert, .halveImages: false
        default: true
        }
    }

    private static func run(_ tool: ShelfTool, ids: [ShelfItem.ID], model: AppModel) {
        guard tool == .move else { return model.shelf.run(tool, on: ids) }
        // The folder, picked in the system's panel over the island.
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "Move Here")
        panel.level = .popUpMenu
        NSApp.activate()
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        model.shelf.run(.move, on: ids, destination: folder)
    }

    static func title(_ tool: ShelfTool, count: Int) -> String {
        switch tool {
        case .compress: count > 1 ? String(localized: "Compress \(count) Items") : String(localized: "Compress")
        case .convert(.png): String(localized: "Convert to PNG")
        case .convert(.jpeg): String(localized: "Convert to JPEG")
        case .halveImages: String(localized: "Make Half Size")
        case .mergePDFs: String(localized: "Combine PDFs")
        case .move: String(localized: "Move To Folder")
        }
    }

    static func symbol(_ tool: ShelfTool) -> String {
        switch tool {
        case .compress: "archivebox"
        case .convert: "photo.badge.arrow.down"
        case .halveImages: "arrow.down.right.and.arrow.up.left"
        case .mergePDFs: "doc.on.doc"
        case .move: "folder.badge.plus"
        }
    }
}

/// The faint line under the files (as wide as the row and the buttons, not the panel), and — once
/// the files no longer fit — a small scroller riding on it: its length is the share of the row in
/// view, it thickens under the pointer, drags the row along, and a click on the line glides the
/// row there.
private struct ShelfScroller: View {
    let offset: CGFloat
    let maxOffset: CGFloat
    let rowWidth: CGFloat
    let viewportWidth: CGFloat
    /// (target offset, animated)
    let scroll: (CGFloat, Bool) -> Void

    @Environment(\.displayScale) private var displayScale
    @State private var isPointerOver = false
    /// The offset when the drag began, and whether the press landed on the thumb.
    @State private var grab: (offset: CGFloat, onThumb: Bool)?

    private static let height: CGFloat = 12
    private static let minThumb: CGFloat = 36

    var body: some View {
        GeometryReader { geometry in
            let track = geometry.size.width
            let scrolls = maxOffset > 0 && rowWidth > 0
            let thumb = scrolls ? min(track, max(Self.minThumb, (track * viewportWidth / rowWidth).rounded())) : track
            let travel = max(1, track - thumb)
            let x = scrolls ? (travel * offset / maxOffset).rounded() : 0
            let isHot = isPointerOver || grab != nil
            ZStack(alignment: .leading) {
                // Far fainter than Spotlight's section line (Dec 14, the user's word): one pixel.
                Rectangle()
                    .fill(Color.white.opacity(0.07))
                    .frame(height: 1 / displayScale)
                if scrolls {
                    Capsule()
                        .fill(Color.white.opacity(isHot ? 0.42 : 0.24))
                        .frame(width: thumb, height: isHot ? 6 : 4)
                        .offset(x: x)
                        .transition(.opacity)
                }
            }
            .frame(width: track, height: geometry.size.height)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard scrolls else { return }
                        if grab == nil {
                            let start = drag.startLocation.x
                            if start >= x - 4, start <= x + thumb + 4 {
                                grab = (offset, true)
                            } else {
                                // On the line: the thumb's middle glides to the press.
                                let target = (start - thumb / 2) / travel * maxOffset
                                grab = (min(max(0, target), maxOffset), false)
                                scroll(target, true)
                                return
                            }
                        }
                        guard let grab, grab.onThumb || drag.translation.width != 0 else { return }
                        scroll(grab.offset + drag.translation.width / travel * maxOffset, false)
                    }
                    .onEnded { _ in grab = nil }
            )
            .allowsHitTesting(scrolls)
            .overlay {
                if scrolls {
                    PointerFollower(margin: 2) { point in
                        let over = point != nil
                        if over != isPointerOver { isPointerOver = over }
                    }
                }
            }
            .animation(.easeOut(duration: 0.15), value: isHot)
            .animation(Motion.content, value: scrolls)
        }
        // As wide as the row and the buttons under it: it lines up with the first and last plates,
        // the count and the last button.
        .frame(height: Self.height)
    }
}

/// Count on the leading side (or how many are picked; while a preview is open, the button that
/// closes it in its place); AirDrop, Share and Clear on the trailing side — for the picked files
/// when some are, else for all.
private struct ShelfActions: View {
    let items: [ShelfItem]
    let selection: [ShelfItem]
    let closePreview: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.controlSize) private var controlSize

    var body: some View {
        let targets = selection.isEmpty ? items : selection
        HStack(spacing: Metrics.Spacing.medium) {
            if model.shelf.preview != nil {
                Button(action: closePreview) {
                    Label("Close", systemImage: "chevron.up")
                }
                .help("Close the preview")
                .transition(Self.swap)
            } else {
                Group {
                    if selection.isEmpty {
                        Text("^[\(items.count) item](inflect: true)")
                    } else {
                        Text("\(selection.count) of \(items.count) selected")
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
                .transition(Self.swap)
            }
            if model.shelf.isWorking {
                ProgressView().controlSize(.mini)
            }
            Spacer(minLength: 0)
            Button {
                model.shelf.airDrop(targets)
            } label: {
                Label("AirDrop", systemImage: "dot.radiowaves.up.forward")
            }
            .help("Send with AirDrop")
            ShareLink(items: targets.map(\.url)) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .help("Share")
            Button(role: .destructive) {
                if selection.isEmpty { model.shelf.clear() } else { model.shelf.remove(Set(selection.map(\.id))) }
            } label: {
                Label(selection.isEmpty ? "Clear" : "Remove", systemImage: "xmark")
            }
            .help(selection.isEmpty ? "Remove everything from the shelf" : "Remove the selected files from the shelf")
        }
        .islandButton()
        // Secondary to the files: one control size down, like the home page's side column.
        .controlSize(Metrics.Control.smaller(controlSize))
        .animation(Motion.content, value: items.count)
        .animation(Motion.content, value: selection.count)
    }

    /// The count and the close button blur into each other, from the leading edge.
    private static var swap: some Transition { .blurReplace.combined(with: .scale(0.85, anchor: .leading)) }
}
