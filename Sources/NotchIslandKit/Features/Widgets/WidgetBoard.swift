import CoreGraphics
import Foundation

// The expanded island's home page is a board of widgets the user arranges (Customize Island).
//
// Everything here is pure. A widget sits on whole cells of the board's grid (`BoardGrid`); a kind
// may be on it several times, each instance with its own id and look. A widget that no longer fits
// (a smaller grid, a board saved on a larger one) is parked, never dropped, and a widget of a kind
// this build does not know is kept as it was saved, for the build that does.

/// The arrangement of the home page.
nonisolated struct WidgetBoard: Sendable, Codable, Equatable {
    /// 1 and 2 were the widgets alone; 3 adds the grid, ids, parked and foreign widgets.
    static let version = 3

    private(set) var grid: BoardGrid
    private(set) var widgets: [IslandWidget]
    /// Widgets that did not fit, in the grid's cells as they would be: the editor's "Didn't fit" tray.
    private(set) var parked: [IslandWidget]
    /// Widgets this build cannot read (of kinds a newer one saved, or stored otherwise), verbatim: written back as they
    /// were read.
    private(set) var foreign: [JSONValue]

    /// Every widget that is free and valid goes on the board, the others are parked. An id met
    /// twice is re-derived for the later widget (`WidgetMigration.uniqueID`).
    init(widgets: [IslandWidget], grid: BoardGrid = .standard, parked: [IslandWidget] = [], foreign: [JSONValue] = []) {
        self.grid = grid
        self.widgets = []
        self.parked = []
        self.foreign = foreign
        var used = Set<WidgetID>()
        for var widget in widgets {
            widget.id = WidgetMigration.uniqueID(widget.id, used: &used)
            if isFree(widget.frame, for: widget.kind) {
                self.widgets.append(widget)
            } else {
                self.parked.append(widget)
            }
        }
        for var widget in parked {
            widget.id = WidgetMigration.uniqueID(widget.id, used: &used)
            self.parked.append(widget)
        }
    }

    /// Now Playing on the left; the time and Wi-Fi, the stopwatch and the volume on the right.
    static let standard = WidgetBoard(widgets: [
        IslandWidget(kind: .nowPlaying, frame: GridRect(column: 0, row: 0, width: 7, height: 3),
                     options: IslandWidgetKind.nowPlaying.defaultOptions),
        IslandWidget(kind: .dateTime, frame: GridRect(column: 7, row: 0, width: 3, height: 1),
                     options: IslandWidgetKind.dateTime.defaultOptions),
        IslandWidget(kind: .wifi, frame: GridRect(column: 10, row: 0, width: 2, height: 1),
                     options: IslandWidgetKind.wifi.defaultOptions),
        IslandWidget(kind: .stopwatch, frame: GridRect(column: 7, row: 1, width: 5, height: 1),
                     options: IslandWidgetKind.stopwatch.defaultOptions),
        IslandWidget(kind: .volume, frame: GridRect(column: 7, row: 2, width: 5, height: 1),
                     options: IslandWidgetKind.volume.defaultOptions),
    ])

    // MARK: Finding widgets

    /// A widget on the board (not a parked one).
    func widget(_ id: WidgetID) -> IslandWidget? { widgets.first { $0.id == id } }

    /// "The" widget of a kind, for what needs one (the timer page's units, a `widget/<kind>` link):
    /// the first on the board.
    func first(of kind: IslandWidgetKind) -> IslandWidget? { widgets.first { $0.kind == kind } }

    func instances(of kind: IslandWidgetKind) -> [IslandWidget] { widgets.filter { $0.kind == kind } }

    func contains(_ kind: IslandWidgetKind) -> Bool { widgets.contains { $0.kind == kind } }

    func contains(_ id: WidgetID) -> Bool { widgets.contains { $0.id == id } }

    // MARK: Room

    /// Inside the board, within the kind's size limits, and not over another widget (`excluding`
    /// the one being moved).
    func isFree(_ rect: GridRect, for kind: IslandWidgetKind, excluding id: WidgetID? = nil) -> Bool {
        isInBounds(rect) && grid.fits(rect.size, kind) && !widgets.contains { $0.id != id && $0.frame.intersects(rect) }
    }

    func isInBounds(_ rect: GridRect) -> Bool {
        rect.column >= 0 && rect.row >= 0 && rect.width >= 1 && rect.height >= 1
            && rect.maxColumn <= grid.columns && rect.maxRow <= grid.rows
    }

    func fits(_ size: GridSize, _ kind: IslandWidgetKind) -> Bool { grid.fits(size, kind) }

    /// The first free place, reading order, for a widget of `size` (nil: the kind's default one), or failing that for the
    /// size that fills the most of the room there is (`sizes`).
    func freeSlot(for kind: IslandWidgetKind, size: GridSize? = nil) -> GridRect? {
        for size in sizes(for: kind, likest: size ?? grid.defaultSize(for: kind)) {
            for row in 0...(grid.rows - size.height) {
                for column in 0...(grid.columns - size.width) {
                    let rect = GridRect(column: column, row: row, width: size.width, height: size.height)
                    if isFree(rect, for: kind) { return rect }
                }
            }
        }
        return nil
    }

    /// Where the kind fits at `size`, nearest to `anchor` (usually where it is now): the anchor's
    /// own corner when that is free, otherwise the free place closest to it, same row first.
    func placement(for kind: IslandWidgetKind, size: GridSize, near anchor: GridRect, excluding id: WidgetID? = nil) -> GridRect? {
        guard grid.fits(size, kind), size.width <= grid.columns, size.height <= grid.rows else { return nil }
        var best: (rect: GridRect, distance: Int)?
        for row in 0...(grid.rows - size.height) {
            for column in 0...(grid.columns - size.width) {
                let rect = GridRect(column: column, row: row, width: size.width, height: size.height)
                guard isFree(rect, for: kind, excluding: id) else { continue }
                let distance = abs(column - anchor.column) + 3 * abs(row - anchor.row)
                if best.map({ distance < $0.distance }) ?? true { best = (rect, distance) }
            }
        }
        return best?.rect
    }

    /// The nearest place to `anchor` at its size, or at the largest one like it that fits (`sizes`).
    func nearest(_ kind: IslandWidgetKind, to anchor: GridRect) -> GridRect? {
        for size in sizes(for: kind, likest: anchor.size) {
            if let rect = placement(for: kind, size: size, near: anchor) { return rect }
        }
        return nil
    }

    /// Where a widget of `kind` lands, let go at `rect` with the pointer over `cell`: there; where that is not free,
    /// as near it as it fits over that cell — at its size or, where the room round it is too little for that, at the
    /// one that fills it best (`sizes`). nil: the cell is taken, or too little is free there.
    func landing(of kind: IslandWidgetKind, at rect: GridRect, over cell: GridRect, excluding id: WidgetID? = nil) -> GridRect? {
        if isFree(rect, for: kind, excluding: id) { return rect }
        for size in sizes(for: kind, likest: rect.size) {
            var best: (rect: GridRect, distance: Int)?
            for row in max(cell.maxRow - size.height, 0)...max(min(cell.row, grid.rows - size.height), 0) {
                for column in max(cell.maxColumn - size.width, 0)...max(min(cell.column, grid.columns - size.width), 0) {
                    let place = GridRect(column: column, row: row, width: size.width, height: size.height)
                    guard isFree(place, for: kind, excluding: id) else { continue }
                    // By their middles (in half cells): a smaller one is where the larger was.
                    let distance = abs(2 * (column - rect.column) + size.width - rect.width) + abs(2 * (row - rect.row) + size.height - rect.height)
                    if best.map({ distance < $0.distance }) ?? true { best = (place, distance) }
                }
            }
            if let best { return best.rect }
        }
        return nil
    }

    /// The sizes to try for a widget meant to be `wanted` large, the best first: that size, then every other the kind may
    /// have that takes no more of the board, the largest first, of as large ones the nearest to its shape. So where only
    /// one side of it fits, the other makes up for that: a clock three cells long stands upright in a gap one cell wide.
    private func sizes(for kind: IslandWidgetKind, likest wanted: GridSize) -> [GridSize] {
        let lower = grid.minimum(for: kind), upper = grid.maximum(for: kind), most = wanted.width * wanted.height
        /// How far a size is from the wanted one: in area first, then in shape, a wide one before a tall one.
        func distance(_ size: GridSize) -> (area: Int, shape: Int, narrowness: Int) {
            (most - size.width * size.height, abs(size.width - wanted.width) + abs(size.height - wanted.height), -size.width)
        }
        return (lower.width...upper.width)
            .flatMap { width in (lower.height...upper.height).map { GridSize(width: width, height: $0) } }
            .filter { $0.width * $0.height <= most }
            .sorted { distance($0) < distance($1) }
    }

    // MARK: Changing it

    /// Adds a new instance of the kind where there is room; nil when nothing fits.
    @discardableResult
    mutating func add(_ kind: IslandWidgetKind) -> WidgetID? { add(kind, near: nil) }

    /// A new widget of `kind`: where `anchor` is (a widget dropped there, `landing`), or the free place nearest it,
    /// in another size if it must; without one, the first free place for `size` or its default one — or, where that is nowhere,
    /// for the size that fills the room there is: one cell where one is all there is. It takes the
    /// background most of the board's widgets have (`prevailingLook`), so it looks as they do.
    @discardableResult
    mutating func add(_ kind: IslandWidgetKind, size: GridSize? = nil, near anchor: GridRect?) -> WidgetID? {
        let rect = anchor.flatMap { nearest(kind, to: $0) } ?? freeSlot(for: kind, size: size)
        guard let rect else { return nil }
        var widget = IslandWidget(kind: kind, frame: rect, options: kind.defaultOptions, id: WidgetID())
        if let look = prevailingLook { look.apply(to: &widget) }
        widgets.append(widget)
        return widget.id
    }

    /// The background the most widgets on the board have (on a tie, the one of the widget added
    /// last); nil on an empty board.
    var prevailingLook: WidgetLook? {
        var counts: [WidgetLook: (count: Int, last: Int)] = [:]
        for (index, widget) in widgets.enumerated() {
            let look = WidgetLook(widget)
            counts[look] = ((counts[look]?.count ?? 0) + 1, index)
        }
        return counts.max { ($0.value.count, $0.value.last) < ($1.value.count, $1.value.last) }?.key
    }

    /// A copy with its own id and the same look, as near the original as there is room (smaller
    /// if it must); nil when nothing fits.
    @discardableResult
    mutating func duplicate(_ id: WidgetID) -> WidgetID? {
        guard var copy = widget(id), let rect = nearest(copy.kind, to: copy.frame) else { return nil }
        copy = copy.landed(on: rect)
        copy.id = WidgetID()
        widgets.append(copy)
        return copy.id
    }

    /// Takes the widget off the board, or out of the parked ones.
    mutating func remove(_ id: WidgetID) {
        widgets.removeAll { $0.id == id }
        parked.removeAll { $0.id == id }
    }

    /// Puts a parked widget back on the board: where it was when that is free, else as near as
    /// there is room, shrinking down to its minimum. False (still parked) when nothing is free.
    @discardableResult
    mutating func restore(_ id: WidgetID) -> Bool {
        guard let index = parked.firstIndex(where: { $0.id == id }) else { return false }
        var widget = parked[index]
        let size = GridSize(width: min(widget.frame.width, grid.columns), height: min(widget.frame.height, grid.rows))
        let anchor = GridRect(column: min(max(widget.frame.column, 0), grid.columns - size.width),
                              row: min(max(widget.frame.row, 0), grid.rows - size.height), width: size.width, height: size.height)
        guard let rect = isFree(anchor, for: widget.kind) ? anchor : nearest(widget.kind, to: anchor) else { return false }
        widget = widget.landed(on: rect)
        parked.remove(at: index)
        widgets.append(widget)
        return true
    }

    /// Moves or resizes; refused (false) when the new frame is not free. At a size it was arranged at before, a
    /// widget is as it was left there (`IslandWidget.landed`).
    @discardableResult
    mutating func setFrame(_ rect: GridRect, for id: WidgetID) -> Bool {
        guard let index = widgets.firstIndex(where: { $0.id == id }),
              isFree(rect, for: widgets[index].kind, excluding: id) else { return false }
        widgets[index] = widgets[index].landed(on: rect)
        return true
    }

    /// Changes a widget's look (its background, its elements); its id, kind and frame stay.
    mutating func update(_ id: WidgetID, _ change: (inout IslandWidget) -> Void) {
        guard let index = widgets.firstIndex(where: { $0.id == id }) else { return }
        var widget = widgets[index]
        change(&widget)
        widget.id = id
        widget.kind = widgets[index].kind
        widget.frame = widgets[index].frame
        let before = widgets[index]
        if widget.hasSongWords != before.hasSongWords, widget.arrangement == before.arrangement, widget.arrangements == before.arrangements,
           widget.otherArrangements == before.otherArrangements {
            // Only switched: laid out the other way, it is arranged as it was left in that one. (One put there whole is that.)
            let shows = widget.hasSongWords
            if shows { widget.options.remove(.lyrics) } else { widget.options.insert(.lyrics) }
            widget = widget.showingSongWords(shows)
            widget.sanitize()
        } else {
            widget.sanitize()
            widget.noteArrangedSize(from: before)
        }
        widgets[index] = widget
    }

    mutating func setOption(_ option: ElementID, _ on: Bool, for id: WidgetID) {
        update(id) { widget in
            if on { widget.options.insert(option) } else { widget.options.remove(option) }
        }
    }

    /// A new grid: every edge is scaled to it (`round(edge · new / old)`, so edges two widgets
    /// shared stay shared), each size is clamped to its kind's limits on the new grid, and
    /// collisions are resolved in reading order, each widget as near its scaled place as there is
    /// room, shrinking down to its minimum. What still does not fit is parked.
    mutating func setGrid(_ new: BoardGrid) {
        guard new != grid else { return }
        let old = grid
        grid = new
        func scaled(_ rect: GridRect, _ kind: IslandWidgetKind) -> GridRect {
            func edge(_ value: Int, _ from: Int, _ to: Int) -> Int { Int((Double(value * to) / Double(from)).rounded()) }
            let lower = new.minimum(for: kind), upper = new.maximum(for: kind)
            let column = edge(rect.column, old.columns, new.columns), row = edge(rect.row, old.rows, new.rows)
            let width = min(max(edge(rect.maxColumn, old.columns, new.columns) - column, lower.width), upper.width)
            let height = min(max(edge(rect.maxRow, old.rows, new.rows) - row, lower.height), upper.height)
            return GridRect(column: min(column, new.columns - width), row: min(row, new.rows - height), width: width, height: height)
        }
        let placedBefore = widgets
        widgets = []
        var landed: [WidgetID: GridRect] = [:]
        var left: [IslandWidget] = []
        for var widget in placedBefore.sorted(by: { ($0.frame.row, $0.frame.column) < ($1.frame.row, $1.frame.column) }) {
            widget.frame = scaled(widget.frame, widget.kind)
            if let rect = isFree(widget.frame, for: widget.kind) ? widget.frame : nearest(widget.kind, to: widget.frame) {
                widget.frame = rect
                landed[widget.id] = rect
                widgets.append(widget)
            } else {
                left.append(widget)
            }
        }
        // The board keeps its order (it is the drawing order), only the frames change.
        widgets = placedBefore.compactMap { widget in
            landed[widget.id].map { rect in
                // (As large as it was, in other cells: nothing set on it, it has no other size to know of.)
                guard widget.isUnarranged, widget.otherArrangements.isEmpty else { return widget.landed(on: rect) }
                var widget = widget
                widget.frame = rect
                return widget
            }
        }
        parked = parked.map { widget in
            var widget = widget
            widget.frame = scaled(widget.frame, widget.kind)
            return widget
        } + left
    }

    /// More or fewer cells, each widget on as many as before (Settings ▸ Widgets ▸ Size): columns
    /// come and go in pairs, one at each side, so everything stays where it is about the notch;
    /// rows at the bottom. A widget the smaller grid cuts through is moved in as near as there is
    /// room, shrinking down to its minimum; what still does not fit is parked.
    /// `leadingColumns`: how many of the columns added (taken away, if negative) are at the
    /// leading side — the side whose edge was dragged; nil: half at each side.
    mutating func setGridKeepingCells(_ new: BoardGrid, leadingColumns: Int? = nil) {
        guard new != grid else { return }
        let shift = leadingColumns ?? (new.columns - grid.columns) / 2
        grid = new
        let placedBefore = widgets
        widgets = []
        var landed: [WidgetID: GridRect] = [:]
        var left: [IslandWidget] = []
        // The ones still whole on the new grid first: they keep their places.
        let moved = placedBefore.map { widget in
            var widget = widget
            widget.frame.column += shift
            return widget
        }
        let order = moved.sorted { a, b in
            (isInBounds(a.frame) ? 0 : 1, a.frame.row, a.frame.column) < (isInBounds(b.frame) ? 0 : 1, b.frame.row, b.frame.column)
        }
        for var widget in order {
            let size = GridSize(width: min(widget.frame.width, new.columns), height: min(widget.frame.height, new.rows))
            let anchor = GridRect(column: min(max(widget.frame.column, 0), new.columns - size.width),
                                  row: min(max(widget.frame.row, 0), new.rows - size.height), width: size.width, height: size.height)
            if let rect = isFree(anchor, for: widget.kind) ? anchor : nearest(widget.kind, to: anchor) {
                widget.frame = rect
                landed[widget.id] = rect
                widgets.append(widget)
            } else {
                left.append(widget)
            }
        }
        // The board keeps its order (it is the drawing order), only the frames change.
        widgets = placedBefore.compactMap { widget in
            landed[widget.id].map { widget.landed(on: $0) }
        }
        parked = parked.map { widget in
            var widget = widget
            widget.frame.column += shift
            return widget
        } + left
    }

    // MARK: Coding

    private enum CodingKeys: String, CodingKey {
        case version, grid, widgets, parked, foreign
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.version, forKey: .version)
        try container.encode(grid, forKey: .grid)
        try container.encode(widgets, forKey: .widgets)
        try container.encode(parked, forKey: .parked)
        try container.encode(foreign, forKey: .foreign)
    }

    // Decoding keeps whatever it can: one widget at a time, so a bad one (a hand-edited or older
    // plist) never loses the board; a widget that is out of bounds or over another is parked; one
    // this build cannot read (of a kind it does not know, or stored otherwise) goes to `foreign`,
    // and one it has come to read since comes back from there, placed where there is room, else parked.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let grid = (try? container.decodeIfPresent(BoardGrid.self, forKey: .grid)).flatMap { $0 } ?? .standard
        typealias Entry = SavedEntry<IslandWidget>
        let placed = (try? container.decodeIfPresent([Entry].self, forKey: .widgets)).flatMap { $0 } ?? []
        let parked = (try? container.decodeIfPresent([Entry].self, forKey: .parked)).flatMap { $0 } ?? []
        let foreign = (try? container.decodeIfPresent([Entry].self, forKey: .foreign)).flatMap { $0 } ?? []
        func sanitized(_ entries: [Entry]) -> [IslandWidget] {
            entries.compactMap(\.entry).map { widget in
                var widget = widget
                widget.sanitize()
                return widget
            }
        }
        self.init(widgets: sanitized(placed + foreign), grid: grid, parked: sanitized(parked),
                  foreign: (foreign + placed + parked).compactMap(\.raw))
    }
}

/// Decodes a value, or nil where it cannot be decoded, so one bad element does not fail an array.
nonisolated struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// What a widget sits on, as one value: its background, the background's colour and its strength.
nonisolated struct WidgetLook: Hashable, Sendable {
    var background: WidgetBackground
    var color: IslandTheme.RGB?
    var opacity: Double?

    init(_ widget: IslandWidget) {
        background = widget.background
        color = widget.backgroundColor
        opacity = widget.backgroundOpacity
    }

    func apply(to widget: inout IslandWidget) {
        widget.background = background
        widget.backgroundColor = color
        widget.backgroundOpacity = opacity
    }
}
