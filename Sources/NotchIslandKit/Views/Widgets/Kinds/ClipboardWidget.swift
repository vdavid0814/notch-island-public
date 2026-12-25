import SwiftUI

/// The last things copied, a line each and in a wide widget in columns (`ClipboardLayout`), as many as the
/// widget is set to (`WidgetConfig.count`) or has room for; a click on a line copies it again. It reads what
/// Spotlight's Clipboard keeps (Settings ▸ Spotlight) and watches nothing of its own.
///
/// Each line is two parts in Customize: the copy's text and its symbol, which says what was copied (a
/// link, a picture, files) and is a tick while it was just copied again.
struct ClipboardWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(\.isWidgetPreview) private var isPreview
    @Environment(AppModel.self) private var model

    /// As many as the largest widget lists (`ClipboardLayout.rows`).
    static let samples: [ClipboardItem] = {
        func copy(_ text: String, _ kind: ClipboardItem.Kind = .text) -> ClipboardItem { ClipboardItem(text: text, copied: .distantPast, kind: kind) }
        return [copy("Meeting at 3"), copy("www.apple.com"), copy("#5B8CFF"), copy("Thank you!"), copy("408 555 0123"),
                copy("jo@example.com"), copy("1 Infinite Loop"), copy("Image 1200 × 800", .image), copy("Milk and bread"), copy("#FF9F0A"),
                copy("Flight BA 865"), copy("Plan.pdf", .files), copy("www.icloud.com"), copy("Room 4, floor 2"), copy("See you soon")]
    }()

    /// How many it lists: as many as set, or as many as its size holds.
    static func count(_ widget: IslandWidget) -> Int { ClipboardLayout.count(widget) }

    /// The `row`th copy (from 1), or a sample where there is none (a picture, the editor).
    static func item(row: Int, items: [ClipboardItem]) -> ClipboardItem {
        items.indices.contains(row - 1) ? items[row - 1] : samples[(row - 1) % samples.count]
    }

    /// What was copied, as a symbol.
    static func symbol(_ item: ClipboardItem) -> String {
        switch item.kind {
        case .image: "photo"
        case .files: (item.files?.count ?? 0) > 1 ? "doc.on.doc" : "doc"
        case .text:
            switch item.smart {
            case .link?: "link"
            case .email?: "envelope"
            case .phone?: "phone"
            case .address?: "mappin.and.ellipse"
            case .color?: "circle.fill"
            case nil: "text.alignleft"
            }
        }
    }

    var body: some View {
        // Looked at again as it shows (`itemsForList`): nobody at the Mac, the pasteboard is looked
        // at only every thirty seconds.
        let items = isPreview ? [] : model.clipboard.itemsForList()
        if !isPreview, items.isEmpty {
            WidgetCanvas(widget: widget, room: room) { _ in EmptyView() }
                .overlay { ClipboardEmpty(room: room, isOn: model.preferences.siri.showsClipboard) }
        } else {
            ClipboardLines(widget: widget, room: room, items: items, isPicture: isPreview) { item in
                model.clipboard.place(item)
                model.haptics.play(.tick)
            }
        }
    }
}

/// The lines: `items`, newest first, or in a picture the samples.
struct ClipboardLines: View {
    let widget: IslandWidget
    let room: WidgetRoom
    let items: [ClipboardItem]
    var isPicture = false
    let place: (ClipboardItem) -> Void

    @State private var copied: UUID?

    var body: some View {
        let room = told
        ZStack(alignment: .topLeading) {
            if !isPicture { clicks(room) }
            WidgetCanvas(widget: widget, room: room) { part in
                // In a picture every line is there (to be set); else as many as there are copies.
                if let row = part.id.clipRow, isPicture || row <= items.count {
                    line(part, ClipboardWidget.item(row: row, items: items))
                }
            }
        }
        // The lines' clicks reach over the padding round it.
        .frame(width: room.width, height: room.height, alignment: .topLeading)
    }

    /// The room, told how many copies there are, and how large each is in its place where it is read whole: the list is set by
    /// those (`ClipboardLayout`).
    private var told: WidgetRoom {
        var told = isPicture ? room : room.hiding(Set(ClipboardLayout.rows.dropFirst(items.count).map { .clipText($0) }))
        for slot in ClipboardLayout.layout(widget, told).slots {
            // (However it is set in Customize: what is done to one line moves no other.)
            guard let row = slot.id.clipRow, var text = slot.text, text.overflow == .truncate, isPicture || row <= items.count else { continue }
            text.size = ClipboardLayout.mostSize
            let wording = ClipboardWording(ClipboardWidget.item(row: row, items: items), lines: text.lines)
            told.whole[slot.id] = wording.sizes(in: slot.frame.width, slot: text)
        }
        return told
    }

