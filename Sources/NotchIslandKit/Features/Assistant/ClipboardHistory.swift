import AppKit
import CryptoKit
import Foundation
import Observation
import Synchronization

/// One thing the user copied: text (with its formatting, when it had some), a picture, or files.
nonisolated struct ClipboardItem: Hashable, Identifiable, Sendable, Codable {
    var id = UUID()
    /// What a row shows and a search matches: the text itself, "Image 1200 × 800", or the files' names.
    var text: String
    var copied: Date
    var kind: Kind = .text
    /// The text's formatting as copied (RTF), pasted with it unless asked for plain text.
    var rtf: Data?
    /// A picture's file in `ClipboardHistory.imagesFolder` (its contents' hash: the same picture
    /// copied again is one file).
    var image: String?
    /// The copied files' paths.
    var files: [String]?
    /// The app that was in front when it was copied.
    var sourceBundleID: String?
    var sourceName: String?
    /// Kept at the top of the list, never pushed out or forgotten.
    var isPinned = false

    nonisolated enum Kind: String, Sendable, Codable { case text, image, files }

    init(id: UUID = UUID(), text: String, copied: Date, kind: Kind = .text, rtf: Data? = nil, image: String? = nil,
         files: [String]? = nil, sourceBundleID: String? = nil, sourceName: String? = nil, isPinned: Bool = false) {
        self.id = id
        self.text = text
        self.copied = copied
        self.kind = kind
        self.rtf = rtf
        self.image = image
        self.files = files
        self.sourceBundleID = sourceBundleID
        self.sourceName = sourceName
        self.isPinned = isPinned
    }

    // Tolerant: a history saved by an older version (text and date only) keeps its items.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decodeIfPresent(UUID.self, forKey: .id)).flatMap { $0 } ?? UUID()
        text = try c.decode(String.self, forKey: .text)
        copied = (try? c.decodeIfPresent(Date.self, forKey: .copied)).flatMap { $0 } ?? .now
        kind = (try? c.decodeIfPresent(Kind.self, forKey: .kind)).flatMap { $0 } ?? .text
        rtf = (try? c.decodeIfPresent(Data.self, forKey: .rtf)).flatMap { $0 }
        image = (try? c.decodeIfPresent(String.self, forKey: .image)).flatMap { $0 }
        files = (try? c.decodeIfPresent([String].self, forKey: .files)).flatMap { $0 }
        sourceBundleID = (try? c.decodeIfPresent(String.self, forKey: .sourceBundleID)).flatMap { $0 }
        sourceName = (try? c.decodeIfPresent(String.self, forKey: .sourceName)).flatMap { $0 }
        isPinned = (try? c.decodeIfPresent(Bool.self, forKey: .isPinned)).flatMap { $0 } ?? false
    }

    /// The first line, for a row (the whole text is what gets pasted): read up to the first line
    /// break only, and no longer than a row shows (splitting a long copy into all its lines ran on
    /// every redraw of the list).
    var preview: String {
        let start = text.drop { $0.isNewline }
        return String(start.prefix { !$0.isNewline }.prefix(Self.previewLength)).trimmingCharacters(in: .whitespaces)
    }

    static let previewLength = 300

    /// The copied files that are still there.
    var fileURLs: [URL] { (files ?? []).map { URL(filePath: $0) } }

    /// The picture's file, for a copied picture.
    var imageURL: URL? { image.flatMap { ClipboardHistory.imagesFolder?.appendingPathComponent($0) } }

    /// What can be looked at with Quick Look or put on the shelf as it is: the picture, or the first file.
    var previewURL: URL? {
        switch kind {
        case .image: imageURL
        case .files: fileURLs.first
        case .text: nil
        }
    }

    /// A link, an address, a colour… the copied text is, when it is nothing else.
    var smart: ClipboardSmart? { kind == .text ? ClipboardSmart.detect(text) : nil }
}

