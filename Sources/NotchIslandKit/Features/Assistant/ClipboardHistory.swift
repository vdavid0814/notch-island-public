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
        case .phone(let number): URL(string: "tel:\(number.filter { $0.isNumber || $0 == "+" })")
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
    static let rtfByteLimit = 400_000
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
    @ObservationIgnored private let storeURL: URL?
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
        self.storeURL = storeURL
        lastChangeCount = pasteboard.changeCount
        if let storeURL, let data = try? Data(contentsOf: storeURL),
           let saved = try? JSONDecoder().decode([ClipboardItem].self, from: data) {
            items = saved
            trim()
        }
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
            watch = PasteboardWatch(pasteboard: pasteboard) { [weak self] count, isFirst in
                guard let self else { return }
                // Copies made while nothing watched are not taken in (as before).
                if isFirst { self.lastChangeCount = count } else { self.check(count) }
            }
        } else {
            watch?.stop()
            watch = nil
        }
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

    /// Reads the pasteboard if it changed since the last look (`count`: its change count, read).
    func check(_ count: Int? = nil) {
        let count = count ?? pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        let types = Set((pasteboard.types ?? []).map(\.rawValue))
        guard types.isDisjoint(with: Self.ignoredTypes) else { return }
        let source = frontApp()
        if let id = source.bundleID, ignoredApps.contains(id) { return }
        // Files first: Finder puts their names on as text too.
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            add(files: urls, source: source)
            return
        }
        if let text = pasteboard.string(forType: .string) {
            let rtf = types.contains(NSPasteboard.PasteboardType.rtf.rawValue) ? pasteboard.data(forType: .rtf) : nil
            add(text, rtf: rtf.flatMap { $0.count <= Self.rtfByteLimit ? $0 : nil }, source: source)
            return
        }
        guard keepsImages, types.contains(NSPasteboard.PasteboardType.png.rawValue)
                || types.contains(NSPasteboard.PasteboardType.tiff.rawValue) else { return }
        takeImage(count: count, source: source)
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
        let pasteboard = UncheckedPasteboard(board: pasteboard)
        Task.detached(priority: .utility) { [weak self] in
            guard let stored = Self.storeImage(from: pasteboard.board) else { return }
            await MainActor.run {
                guard let self, self.lastChangeCount == count else { return }
                self.addImage(stored.name, size: stored.size, source: source)
            }
        }
    }

    nonisolated private struct UncheckedPasteboard: @unchecked Sendable { let board: NSPasteboard }

    /// The picture on the pasteboard as a PNG file named by its contents; nil when it is not one or too large.
    nonisolated private static func storeImage(from pasteboard: NSPasteboard) -> (name: String, size: CGSize)? {
        guard let folder = imagesFolder else { return nil }
        var data = pasteboard.data(forType: .png)
        if data == nil, let tiff = pasteboard.data(forType: .tiff), tiff.count <= imageByteLimit * 2 {
            data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        }
        guard let data, data.count <= imageByteLimit, let rep = NSBitmapImageRep(data: data) else { return nil }
        let name = SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined() + ".png"
        let url = folder.appendingPathComponent(name)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            guard (try? data.write(to: url, options: [.atomic, .completeFileProtection])) != nil else { return nil }
        }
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
    /// copy. `plain`: the text without its formatting.
    func place(_ item: ClipboardItem, plain: Bool = false) {
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            if !plain, let rtf = item.rtf {
                pasteboard.declareTypes([.rtf, .string], owner: nil)
                pasteboard.setData(rtf, forType: .rtf)
            }
            pasteboard.setString(item.text, forType: .string)
        case .image:
            if let url = item.imageURL, let data = try? Data(contentsOf: url) {
                pasteboard.declareTypes([.png, .tiff], owner: nil)
                pasteboard.setData(data, forType: .png)
                if let tiff = NSImage(data: data)?.tiffRepresentation { pasteboard.setData(tiff, forType: .tiff) }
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
        guard let folder = Self.imagesFolder, storeURL != nil else { return }
        let used = Set(items.compactMap(\.image))
        Task.detached(priority: .utility) {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
            for name in names where !used.contains(name) {
                try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
            }
        }
    }

    private func save() {
        guard let storeURL else { return }
        let items = items
        Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard let data = try? JSONEncoder().encode(items) else { return }
            try? data.write(to: storeURL, options: [.atomic, .completeFileProtection])
        }
    }

    /// Pastes into the app that was frontmost before Siri took the keyboard: ⌘V, sent once that app
    /// is active again. Needs Accessibility (the island has it for the media keys); without it the
    /// text is only on the pasteboard, ready for the user's own ⌘V.
    nonisolated static func pasteIntoFrontApp() {
        guard AXIsProcessTrusted() else { return }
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
    private let onChange: @MainActor (_ count: Int, _ isFirst: Bool) -> Void
    // Touched on `queue` only.
    private let pasteboard: NSPasteboard
    private var lastCount: Int?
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

    init(pasteboard: NSPasteboard, onChange: @escaping @MainActor (_ count: Int, _ isFirst: Bool) -> Void) {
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
        let count = pasteboard.changeCount
        guard count != lastCount else { return }
        let isFirst = lastCount == nil
        lastCount = count
        let onChange = onChange
        DispatchQueue.main.async { MainActor.assumeIsolated { onChange(count, isFirst) } }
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
