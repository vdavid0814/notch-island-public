import AppKit
import ImageIO
import Photos

/// The pictures in Siri's answers, which Siri AI does not hand over through Accessibility (only
/// its icons): a picture it shows of something (the Moon) is Wikipedia's for that title; a photo it
/// found is looked up in the library by the date it reads out ("2026. Jul 8. at 20:20").
///
/// Wikipedia is asked only for the picture's title, never the question. The library is read on
/// this Mac only, once the user has allowed it (asked from the answer, not before).
@MainActor final class SiriPictures {
    static let shared = SiriPictures()

    private var pictures: [String: NSImage] = [:]
    /// Titles Wikipedia has no picture for.
    private var missing: Set<String> = []
    private var release: Task<Void, Never>?

    /// How long the pictures stay after Siri closed.
    static let keepDuration: Duration = .seconds(60)

    /// Siri closed: its answer is gone, and the pictures go a while later (they stayed for as long
    /// as the app ran, each as large as Wikipedia has it). Nothing waits when there are none.
    func siriClosed() {
        release?.cancel()
        release = nil
        guard !pictures.isEmpty || !missing.isEmpty else { return }
        release = Task { [weak self] in
            try? await Task.sleep(for: Self.keepDuration, tolerance: .seconds(10))
            guard !Task.isCancelled else { return }
            self?.forget()
        }
    }

    /// Siri opened: what is here stays while it is open.
    func siriOpened() {
        release?.cancel()
        release = nil
    }

    /// Every picture let go (NotchIsland's Spotlight switched off).
    func forget() {
        pictures = [:]
        missing = []
        release?.cancel()
        release = nil
    }

    // MARK: Pictures of things

    /// Wikipedia's picture for `title`, as large as it is drawn (`slot`, in pixels, filled), kept
    /// until a while after Siri closed.
    func picture(_ title: String, filling slot: CGSize) async -> NSImage? {
        let key = "web:\(Int(slot.width))×\(Int(slot.height)):\(title)"
        if let image = pictures[key] { return image }
        guard !missing.contains(title) else { return nil }
        switch await Self.wikipediaPicture(title, filling: slot) {
        case .found(let image):
            pictures[key] = image
            return image
        case .none:
            missing.insert(title)
            return nil
        case .unreachable:
            // Offline, or no answer in time: looked for again the next time it is shown.
            return nil
        }
    }

    nonisolated private enum Lookup { case found(NSImage), none, unreachable }

    @concurrent private static func wikipediaPicture(_ title: String, filling slot: CGSize) async -> Lookup {
        let path = title.replacingOccurrences(of: " ", with: "_")
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? title
        guard let summary = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(path)") else { return .none }
        var request = URLRequest(url: summary, timeoutInterval: 8)
        request.setValue("NotchIsland (macOS)", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request) else { return .unreachable }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { return status == 404 ? .none : .unreachable }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let thumbnail = (json["originalimage"] ?? json["thumbnail"]) as? [String: Any],
              let source = thumbnail["source"] as? String,
              let url = URL(string: source.replacingOccurrences(of: "http://", with: "https://")) else { return .none }
        guard let (bytes, answer) = try? await URLSession.shared.data(from: url),
              (answer as? HTTPURLResponse)?.statusCode == 200 else { return .unreachable }
        return image(from: bytes, filling: slot).map { .found($0) } ?? .none
    }