/// What a short copied text turns out to be, for its icon and what ⌘O does with it.
nonisolated enum ClipboardSmart: Hashable, Sendable {
    case link(URL)
    case email(String)
    case phone(String)
    case address(String)
    /// `#RRGGBB` or `#RGB`.
    case color(red: Double, green: Double, blue: Double)

    /// Only a text that is one of these as a whole (a link inside a sentence is a sentence).
    static func detect(_ text: String) -> ClipboardSmart? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 300, !trimmed.contains("\n") || trimmed.count <= 120 else { return nil }
        if let color = color(trimmed) { return color }
        if let cached = cache.withLock({ $0[trimmed] }) { return cached.value }
        let found = Self.detected(trimmed)
        cache.withLock { cache in
            if cache.count > 400 { cache.removeAll() }
            cache[trimmed] = Box(value: found)
        }
        return found
    }

    private struct Box: Sendable { let value: ClipboardSmart? }
    /// Rows are drawn often; each text is looked at once.
    private static let cache = Mutex<[String: Box]>([:])
    nonisolated(unsafe) private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue
        | NSTextCheckingResult.CheckingType.phoneNumber.rawValue | NSTextCheckingResult.CheckingType.address.rawValue)

    private static func detected(_ text: String) -> ClipboardSmart? {
        guard let detector else { return nil }
        let whole = NSRange(text.startIndex..., in: text)
        guard let match = detector.firstMatch(in: text, range: whole), match.range == whole else { return nil }
        switch match.resultType {
        case .link:
            guard let url = match.url else { return nil }
            if url.scheme == "mailto" { return .email(String(url.absoluteString.dropFirst("mailto:".count))) }
            // "notes.txt" reads as a link to the detector; only what has a scheme typed or starts with www.
            let lower = text.lowercased()
            guard lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("www.") else { return nil }
            return .link(url)
        case .phoneNumber:
            return match.phoneNumber.map { .phone($0) }
        case .address:
            return .address(text)
        default:
            return nil
        }
    }

    private static func color(_ text: String) -> ClipboardSmart? {
        guard text.hasPrefix("#") else { return nil }
        var hex = String(text.dropFirst())
        guard hex.count == 3 || hex.count == 6, hex.allSatisfy(\.isHexDigit) else { return nil }
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        guard let value = UInt32(hex, radix: 16) else { return nil }
        return .color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                      blue: Double(value & 0xFF) / 255)
    }

    /// Where ⌘O takes it: the page, a new mail, a call, the place in Maps. A colour has none.
    var openURL: URL? {
        switch self {
        case .link(let url): url.scheme == nil ? URL(string: "https://\(url.absoluteString)") : url
        case .email(let address): URL(string: "mailto:\(address)")
        case .phone(let number): URL(string: "tel:\(ContactAction.dialled(number))")
        case .address(let place):
            place.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed).flatMap { URL(string: "maps://?q=\($0)") }
        case .color: nil
        }
    }

    /// Trailing, in grey, on its row.
    var label: String {
        switch self {
        case .link(let url): url.host() ?? String(localized: "Link")
        case .email: String(localized: "Email")
        case .phone: String(localized: "Phone")
        case .address: String(localized: "Address")
        case .color: String(localized: "Color")
        }
    }
}

/// What the user copied, newest first, for Spotlight's Clipboard (⌘4): text (with its formatting),
/// pictures and files, the last `limit` copies (pinned ones besides), kept across launches.
///
/// The pasteboard has no change notification, so its change count is read once a second — one
/// integer from the pasteboard server, with a generous timer leeway so the wake-up rides along
/// with others — on a queue of its own (`PasteboardWatch`). Nothing else runs until the count moves. Copies an app marks as concealed or
/// transient (password managers, per nspasteboard.org), and copies made in an app the user left
/// out (Settings ▸ Spotlight ▸ Clipboard), are never kept.
@Observable final class ClipboardHistory {
    private(set) var items: [ClipboardItem] = []

    /// Unpinned copies kept.
    static let limit = 50
    /// Pictures kept (each is a file): the oldest unpinned ones go first.
    static let imageLimit = 10
    /// A larger picture is not kept (a screenshot of a 6K display is ~25 MB as PNG).
    nonisolated static let imageByteLimit = 40_000_000
    /// Longer copies are kept cut to this (a row shows one line; nobody pastes a book from here).
    static let maximumLength = 20_000
    /// Formatting larger than this is not kept (the text still is).
    nonisolated static let rtfByteLimit = 400_000
    nonisolated static let ignoredTypes: Set<String> = [
        "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType",
        "com.agilebits.onepassword", "de.petermaurer.TransientPasteboardType",
    ]