    /// Under the lines, over the whole widget in its own corners: each line's room copies it.
    private func clicks(_ room: WidgetRoom) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(zip(items, ClipboardLayout.clicks(widget, room)).enumerated()), id: \.offset) { _, line in
                Button { copy(line.0) } label: { Color.clear.contentShape(.rect) }
                    .buttonStyle(ClipboardLinePress())
                    .help("Copy it again")
                    .accessibilityLabel(line.0.preview)
                    .frame(width: line.1.width, height: line.1.height)
                    .offset(x: line.1.minX, y: line.1.minY)
            }
        }
        .frame(width: room.outer.width, height: room.outer.height, alignment: .topLeading)
        .clipShape(UnevenRoundedRectangle(cornerRadii: room.corners, style: .continuous))
        .offset(x: -room.padding, y: -room.padding)
    }

    /// A line's text or symbol. Where the layout puts them a click goes to the line under them; moved in
    /// Customize, off their line, they take their own.
    private func line(_ part: PlacedPart, _ item: ClipboardItem) -> some View {
        Group {
            if part.text != nil {
                FadingText(part: part, wording: ClipboardWording(item, lines: ClipboardWording.lines(in: part)))
            } else {
                symbol(part, item, isCopied: copied == item.id)
            }
        }
        .contentShape(.rect)
        .onTapGesture { copy(item) }
        .allowsHitTesting(!isPicture && part.frame != part.slot.frame)
        .accessibilityHidden(!isPicture)
    }

    /// What was copied, quiet; a colour as itself; a tick while it was just copied again.
    private func symbol(_ part: PlacedPart, _ item: ClipboardItem, isCopied: Bool) -> some View {
        let swatch = isCopied ? nil : Self.swatch(item), tint = isCopied ? .green : swatch
        return WidgetButton(part: part, symbol: isCopied ? "checkmark" : ClipboardWidget.symbol(item),
                            role: tint == nil ? .symbol : .toggle(isOn: true), tint: tint)
            .overlay {
                // An edge, so a colour as dark as the widget is seen on it.
                if swatch != nil, part.look == .plain {
                    WidgetSymbol(symbol: "circle", points: WidgetButton.symbolPoints("circle.fill", in: part), style: AnyShapeStyle(.white.opacity(0.3)))
                }
            }
            .animation(Motion.content, value: isCopied)
    }

    /// A colour copied as text ("#5B8CFF").
    private static func swatch(_ item: ClipboardItem) -> Color? {
        guard case .color(let red, let green, let blue)? = item.smart else { return nil }
        return Color(red: red, green: green, blue: blue)
    }

    private func copy(_ item: ClipboardItem) {
        place(item)
        copied = item.id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if copied == item.id { copied = nil }
        }
    }
}

/// A copy's text, or a file's name, in its room, as large as the others of its list: in the wording there is room for, and
/// where none is short enough, its first letters, the last of them fading out, as a tab's title does.
struct FadingText: View {
    let part: PlacedPart
    let wording: ClipboardWording

    /// How far over and under its line a mask leaves what reaches there.
    private static let maskReach: CGFloat = 4

    var body: some View {
        let shown = wording.shown(in: part)
        if let fade = shown.fade, part.style.background == nil {
            WidgetText(part: part, text: shown.text).mask {
                VStack(spacing: 0) {
                    Color.black.frame(height: fade.minY + Self.maskReach)
                    HStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: fade.width)
                    }
                }
                .padding(.vertical, -Self.maskReach)
            }
        } else {
            WidgetText(part: part, text: shown.text)
        }
    }
}

/// What a copy reads in its line: all of it, or where that is too long, what still says what it is.
struct ClipboardWording {
    /// All of it, and the same in fewer letters: a link without its "https://www.", a picture's size without the word.
    var full: [String]
    /// Less of it, from the longest: a link without the end of its path, a mail address's name, a file's without its extension.
    var parts: [String] = []

    /// A file's name.
    init(file name: String) {
        full = [name]
        parts = Self.withoutExtension(name)
    }