    /// The picture decoded here, off the main thread, no larger than it is drawn: a 6000-pixel
    /// photograph of the Moon was kept whole (~140 MB) and decoded as it was first drawn. What
    /// ImageIO does not read (a drawing) is taken as it is.
    nonisolated static func image(from data: Data, filling slot: CGSize) -> NSImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = properties[kCGImagePropertyPixelHeight] as? CGFloat, width > 0, height > 0 else { return NSImage(data: data) }
        // Lying on its side in the file (5…8): its sides are the other way round as drawn.
        let isTurned = (properties[kCGImagePropertyOrientation] as? Int ?? 1) > 4
        let size = isTurned ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide(of: size, filling: slot),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return NSImage(data: data) }
        return NSImage(cgImage: image, size: CGSize(width: image.width, height: image.height))
    }

    /// The longest side of a picture of `size` once it just fills `slot` both ways (pixels): never
    /// more than it has.
    nonisolated static func longestSide(of size: CGSize, filling slot: CGSize) -> CGFloat {
        let scale = min(max(slot.width / size.width, slot.height / size.height), 1)
        return (max(size.width, size.height) * scale).rounded(.up)
    }

    // MARK: Photos

    /// The library may be read.
    var photosAllowed: Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return status == .authorized || status == .limited
    }

    /// Not asked yet (the answer offers to).
    var photosUndecided: Bool { PHPhotoLibrary.authorizationStatus(for: .readWrite) == .notDetermined }

    func allowPhotos() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return status == .authorized || status == .limited
    }

    /// The photo Siri describes, `side` pixels square, kept until a while after Siri closed.
    func photo(_ photo: SiriPhoto, side: CGFloat) async -> NSImage? {
        let key = "photo:\(Int(side)):\(photo.label)"
        if let image = pictures[key] { return image }
        guard photosAllowed, let image = await Self.libraryPhoto(photo, side: side) else { return nil }
        pictures[key] = image
        return image
    }

    /// Off the main thread, the search included: the library is a database of its own process, and
    /// up to twelve photos are looked up at once.
    @concurrent private static func libraryPhoto(_ photo: SiriPhoto, side: CGFloat) async -> NSImage? {
        guard let asset = asset(for: photo) else { return nil }
        return await thumbnail(of: asset, side: side)
    }

    /// The asset taken in the minute Siri reads out (a video when it says a duration, a favourite
    /// when it says so).
    nonisolated static func asset(for photo: SiriPhoto) -> PHAsset? {
        guard let minute = date(in: photo.label) else { return nil }
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate < %@",
                                        minute as NSDate, minute.addingTimeInterval(60) as NSDate)
        let found = PHAsset.fetchAssets(with: options)
        var candidates: [PHAsset] = []
        found.enumerateObjects { asset, _, _ in candidates.append(asset) }
        let kind: PHAssetMediaType = photo.isVideo ? .video : .image
        return candidates.first { $0.mediaType == kind && $0.isFavorite == photo.isFavourite }
            ?? candidates.first { $0.mediaType == kind } ?? candidates.first
    }

    /// "2026. Jul 8. at 20:20" (and "Jul 8, 2026 at 8:20 PM", "8 Jul 2026 at 20:20"): that minute, in this Mac's time zone.
    nonisolated static func date(in label: String) -> Date? {
        let time = #"(\d{1,2}):(\d{2})(?:\s*([AaPp])\.?[Mm]\b)?"#
        let patterns = [#"(\d{4})\.\s*(\p{L}+)\.?\s*(\d{1,2})\.?\s*(?:at\s*)?"# + time,
                        #"(\p{L}+)\.?\s+(\d{1,2}),?\s+(\d{4}),?\s+(?:at\s+)?"# + time,
                        #"(\d{1,2})\.?\s+(\p{L}+)\.?,?\s+(\d{4}),?\s+(?:at\s+)?"# + time]
        for (index, pattern) in patterns.enumerated() {
            guard let regex = Patterns.compiled(pattern),
                  let match = regex.firstMatch(in: label, range: NSRange(label.startIndex..., in: label)) else { continue }
            func group(_ i: Int) -> String { Range(match.range(at: i), in: label).map { String(label[$0]) } ?? "" }
            let (year, monthName, day) = switch index {
            case 0: (group(1), group(2), group(3))
            case 1: (group(3), group(1), group(2))
            default: (group(3), group(2), group(1))
            }
            guard let month = month(named: monthName) else { continue }
            var parts = DateComponents()
            parts.year = Int(year)
            parts.month = month
            parts.day = Int(day)
            parts.hour = Int(group(4)).map { hour in
                // 12 AM is midnight, 12 PM noon.
                group(6).isEmpty || hour > 12 ? hour : hour % 12 + (group(6).lowercased() == "p" ? 12 : 0)
            }
            parts.minute = Int(group(5))
            return Calendar.current.date(from: parts)
        }
        return nil
    }

    nonisolated private static func month(named name: String) -> Int? {
        let wanted = name.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        for identifier in [Locale.current.identifier, "en_US", "hu_HU"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: identifier)
            for symbols in [formatter.shortMonthSymbols, formatter.monthSymbols, formatter.shortStandaloneMonthSymbols] {
                if let index = symbols?.firstIndex(where: { $0.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) == wanted }) {
                    return index + 1
                }
            }
        }
        return nil
    }

    nonisolated private static func thumbnail(of asset: PHAsset, side: CGFloat) async -> NSImage? {
        await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true
            options.isSynchronous = false
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: side, height: side),
                                                  contentMode: .aspectFill, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    /// The photo in Photos.
    func openPhotos() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Photos") {
            NSWorkspace.shared.open(url)
        }
    }
}