    /// Pictures are kept too (Settings ▸ Spotlight ▸ Clipboard).
    var keepsImages = true
    /// Unpinned copies older than this many days are forgotten (0: never).
    var forgetAfterDays = 0 {
        didSet { if forgetAfterDays != oldValue { forgetOld() } }
    }
    /// Apps whose copies are never kept, by bundle identifier.
    var ignoredApps: Set<String> = []

    @ObservationIgnored private let pasteboard: NSPasteboard
    @ObservationIgnored private let store: ClipboardStore?
    @ObservationIgnored private var watch: PasteboardWatch?
    @ObservationIgnored private var lastChangeCount: Int
    /// What the app in front is, for the next copy (`frontApp`, replaced in tests).
    @ObservationIgnored var frontApp: () -> (bundleID: String?, name: String?) = {
        // The island itself in front (opened from a link, Spotlight up): no source to name.
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return (nil, nil) }
        return (app.bundleIdentifier, app.localizedName)
    }

    init(pasteboard: NSPasteboard = .general, storeURL: URL? = ClipboardHistory.defaultStoreURL) {
        self.pasteboard = pasteboard
        store = storeURL.map {
            // Beside the list (`imagesFolder`, for the app's own).
            ClipboardStore(list: $0, images: $0.deletingLastPathComponent().appendingPathComponent("Clipboard Images", isDirectory: true))
        }
        lastChangeCount = pasteboard.changeCount
        guard let storeURL, FileManager.default.fileExists(atPath: storeURL.path(percentEncoded: false)) else { return }
        if let data = try? Data(contentsOf: storeURL), let saved = Self.saved(in: data) {
            items = saved
            trim()
        } else {
            // The next copy would be written over it, pinned ones and all.
            Log.app.error("clipboard: the saved list could not be read, kept aside")
            store?.setAside()
        }
    }

    /// The items of a saved list, without one that cannot be read; nil when none of it can.
    nonisolated static func saved(in data: Data) -> [ClipboardItem]? {
        struct Kept: Decodable {
            let item: ClipboardItem?
            init(from decoder: any Decoder) { item = try? ClipboardItem(from: decoder) }
        }
        return (try? JSONDecoder().decode([Kept].self, from: data))?.compactMap(\.item)
    }

    nonisolated static var defaultStoreURL: URL? {
        folder?.appendingPathComponent("Clipboard.json")
    }

    nonisolated private static var folder: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("NotchIsland", isDirectory: true)
    }

    /// Where copied pictures are kept, one file each.
    nonisolated static var imagesFolder: URL? {
        folder?.appendingPathComponent("Clipboard Images", isDirectory: true)
    }

    /// Watches the pasteboard (Settings ▸ Siri ▸ Clipboard on) or stops, keeping what it has.
    func setWatching(_ watching: Bool) {
        if watching {
            guard watch == nil else { return }
            watch = PasteboardWatch(pasteboard: pasteboard) { [weak self] count, isFirst, lastLook in
                guard let self else { return }
                // Copies made while nothing watched are not taken in (as before).
                if isFirst { self.lastChangeCount = count } else { self.changed(to: count, lastLook: lastLook) }
            }
            leaving = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let id = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
                MainActor.assumeIsolated { self?.appLeft(id) }
            }
        } else {
            if let leaving { NSWorkspace.shared.notificationCenter.removeObserver(leaving) }
            leaving = nil
            watch?.stop()
            watch = nil
        }
    }

    @ObservationIgnored private var leaving: (any NSObjectProtocol)?
    /// When an app left out was last in front.
    @ObservationIgnored private var ignoredAppLeft: CFTimeInterval = -.infinity

    /// Another app comes to the front in place of `bundleID`.
    func appLeft(_ bundleID: String?, at now: CFTimeInterval = CACurrentMediaTime()) {
        if let bundleID, ignoredApps.contains(bundleID) { ignoredAppLeft = now }
    }

    /// The items for the clipboard list (Siri's, the Clipboard widget), pinned ones first: the
    /// pasteboard looked at again first (at most every two seconds), as nobody at the Mac it is
    /// looked at only every thirty (`PasteboardWatch`).
    func itemsForList() -> [ClipboardItem] {
        let now = CACurrentMediaTime()
        if now - lastLookRequest > 2 {
            lastLookRequest = now
            watch?.lookNow()
            forgetOld()
        }
        return items.filter(\.isPinned) + items.filter { !$0.isPinned }
    }

    @ObservationIgnored private var lastLookRequest: CFTimeInterval = 0

    /// Where a copy is read, one after the other: each read is a message to the pasteboard server,
    /// and on to the app copied from when it only promised the text, so none waits on the main thread.
    nonisolated private static let reading = DispatchQueue(label: "com.davidvarga.notchisland.pasteboard-read", qos: .utility)

    /// The watch saw a change (`count`): the copy is read away from the main thread, then listed.
    private func changed(to count: Int, lastLook: CFTimeInterval) {
        guard let source = newCopy(count, lastLook: lastLook) else { return }
        let pasteboard = UncheckedPasteboard(board: pasteboard)
        Self.reading.async { [weak self] in
            // Something else was copied while it was read: that one comes with the next look, and is
            // not to be taken for this one's app's.
            guard let copy = PasteboardCopy(pasteboard.board), pasteboard.board.changeCount == count else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.take(copy, count: count, source: source) } }
        }
    }

    /// Reads the pasteboard here and now if it changed since the last look (tests).
    func check(lastLook: CFTimeInterval = .infinity) {
        let count = pasteboard.changeCount
        guard let source = newCopy(count, lastLook: lastLook), let copy = PasteboardCopy(pasteboard) else { return }
        take(copy, count: count, source: source)
    }

    /// Where the copy counted `count` was made; nil when it is not a new one, or from an app left out:
    /// the one in front, or one in front at any time since `lastLook` (copied there, then ⌘Tab).
    private func newCopy(_ count: Int, lastLook: CFTimeInterval) -> (bundleID: String?, name: String?)? {
        guard count != lastChangeCount else { return nil }
        lastChangeCount = count
        let source = frontApp()
        if let id = source.bundleID, ignoredApps.contains(id) { return nil }
        guard ignoredAppLeft < lastLook else { return nil }
        return source
    }

    private func take(_ copy: PasteboardCopy, count: Int, source: (bundleID: String?, name: String?)) {
        switch copy {
        case .files(let urls): add(files: urls, source: source)
        case .text(let text, let rtf): add(text, rtf: rtf, source: source)
        case .picture: if keepsImages { takeImage(count: count, source: source) }
        }
    }

    func add(_ text: String, at date: Date = .now, rtf: Data? = nil,
             source: (bundleID: String?, name: String?) = (nil, nil)) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let text = String(text.prefix(Self.maximumLength))
        // The same text again moves up instead of appearing twice (and stays pinned if it was).
        let wasPinned = items.contains { $0.kind == .text && $0.text == text && $0.isPinned }
        items.removeAll { $0.kind == .text && $0.text == text }
        items.insert(ClipboardItem(text: text, copied: date, rtf: rtf, sourceBundleID: source.bundleID,
                                   sourceName: source.name, isPinned: wasPinned), at: 0)
        trim()
        save()
    }

    func add(files urls: [URL], at date: Date = .now, source: (bundleID: String?, name: String?) = (nil, nil)) {
        let paths = urls.map { $0.standardizedFileURL.path(percentEncoded: false) }
        guard !paths.isEmpty else { return }
        let names = urls.map { FileManager.default.displayName(atPath: $0.path(percentEncoded: false)) }
        let wasPinned = items.contains { $0.files == paths && $0.isPinned }
        items.removeAll { $0.files == paths }
        items.insert(ClipboardItem(text: names.joined(separator: ", "), copied: date, kind: .files, files: paths,
                                   sourceBundleID: source.bundleID, sourceName: source.name, isPinned: wasPinned), at: 0)
        trim()
        save()
    }

    /// A picture: read and written to its file away from the main thread (a screenshot is megabytes),
    /// then listed — unless something else was copied meanwhile.
    private func takeImage(count: Int, source: (bundleID: String?, name: String?)) {
        guard let store else { return }
        let pasteboard = UncheckedPasteboard(board: pasteboard)
        Task.detached(priority: .utility) { [weak self] in
            guard let stored = Self.storeImage(from: pasteboard.board, in: store) else { return }
            await MainActor.run {
                if let self, self.lastChangeCount == count {
                    self.addImage(stored.name, size: stored.size, source: source)
                }
                store.listed(stored.name)
            }
        }
    }

    nonisolated private struct UncheckedPasteboard: @unchecked Sendable { let board: NSPasteboard }

    /// The picture on the pasteboard as a PNG file named by its contents; nil when it is not one or too large.
    nonisolated private static func storeImage(from pasteboard: NSPasteboard, in store: ClipboardStore) -> (name: String, size: CGSize)? {
        var data = pasteboard.data(forType: .png)
        if data == nil, let tiff = pasteboard.data(forType: .tiff), tiff.count <= imageByteLimit * 2 {
            data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        }
        guard let data, data.count <= imageByteLimit, let rep = NSBitmapImageRep(data: data) else { return nil }
        let name = SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined() + ".png"
        guard store.storeImage(data, named: name) else { return nil }
        return (name, CGSize(width: rep.pixelsWide, height: rep.pixelsHigh))
    }

    func addImage(_ name: String, size: CGSize, at date: Date = .now, source: (bundleID: String?, name: String?) = (nil, nil)) {
        let wasPinned = items.contains { $0.image == name && $0.isPinned }
        items.removeAll { $0.image == name }
        let text = String(localized: "Image \(Int(size.width)) × \(Int(size.height))")
        items.insert(ClipboardItem(text: text, copied: date, kind: .image, image: name, sourceBundleID: source.bundleID,
                                   sourceName: source.name, isPinned: wasPinned), at: 0)
        trim()
        save()
    }

    func remove(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        deleteUnusedImages()
        save()
    }

    /// Everything but the pinned copies.
    func clear() {
        items.removeAll { !$0.isPinned }
        store?.forgetAside()
        deleteUnusedImages()
        save()
    }

    func togglePin(_ item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isPinned.toggle()
        trim()
        save()
    }

    /// Puts `item` on the pasteboard (and at the top of the history) without it counting as a new
    /// copy. `plain`: the text without its formatting. A picture is read and made into its TIFF
    /// away from the main thread first (a screenshot is tens of megabytes): the task to wait for
    /// before pasting it; nil when it is there already.
    @discardableResult func place(_ item: ClipboardItem, plain: Bool = false) -> Task<Void, Never>? {
        placing?.cancel()
        placing = nil
        guard item.kind == .image else {
            put(item, plain: plain, picture: nil)
            return nil
        }
        let url = item.imageURL
        let task = Task { [weak self] in
            let picture = await Self.picture(at: url)
            guard !Task.isCancelled else { return }
            self?.put(item, plain: plain, picture: picture)
        }
        placing = task
        return task
    }

    /// A picture on its way to the pasteboard: another item placed meanwhile takes its place.
    @ObservationIgnored private var placing: Task<Void, Never>?

    @concurrent nonisolated private static func picture(at url: URL?) async -> (png: Data, tiff: Data?)? {
        guard let url, let png = try? Data(contentsOf: url) else { return nil }
        return (png, NSBitmapImageRep(data: png)?.tiffRepresentation)
    }

    /// The pasteboard's change count as a picture could not be put on it (its file is gone).
    nonisolated private static let notPlaced = Mutex<Int?>(nil)

    private func put(_ item: ClipboardItem, plain: Bool, picture: (png: Data, tiff: Data?)?) {
        // What the user has on the pasteboard stays, and is not pasted in the picture's place.
        guard item.kind != .image || picture != nil else {
            Log.app.error("clipboard: a picture's file is gone")
            if pasteboard.name == .general { Self.notPlaced.withLock { [count = pasteboard.changeCount] in $0 = count } }
            return
        }
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            if !plain, let rtf = item.rtf {
                pasteboard.declareTypes([.rtf, .string], owner: nil)
                pasteboard.setData(rtf, forType: .rtf)
            }
            pasteboard.setString(item.text, forType: .string)
        case .image:
            if let picture {
                pasteboard.declareTypes([.png, .tiff], owner: nil)
                pasteboard.setData(picture.png, forType: .png)
                if let tiff = picture.tiff { pasteboard.setData(tiff, forType: .tiff) }
            }
        case .files:
            pasteboard.writeObjects(item.fileURLs.map { $0 as NSURL })
        }
        lastChangeCount = pasteboard.changeCount
        // To the top, as a copy made now.
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            var moved = items.remove(at: index)
            moved.copied = .now
            items.insert(moved, at: 0)
            save()
        } else if item.kind == .text {
            add(item.text, rtf: plain ? nil : item.rtf)
        }
    }

    /// Unpinned copies past the limits (and their pictures) go.
    private func trim() {
        var unpinned = 0, pictures = 0
        items.removeAll { item in
            guard !item.isPinned else { return false }
            unpinned += 1
            if item.kind == .image { pictures += 1 }
            return unpinned > Self.limit || (item.kind == .image && (pictures > Self.imageLimit || !keepsImages))
        }
        forgetOld(saving: false)
        deleteUnusedImages()
    }

    private func forgetOld(saving: Bool = true) {
        guard forgetAfterDays > 0 else { return }
        let cutoff = Date.now.addingTimeInterval(-Double(forgetAfterDays) * 86_400)
        let before = items.count
        items.removeAll { !$0.isPinned && $0.copied < cutoff }
        guard items.count != before else { return }
        deleteUnusedImages()
        if saving { save() }
    }

    /// The pictures no item lists any more, off the disk.
    private func deleteUnusedImages() {
        store?.deleteImages(except: Set(items.compactMap(\.image)))
    }

    private func save() {
        store?.save(items)
    }

    /// Pastes into the app that was frontmost before Siri took the keyboard: ⌘V, sent once that app
    /// is active again. Needs Accessibility (the island has it for the media keys); without it the
    /// text is only on the pasteboard, ready for the user's own ⌘V.
    nonisolated static func pasteIntoFrontApp() {
        guard AXIsProcessTrusted(), notPlaced.withLock({ $0 }) != NSPasteboard.general.changeCount else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        let v: CGKeyCode = 9
        let down = CGEvent(keyboardEventSource: source, virtualKey: v, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: v, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}

/// What is on the pasteboard, read in one go; nil for what is never kept (`ignoredTypes`) and
/// what the history does not take.
nonisolated private enum PasteboardCopy: Sendable {
    case files([URL])
    case text(String, rtf: Data?)
    /// Read apart, in its own time (`takeImage`).
    case picture

    init?(_ pasteboard: NSPasteboard) {
        let types = Set((pasteboard.types ?? []).map(\.rawValue))
        guard types.isDisjoint(with: ClipboardHistory.ignoredTypes) else { return nil }
        // Files first: Finder puts their names on as text too.
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            self = .files(urls)
        } else if let text = pasteboard.string(forType: .string) {
            let rtf = types.contains(NSPasteboard.PasteboardType.rtf.rawValue) ? pasteboard.data(forType: .rtf) : nil
            self = .text(text, rtf: rtf.flatMap { $0.count <= ClipboardHistory.rtfByteLimit ? $0 : nil })
        } else if types.contains(NSPasteboard.PasteboardType.png.rawValue)
                    || types.contains(NSPasteboard.PasteboardType.tiff.rawValue) {
            self = .picture
        } else {
            return nil
        }
    }
}