    /// On `lines` lines at most: on several, all its own.
    init(_ item: ClipboardItem, lines: Int) {
        let text = lines > 1 ? Self.lines(item.text) : item.preview
        full = [text]
        switch item.smart {
        case .link?:
            let link = ["https://", "http://", "www."].reduce(text) { $0.hasPrefix($1) ? String($0.dropFirst($1.count)) : $0 }
            var rest = Substring(link.hasSuffix("/") ? String(link.dropLast()) : link)
            full.append(String(rest))
            // Without what is asked of the page, then a step up its path after the other, to the site alone.
            for sign in ["#", "?"] where rest.contains(sign) {
                rest = rest.prefix { String($0) != sign }
                parts.append(String(rest))
            }
            while let end = rest.lastIndex(of: "/") {
                rest = rest[..<end]
                parts.append(String(rest))
            }
        case .email?:
            if let at = text.firstIndex(of: "@") { parts = [String(text[..<at])] }
        case .phone?, .address?, .color?: break
        case nil:
            switch item.kind {
            case .image: full.append(String(text.drop { !$0.isNumber }))
            case .files where item.files?.count ?? 1 == 1: parts = Self.withoutExtension(text)
            default: break
            }
        }
        (full, parts) = (full.filter { !$0.isEmpty }, parts.filter { !$0.isEmpty })
    }

    /// How large the fewest letters that say all of it are whole on one line `width` wide, on two … as many as `slot` has.
    func sizes(in width: CGFloat, slot: TextSlot) -> [CGFloat] {
        let text = full.last ?? "", hasLines = text.contains("\n")
        let ways = Set([text, Self.breaking(text)]).map { TextFit.whole($0, width: width, lines: slot.lines, style: .plain, slot: slot) }
        return (0..<slot.lines).map { index in
            // (One written on several lines is not on one.)
            hasLines && index == 0 && slot.lines > 1 ? 0 : ways.compactMap { $0.prefix(index + 1).last }.max() ?? 0
        }
    }

    private static func withoutExtension(_ name: String) -> [String] {
        guard let dot = name.lastIndex(of: "."), dot > name.startIndex, (1...5).contains(name[dot...].count - 1) else { return [] }
        return [String(name[..<dot])]
    }

    /// The first lines of a copy, without the empty ones and what they are set in by (code).
    private static func lines(_ text: String) -> String {
        text.prefix(ClipboardItem.previewLength).split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// A word longer than this has places to be broken at: after its signs, or, without any for so long, anywhere (a key).
    private static let longWord = 8, longPart = 24

    /// `text` with those places, for where it is not whole broken between its words.
    private static func breaking(_ text: String) -> String {
        guard text.split(whereSeparator: \.isWhitespace).contains(where: { $0.count > longWord }) else { return text }
        var result = "", word = "", signs = Set("/_-.?&=@")
        signs.insert("\\")
        func end() {
            guard word.count > longWord else { result += word; return }
            let run = word.split(whereSeparator: signs.contains).map(\.count).max() ?? 0
            for letter in word {
                result.append(letter)
                if signs.contains(letter) || run > longPart { result.append("\u{200B}") }
            }
        }
        for letter in text {
            guard letter.isWhitespace else { word.append(letter); continue }
            end()
            word = ""
            result.append(letter)
        }
        end()
        return result
    }

    /// On how many lines `part` holds a text.
    static func lines(in part: PlacedPart) -> Int { part.text?.mostLines(part.style, isBox: part.isBox, height: part.frame.height) ?? 1 }

    /// It as `part` has room for it: whole, in the most words that go on one line about as large as the fewest do, else in
    /// the fewest; else as much of it as says what it is, else its first letters. `fade`: where, on its last line, those go out.
    func shown(in part: PlacedPart) -> (text: String, fade: CGRect?) {
        guard let slot = part.text else { return (full.last ?? "", nil) }
        let lines = Self.lines(in: part)
        /// As it is broken on its lines: between its words, where it is whole so.
        func set(_ text: String) -> (text: String, fitted: FittedText) {
            let fitted = WidgetText.fitted(part, text: text), broken = lines > 1 && fitted.isCut ? Self.breaking(text) : text
            return broken == text ? (text, fitted) : (broken, WidgetText.fitted(part, text: broken))
        }
        let whole = full.map(set).filter { !$0.fitted.isCut }
        if let fewest = whole.last {
            return (whole.first { $0.fitted.lines.count == 1 && $0.fitted.points >= fewest.fitted.points * 0.85 }?.text ?? fewest.text, nil)
        }
        let parts = parts.map(set)
        if let part = parts.first(where: { !$0.fitted.isCut }) { return (part.text, nil) }
        let (text, set) = parts.last ?? set(full.last ?? "")
        guard let last = set.lines.last else { return (text, nil) }
        // The letters of its last line that fit: none is cut through, and nothing stands for the others.
        let font = TextFit.font(part.style, slot: slot, points: set.points), room = part.frame.width
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: last.text, attributes: [.font: font]))
        var kept = String(NSString(string: last.text).substring(to: max(CTLineGetStringIndexForPosition(line, CGPoint(x: room, y: 0)), 0)))
        while kept.count > 1, TextFit.width(of: kept.trimmingCharacters(in: .whitespaces), font: font) > room { kept.removeLast() }
        let shown = (set.lines.dropLast().map(\.text) + [kept.trimmingCharacters(in: .whitespaces)]).joined(separator: "\n")
        let top = set.lines.dropLast().last.map { $0.baseline + 0.24 * set.points } ?? 0, width = min(set.points * 1.8, room * 0.3)
        return (shown, CGRect(x: room - width, y: top, width: width, height: max(part.frame.height - top, 1)))
    }
}

