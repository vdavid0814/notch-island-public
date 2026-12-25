import AppKit
import PDFKit
import UniformTypeIdentifiers

/// Something dropped on the notch that is not a file: the shelf makes a file of it.
nonisolated enum ShelfContent: Sendable, Equatable {
    case text(String)
    case link(URL)
    /// A picture's data as it was dragged: a PNG, or a TIFF (the shelf's file is a PNG either way).
    case image(Data)
}

/// A quick action on shelf files (the tiles' context menu). Each leaves its result next to the first
/// file (or in the shelf's own folder when that one cannot be written to) and on the shelf.
nonisolated enum ShelfTool: Sendable, Equatable {
    /// One ZIP archive of the files.
    case compress
    /// Pictures as PNG or JPEG copies.
    case convert(ImageFormat)
    /// Pictures at half their size, as copies.
    case halveImages
    /// PDFs one after the other, in one new PDF.
    case mergePDFs
    /// The files moved into a folder the user picks.
    case move

    nonisolated enum ImageFormat: Sendable, Equatable {
        case png, jpeg

        var type: UTType { self == .png ? .png : .jpeg }
        var fileType: NSBitmapImageRep.FileType { self == .png ? .png : .jpeg }
    }
}

/// The quick actions' file work: plain functions, run away from the main thread.
nonisolated enum ShelfTools {
    /// The files `tool` made (or, for `move`, where they went).
    static func run(_ tool: ShelfTool, on urls: [URL], destination: URL?) -> [URL] {
        switch tool {
        case .compress: compress(urls).map { [$0] } ?? []
        case .convert(let format): urls.filter(isImage).compactMap { convert($0, to: format, scale: 1) }
        case .halveImages: urls.filter(isImage).compactMap { convert($0, to: nil, scale: 0.5) }
        case .mergePDFs: mergePDFs(urls.filter(isPDF)).map { [$0] } ?? []
        case .move: destination.map { move(urls, to: $0) } ?? []
        }
    }

    static func isImage(_ url: URL) -> Bool { type(of: url)?.conforms(to: .image) ?? false }
    static func isPDF(_ url: URL) -> Bool { type(of: url)?.conforms(to: .pdf) ?? false }

    private static func type(of url: URL) -> UTType? {
        (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType ?? UTType(filenameExtension: url.pathExtension)
    }

    /// Which of the tools make sense for these files (the menu shows only those).
    static func tools(for urls: [URL]) -> [ShelfTool] {
        var tools: [ShelfTool] = [.compress]
        let images = urls.filter(isImage)
        if !images.isEmpty {
            if images.contains(where: { type(of: $0) != .png }) { tools.append(.convert(.png)) }
            if images.contains(where: { type(of: $0) != .jpeg }) { tools.append(.convert(.jpeg)) }
            tools.append(.halveImages)
        }
        if urls.filter(isPDF).count >= 2 { tools.append(.mergePDFs) }
        tools.append(.move)
        return tools
    }

    /// Where a result goes: beside `near`, or the shelf's folder when that one is read-only.
    static func folder(near url: URL) -> URL {
        let parent = url.deletingLastPathComponent()
        if FileManager.default.isWritableFile(atPath: parent.path(percentEncoded: false)) { return parent }
        return ShelfFiles.madeFolder ?? FileManager.default.temporaryDirectory
    }

    /// `name.ext`, or `name 2.ext`, `name 3.ext`… so nothing is overwritten.
    static func free(_ name: String, _ ext: String, in folder: URL) -> URL {
        var candidate = folder.appendingPathComponent(name).appendingPathExtension(ext)
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path(percentEncoded: false)) {
            candidate = folder.appendingPathComponent("\(name) \(n)").appendingPathExtension(ext)
            n += 1
        }
        return candidate
    }

    private static func compress(_ urls: [URL]) -> URL? {
        guard let first = urls.first else { return nil }
        let name = urls.count == 1 ? first.deletingPathExtension().lastPathComponent : String(localized: "Archive")
        let target = free(name, "zip", in: folder(near: first))
        // `ditto` as Finder's Compress does it: resource forks kept, the item itself (not only its
        // contents) in the archive; several files go in through a folder of their own.
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/ditto")
        let staging: URL?
        if urls.count == 1 {
            staging = nil
            process.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", first.path(percentEncoded: false),
                                 target.path(percentEncoded: false)]
        } else {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                .appendingPathComponent(name)
            // All of them or no archive: one quietly left out would be missed only after its original
            // is deleted. Two of one name from different folders are both in it.
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                for url in urls {
                    try FileManager.default.copyItem(at: url, to: free(url.deletingPathExtension().lastPathComponent, url.pathExtension, in: folder))
                }
            } catch {
                Log.shelf.error("compress failed: \(Log.code(error), privacy: .public)")
                try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
                return nil
            }
            staging = folder.deletingLastPathComponent()
            process.arguments = ["-c", "-k", "--sequesterRsrc", "--keepParent", folder.path(percentEncoded: false),
                                 target.path(percentEncoded: false)]
        }
        defer { if let staging { try? FileManager.default.removeItem(at: staging) } }
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            Log.shelf.error("compress failed: \(Log.code(error), privacy: .public)")
            return nil
        }
        guard process.terminationStatus == 0 else {
            // What it had written so far is no archive.
            try? FileManager.default.removeItem(at: target)
            return nil
        }
        return target
    }

    /// A copy of the picture in `format` (its own when nil), `scale` times its size.
    private static func convert(_ url: URL, to format: ShelfTool.ImageFormat?, scale: CGFloat) -> URL? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let format = format ?? (type(of: url) == .jpeg ? .jpeg : .png)
        // An iPhone's upright photo is stored on its side with a note to turn it: the copy is turned.
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        let isOnItsSide = (5...8).contains(orientation)
        let width = max(1, Int((CGFloat(isOnItsSide ? image.height : image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(isOnItsSide ? image.width : image.height) * scale).rounded()))
        // A JPEG has no transparency: what was clear is white in it, not black.
        let fills = format == .jpeg && ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
        var output = image
        if scale != 1 || orientation != 1 || fills {
            // Only an RGB colour space can be drawn in here: a print's CMYK, or a palette, becomes sRGB.
            let space = image.colorSpace.flatMap { $0.model == .rgb && $0.supportsOutput ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB()
            guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                          bitmapInfo: (fills ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue) else { return nil }
            context.interpolationQuality = .high
            let frame = CGRect(x: 0, y: 0, width: width, height: height)
            if fills {
                context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
                context.fill(frame)
            }
            context.concatenate(upright(orientation, in: frame.size))
            context.draw(image, in: isOnItsSide ? CGRect(x: 0, y: 0, width: height, height: width) : frame)
            guard let drawn = context.makeImage() else { return nil }
            output = drawn
        }
        let name = url.deletingPathExtension().lastPathComponent + (scale != 1 ? " (\(width) × \(height))" : "")
        let target = free(name, format == .png ? "png" : "jpg", in: folder(near: url))
        guard let destination = CGImageDestinationCreateWithURL(target as CFURL, format.type.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, output, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: target)
            return nil
        }
        return target
    }

    /// Turns a picture stored with EXIF `orientation` the right way up, `size` being its size then.
    private static func upright(_ orientation: Int, in size: CGSize) -> CGAffineTransform {
        let (width, height) = (size.width, size.height)
        return switch orientation {
        case 2: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: width, ty: 0)
        case 3: CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: width, ty: height)
        case 4: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: height)
        case 5: CGAffineTransform(a: 0, b: -1, c: -1, d: 0, tx: width, ty: height)
        case 6: CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: height)
        case 7: CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)
        case 8: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: width, ty: 0)
        default: .identity
        }
    }

    private static func mergePDFs(_ urls: [URL]) -> URL? {
        guard urls.count >= 2, let first = urls.first else { return nil }
        let merged = PDFDocument()
        for url in urls {
            // One that cannot be read, or asks for a password: no PDF quietly without it.
            guard let document = PDFDocument(url: url), !document.isLocked else { return nil }
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { return nil }
                merged.insert(page, at: merged.pageCount)
            }
        }
        guard merged.pageCount > 0 else { return nil }
        let target = free(String(localized: "Merged"), "pdf", in: folder(near: first))
        guard merged.write(to: target) else {
            try? FileManager.default.removeItem(at: target)
            return nil
        }
        return target
    }

    private static func move(_ urls: [URL], to folder: URL) -> [URL] {
        urls.compactMap { url in
            // Already there: it stays as it is (a free name for it would be "name 2").
            guard url.deletingLastPathComponent().standardizedFileURL.path != folder.standardizedFileURL.path else { return url }
            let target = free(url.deletingPathExtension().lastPathComponent, url.pathExtension, in: folder)
            do {
                try FileManager.default.moveItem(at: url, to: target)
                return target
            } catch {
                Log.shelf.error("move failed: \(Log.code(error), privacy: .public)")
                return nil
            }
        }
    }
}