/// The history on disk, its list and its pictures, written one after the other on a queue of its
/// own. Each write was a task of its own before: of two copies made in one moment the older list
/// could land last, and a cleanup begun before a picture was listed deleted the picture's file.
nonisolated final class ClipboardStore: Sendable {
    private let list: URL
    private let images: URL?
    private let queue = DispatchQueue(label: "com.davidvarga.notchisland.clipboard-store", qos: .utility)
    private let state = Mutex(State())

    private struct State {
        /// The list to write next: of several asked for meanwhile only the newest.
        var list: [ClipboardItem]?
        /// Pictures on disk the list may not have yet: no cleanup takes them.
        var arriving: Set<String> = []
    }

    init(list: URL, images: URL?) {
        self.list = list
        self.images = images
    }

    func save(_ items: [ClipboardItem]) {
        state.withLock { $0.list = items }
        queue.async { [self] in
            let newest = state.withLock { state -> [ClipboardItem]? in
                defer { state.list = nil }
                return state.list
            }
            guard let newest, let data = try? JSONEncoder().encode(newest) else { return }
            try? FileManager.default.createDirectory(at: list.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: list, options: [.atomic, .completeFileProtection])
        }
    }

    private var aside: URL { list.deletingPathExtension().appendingPathExtension("unreadable.json") }

    /// A list that could not be read, out of the way of the next one written.
    func setAside() {
        queue.sync {
            try? FileManager.default.removeItem(at: aside)
            try? FileManager.default.moveItem(at: list, to: aside)
        }
    }

    /// The user cleared the history: nothing of it stays on the disk.
    func forgetAside() {
        queue.async { [self] in try? FileManager.default.removeItem(at: aside) }
    }

    /// Writes a picture's file (waits for it: call it off the main thread). False when it could not.
    /// `listed` once the list has it, or will not.
    func storeImage(_ data: Data, named name: String) -> Bool {
        guard let images else { return false }
        return queue.sync {
            let url = images.appendingPathComponent(name)
            try? FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
                guard (try? data.write(to: url, options: [.atomic, .completeFileProtection])) != nil else { return false }
            }
            state.withLock { _ = $0.arriving.insert(name) }
            return true
        }
    }

    /// Behind the cleanups asked for before the list had it.
    func listed(_ name: String) {
        queue.async { [self] in state.withLock { _ = $0.arriving.remove(name) } }
    }

    func deleteImages(except used: Set<String>) {
        guard let images else { return }
        queue.async { [self] in
            let kept = state.withLock { $0.arriving }.union(used)
            let names = (try? FileManager.default.contentsOfDirectory(atPath: images.path(percentEncoded: false))) ?? []
            for name in names where !kept.contains(name) {
                try? FileManager.default.removeItem(at: images.appendingPathComponent(name))
            }
        }
    }

    /// Everything asked for so far is on disk (tests).
    func finish() { queue.sync {} }
}

