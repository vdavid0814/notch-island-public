import CoreTransferable
import SwiftUI

/// Files dropped on the notch, waiting to be dragged somewhere else. A click picks a file (⌘-click
/// adds one, ⇧-click a run of them), a double click opens it; the picked files drag out together, and
/// the menu has Quick Look, Copy, AirDrop and the quick actions (`ShelfTool`).
struct ShelfPage: View {
    let scale: CGFloat
    let thumbnails: ThumbnailCache

    @Environment(AppModel.self) private var model
    @State private var selection: Set<ShelfItem.ID> = []
    /// Where a ⇧-click's run starts.
    @State private var anchor: ShelfItem.ID?

    var body: some View {
        let items = model.shelf.items
        if items.isEmpty {
            IslandEmptyState(
                title: "Drop Files Here",
                systemImage: "tray.and.arrow.down",
                message: "Files, links, pictures and text you drop on the notch wait here until you drag them out."
            )
        } else {
            VStack(spacing: Metrics.Spacing.medium) {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: (Metrics.Spacing.large - 2 * Metrics.Spacing.xSmall) * scale) {
                        ForEach(items) { item in
                            FileTile(item: item, thumbnails: thumbnails, scale: scale,
                                     isSelected: selection.contains(item.id), dragsItself: false)
                                .draggable(containerItemID: item.id)
                                .onTapGesture(count: 2) { model.shelf.open(item) }
                                .onTapGesture { pick(item, in: items) }
                                .islandMenu { ShelfMenu.items(ids: menuIDs(for: item, in: model.shelf.items), model: model) }
                                .transition(.scale(scale: 0.8).combined(with: .opacity))
                        }
                    }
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
                                model.shelf.remove(Set(dragged))
                                selection.subtract(dragged)
                            }
                        case .dataTransferCompleted:
                            model.shelf.isDraggingOut = false
                        default:
                            break
                        }
                    }
                }
                .scrollIndicators(.never)
                .frame(maxHeight: .infinity)
                // A click beside the files lets them go.
                .background { Color.clear.contentShape(.rect).onTapGesture { selection = [] } }

                ShelfActions(items: items, selection: items.filter { selection.contains($0.id) })
            }
            .onChange(of: items.map(\.id)) { _, ids in selection.formIntersection(ids) }
        }
    }

    /// A click picks the file alone (again: lets it go); ⌘ adds or takes it out; ⇧ picks the run
    /// from the last one picked.
    private func pick(_ item: ShelfItem, in items: [ShelfItem]) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            if selection.remove(item.id) == nil { selection.insert(item.id) }
            anchor = item.id
        } else if flags.contains(.shift), let anchor, let from = items.firstIndex(where: { $0.id == anchor }),
                  let to = items.firstIndex(where: { $0.id == item.id }) {
            selection = Set(items[min(from, to)...max(from, to)].map(\.id))
        } else {
            selection = selection == [item.id] ? [] : [item.id]
            anchor = item.id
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
        for tool in ShelfTools.tools(for: urls) {
            IslandMenuItem(title(tool, count: items.count), systemImage: symbol(tool)) { run(tool, ids: ids, model: model) }
        }
        IslandMenuItem.divider
        IslandMenuItem(items.count > 1 ? String(localized: "Remove \(items.count) from Shelf") : String(localized: "Remove from Shelf"),
                       systemImage: "minus.circle", role: .destructive) {
            shelf.remove(Set(ids))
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

/// Count on the leading side (or how many are picked); AirDrop, Share and Clear on the trailing
/// side — for the picked files when some are, else for all.
private struct ShelfActions: View {
    let items: [ShelfItem]
    let selection: [ShelfItem]

    @Environment(AppModel.self) private var model
    @Environment(\.controlSize) private var controlSize

    var body: some View {
        let targets = selection.isEmpty ? items : selection
        HStack(spacing: Metrics.Spacing.medium) {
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
}