nonisolated extension ShelfFiles {
    /// The shelf's own folder, for the files it makes from dropped text, links and pictures.
    static var madeFolder: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("NotchIsland", isDirectory: true)
            .appendingPathComponent("Shelf Files", isDirectory: true)
    }

    /// There is a picture in `data` (only its header is read).
    static func isPicture(_ data: Data) -> Bool {
        CGImageSourceCreateWithData(data as CFData, nil).map { CGImageSourceGetCount($0) > 0 } ?? false
    }

    /// `picture` as PNG data: as it is when it is one already.
    static func png(_ picture: Data) -> Data? {
        if picture.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return picture }
        return NSBitmapImageRep(data: picture)?.representation(using: .png, properties: [:])
    }

    /// A file of the dropped content in `folder` (the shelf's own). File work and, for a picture that
    /// is no PNG, a conversion: not for the main thread.
    static func make(_ content: ShelfContent, in folder: URL? = madeFolder, now: Date = .now) -> URL? {
        guard let folder else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = now.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits).hour(.twoDigits(amPM: .omitted))
            .minute(.twoDigits).second(.twoDigits)).replacingOccurrences(of: ":", with: ".")
            .replacingOccurrences(of: "/", with: "-")
        do {
            switch content {
            case .text(let text):
                let words = text.split(whereSeparator: \.isWhitespace).prefix(6).joined(separator: " ")
                let name = String(words.prefix(40)).replacingOccurrences(of: "/", with: "-")
                    .replacingOccurrences(of: ":", with: "-")
                let url = ShelfTools.free(name.isEmpty ? String(localized: "Text") : name, "txt", in: folder)
                try text.write(to: url, atomically: true, encoding: .utf8)
                return url
            case .link(let link):
                let name = (link.host() ?? String(localized: "Link")).replacingOccurrences(of: "/", with: "-")
                let url = ShelfTools.free(name, "webloc", in: folder)
                let data = try PropertyListSerialization.data(fromPropertyList: ["URL": link.absoluteString],
                                                              format: .xml, options: 0)
                try data.write(to: url, options: .atomic)
                return url
            case .image(let picture):
                guard let data = png(picture) else { return nil }
                let url = ShelfTools.free(String(localized: "Image \(stamp)"), "png", in: folder)
                try data.write(to: url, options: .atomic)
                return url
            }
        } catch {
            Log.shelf.error("could not make a shelf file: \(Log.code(error), privacy: .public)")
            return nil
        }
    }

    /// A file the shelf made itself goes when its entry does (anything else is never touched).
    static func deleteIfMade(_ url: URL) {
        guard isMade(url) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// A file the shelf made itself: one in its own folder.
    private static func isMade(_ url: URL) -> Bool {
        guard let folder = madeFolder else { return false }
        let path = url.standardizedFileURL.deletingLastPathComponent().path(percentEncoded: false)
        return path.trimmingSuffix("/") == folder.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
    }

    /// How long a made file stays after its entry went by being dragged out (`ShelfStore.forget`).
    static let leftLifetime: TimeInterval = 86_400

    /// Its day begins as it is dragged out, however long it was on the shelf: its date is now.
    static func startLeaving(_ url: URL, now: Date = .now) {
        guard isMade(url) else { return }
        try? FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: url.path(percentEncoded: false))
    }

    /// Deletes the files right in `folder` (the shelf's own) older than `leftLifetime` that no entry
    /// points at, where it says its file is or where its bookmark finds it now.
    static func clearLeft(in folder: URL, besides entries: [(item: ShelfItem, bookmark: Data?)], now: Date = .now) {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .creationDateKey, .contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []
        let old = files.filter { file in
            guard file.lastPathComponent != ".DS_Store", let values = try? file.resourceValues(forKeys: keys),
                  values.isRegularFile == true,
                  let changed = [values.creationDate, values.contentModificationDate].compactMap(\.self).max() else { return false }
            return now.timeIntervalSince(changed) > leftLifetime
        }
        guard !old.isEmpty else { return }
        var kept = Set(entries.map { ShelfItem.identity(of: $0.item.url) })
        for entry in entries {
            if let found = ShelfStore.reconcile(entry.item, bookmark: entry.bookmark) { kept.insert(ShelfItem.identity(of: found.item.url)) }
        }
        let left = old.filter { !kept.contains(ShelfItem.identity(of: $0)) }
        guard !left.isEmpty else { return }
        for file in left { try? FileManager.default.removeItem(at: file) }
        Log.shelf.notice("cleared \(left.count, privacy: .public) made file(s) dragged out over a day ago")
    }
}

private extension String {
    nonisolated func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