/// The pasteboard's change count, read on a queue of its own: the read is a message to the
/// pasteboard server that waits for its answer, and on a Mac short of memory it stood the main
/// thread still for over 2 s (App Hang in `ClipboardHistory.check`, October 13). The main thread
/// hears only of a change (`onChange`, with the first count read as `isFirst`).
///
/// At background quality of service: the look runs on the efficiency cores (on the main thread it
/// ran on a performance core), and a copy seen a moment later changes nothing.
///
/// Once a second while the Mac is being used; every five seconds once nothing has been typed or
/// clicked for a minute; every thirty once nothing has for ten (nobody at the Mac: at rest the look
/// was the app's only wake-up). A copy needs a keystroke or a click, and the clipboard list looks
/// again as it is shown (`lookNow`), so a late look is never seen.
nonisolated final class PasteboardWatch: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.davidvarga.notchisland.pasteboard", qos: .background)
    private let timer: any DispatchSourceTimer
    private let onChange: @MainActor (_ count: Int, _ isFirst: Bool, _ lastLook: CFTimeInterval) -> Void
    // Touched on `queue` only.
    private let pasteboard: NSPasteboard
    private var lastCount: Int?
    private var lastLook: CFTimeInterval = -.infinity
    private var pace = Pace.used

    enum Pace: Equatable {
        case used, idle, away

        /// How long nothing has been typed or clicked: `idle` past a minute, `away` past ten.
        static func after(idleSeconds: TimeInterval) -> Pace {
            idleSeconds > 600 ? .away : idleSeconds > 60 ? .idle : .used
        }

        var interval: DispatchTimeInterval {
            switch self {
            case .used: .seconds(1)
            case .idle: .seconds(5)
            case .away: .seconds(30)
            }
        }

        var leeway: DispatchTimeInterval {
            switch self {
            case .used: .milliseconds(500)
            case .idle: .seconds(2)
            case .away: .seconds(10)
            }
        }
    }

    init(pasteboard: NSPasteboard, onChange: @escaping @MainActor (_ count: Int, _ isFirst: Bool, _ lastLook: CFTimeInterval) -> Void) {
        self.pasteboard = pasteboard
        self.onChange = onChange
        timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: pace.interval, leeway: pace.leeway)
        timer.setEventHandler { [weak self] in
            self?.look()
            self?.setPace()
        }
        timer.resume()
    }

    func stop() { timer.cancel() }

    /// A look now, between the timer's (the clipboard list is being shown).
    func lookNow() {
        queue.async { [weak self] in self?.look() }
    }

    private func look() {
        // The time before the count is read: a copy between the two is the next look's.
        let before = lastLook
        lastLook = CACurrentMediaTime()
        let count = pasteboard.changeCount
        guard count != lastCount else { return }
        let isFirst = lastCount == nil
        lastCount = count
        let onChange = onChange
        DispatchQueue.main.async { MainActor.assumeIsolated { onChange(count, isFirst, before) } }
    }

    private func setPace() {
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState,
                                                           eventType: CGEventType(rawValue: ~0) ?? .null)
        let next = Pace.after(idleSeconds: idle)
        guard next != pace else { return }
        pace = next
        timer.schedule(deadline: .now() + next.interval, repeating: next.interval, leeway: next.leeway)
    }
}