/// Pressed, a line is lit, as a menu's row is.
private struct ClipboardLinePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { if configuration.isPressed { Color.white.opacity(0.08) } }
    }
}

/// Nothing to list: nothing copied yet, or Spotlight's Clipboard is off. A symbol with the words beside it on one row,
/// under it in a taller widget: one group, in the middle.
struct ClipboardEmpty: View {
    let room: WidgetRoom
    let isOn: Bool

    var body: some View { ListEmpty(room: room, symbol: "doc.on.clipboard", wordings: wordings) }

    private var wordings: [String] {
        isOn ? [String(localized: "Nothing copied yet"), String(localized: "Nothing copied")]
            : [String(localized: "Clipboard is off in Settings ▸ Spotlight"), String(localized: "Clipboard is off in\nSettings ▸ Spotlight"),
               String(localized: "Clipboard is off")]
    }
}

/// A list with nothing in it: a symbol, and why in the first of `wordings` its room holds as written.
struct ListEmpty: View {
    let room: WidgetRoom
    let symbol: String
    let wordings: [String]

    var body: some View {
        let slots = Self.slots(room, wordings)
        ZStack(alignment: .topLeading) {
            ForEach(slots) { slot in
                let part = PlacedPart(id: slot.id, slot: slot, frame: slot.frame)
                Group {
                    if slot.text == nil {
                        WidgetButton(part: part, symbol: symbol, role: .symbol)
                    } else {
                        WidgetText(part: part, text: wordings[0], shorter: Array(wordings.dropFirst()))
                    }
                }
                .offset(x: slot.frame.minX, y: slot.frame.minY)
            }
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
    }

    private static func slots(_ room: WidgetRoom, _ wordings: [String]) -> [WidgetSlot] {
        let margin = room.textMargin, isRow = room.height < 56
        let side = isRow ? 20 : LayoutKit.points(room.height, 0.3, 22...32).rounded()
        let gap = isRow ? 7 : LayoutKit.sectionGap, most = max(room.width - 2 * margin - (isRow ? side + gap : 0), 1)
        // The first wording that fits as it is written, on its one line or its two, as large as it does: the group is as
        // large as that.
        func width(_ wording: String, _ size: CGFloat) -> CGFloat {
            (wording.split(separator: "\n").map { TextMeasure.width(String($0), size: size, weight: .medium) }.max() ?? 0).rounded(.up) + 1
        }
        let own = isRow ? 13 : LayoutKit.captionSize(room.height) + 1
        func fitting(_ sizes: ClosedRange<CGFloat>) -> (String, CGFloat)? {
            for wording in wordings {
                let steps = stride(from: sizes.upperBound, through: sizes.lowerBound, by: -0.5)
                if let size = steps.first(where: { width(wording, $0) <= most }) { return (wording, size) }
            }
            return nil
        }
        // Rather in fewer words than much smaller.
        let fitting = fitting((own - 1)...own) ?? fitting((own - 3)...(own - 1.5))
        let size = fitting?.1 ?? own - 3, lines = fitting?.0.contains("\n") == false ? 1 : 2
        let words = CGSize(width: fitting.map { width($0.0, $0.1) } ?? most, height: LayoutKit.band(size, lines: lines))
        guard !isRow else {
            let x = (room.width - side - gap - words.width) / 2
            return [.button(.symbol, CGRect(x: x, y: (room.height - side) / 2, width: side, height: side), ButtonSlot(symbolShare: 0.78)),
                    .text(.label, CGRect(x: x + side + gap, y: (room.height - words.height) / 2, width: words.width, height: words.height),
                          .caption(size, lines: lines))]
        }
        let top = (room.height - side - gap - words.height) / 2
        return [.button(.symbol, CGRect(x: (room.width - side) / 2, y: top, width: side, height: side), ButtonSlot(symbolShare: 0.86)),
                .text(.label, CGRect(x: (room.width - words.width) / 2, y: top + side + gap, width: words.width, height: words.height),
                      .caption(size, alignment: .center, vertical: .top, lines: lines))]
    }
}
