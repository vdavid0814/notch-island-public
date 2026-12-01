import AppKit
import PDFKit
import UniformTypeIdentifiers

/// Something dropped on the notch that is not a file: the shelf makes a file of it.
nonisolated enum ShelfContent: Sendable, Equatable {
    case text(String)
    case link(URL)
    /// A picture's PNG data.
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
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for url in urls {
                try? FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(url.lastPathComponent))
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
            Log.shelf.error("compress failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        return process.terminationStatus == 0 ? target : nil
    }

    /// A copy of the picture in `format` (its own when nil), `scale` times its size.
    private static func convert(_ url: URL, to format: ShelfTool.ImageFormat?, scale: CGFloat) -> URL? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let width = max(1, Int((CGFloat(image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(image.height) * scale).rounded()))
        var output = image
        if scale != 1 {
            guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let scaled = context.makeImage() else { return nil }
            output = scaled
        }
        let format = format ?? (type(of: url) == .jpeg ? .jpeg : .png)
        let name = url.deletingPathExtension().lastPathComponent + (scale != 1 ? " (\(width) × \(height))" : "")
        let target = free(name, format == .png ? "png" : "jpg", in: folder(near: url))
        guard let destination = CGImageDestinationCreateWithURL(target as CFURL, format.type.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, output, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? target : nil
    }

    private static func mergePDFs(_ urls: [URL]) -> URL? {
        guard urls.count >= 2, let first = urls.first else { return nil }
        let merged = PDFDocument()
        for url in urls {
            guard let document = PDFDocument(url: url) else { continue }
            for index in 0..<document.pageCount {
                if let page = document.page(at: index) { merged.insert(page, at: merged.pageCount) }
            }
        }
        guard merged.pageCount > 0 else { return nil }
        let target = free(String(localized: "Merged"), "pdf", in: folder(near: first))
        return merged.write(to: target) ? target : nil
    }

    private static func move(_ urls: [URL], to folder: URL) -> [URL] {
        urls.compactMap { url in
            let target = free(url.deletingPathExtension().lastPathComponent, url.pathExtension, in: folder)
            do {
                try FileManager.default.moveItem(at: url, to: target)
                return target
            } catch {
                Log.shelf.error("move failed: \(error.localizedDescription, privacy: .public)")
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

    /// A file of the dropped content in `madeFolder`.
    static func make(_ content: ShelfContent, now: Date = .now) -> URL? {
        guard let folder = madeFolder else { return nil }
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
            case .image(let data):
                let url = ShelfTools.free(String(localized: "Image \(stamp)"), "png", in: folder)
                try data.write(to: url, options: .atomic)
                return url
            }
        } catch {
            Log.shelf.error("could not make a shelf file: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// A file the shelf made itself goes when its entry does (anything else is never touched).
    static func deleteIfMade(_ url: URL) {
        guard let folder = madeFolder else { return }
        let path = url.standardizedFileURL.deletingLastPathComponent().path(percentEncoded: false)
        guard path.trimmingSuffix("/") == folder.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/") else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

private extension String {
    nonisolated func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
