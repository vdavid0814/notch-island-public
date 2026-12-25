import AppKit
import ImageIO
import Quartz
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// A shelf file's preview under the shelf (a click on it). A picture fits the box whole, exactly its
/// proportions and rounded like the box; beside it there is nothing, only the island's own glass
/// with the blurred backdrop through it (Dec 14, the user's word). Its right-click is the system's
/// picture menu, VisionKit's (Copy Subject, Share Subject…, Copy Image, Share Image…, with all they
/// do). Ask Siri is not in it: VisionKit keeps its visual-intelligence analysis for the system's own
/// apps (Dec 14, measured), and the Quick Look view tried instead showed no menu at all on the
/// island. Any other file is shown by the system's Quick Look view, filling the box.
struct ShelfPreview: View {
    let item: ShelfItem
    let cornerRadius: CGFloat

    @State private var picture: ShelfPicture?
    /// The file is not a picture (or could not be read as one): Quick Look shows it.
    @State private var usesQuickLook = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            if let picture {
                AnalyzedPicture(image: picture.image)
                    .aspectRatio(picture.aspect, contentMode: .fit)
                    .clipShape(shape)
            } else if usesQuickLook {
                QuickLookView(url: item.url)
                    .clipShape(shape)
            }
        }
        .id(item.url)
        .transition(.opacity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: item.url) {
            usesQuickLook = false
            guard let loaded = await ShelfPicture.load(item.url) else {
                picture = nil
                usesQuickLook = true
                return
            }
            picture = loaded
        }
    }
}

/// A picture read for the preview: upright, large enough for the box on a Retina screen.
struct ShelfPicture: @unchecked Sendable {
    let image: CGImage

    var aspect: CGFloat { CGFloat(image.width) / CGFloat(max(1, image.height)) }

    /// Off the main thread: decoding a large photo takes a while. Nil for a file that is not a
    /// picture.
    @concurrent nonisolated static func load(_ url: URL) async -> ShelfPicture? {
        guard (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)?.conforms(to: .image) == true,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceShouldCacheImmediately: true,
                  kCGImageSourceThumbnailMaxPixelSize: 2400,
              ] as CFDictionary), image.width > 0, image.height > 0 else { return nil }
        return ShelfPicture(image: image)
    }
}

/// The picture, fitted, with VisionKit's overlay on it: Live Text, subjects and the system's picture
/// menu on a right-click.
private struct AnalyzedPicture: NSViewRepresentable {
    let image: CGImage

    func makeNSView(context: Context) -> AnalyzedPictureView { AnalyzedPictureView() }

    func updateNSView(_ view: AnalyzedPictureView, context: Context) { view.show(image) }

    static func dismantleNSView(_ view: AnalyzedPictureView, coordinator: ()) { view.stop() }
}

final class AnalyzedPictureView: NSView, ImageAnalysisOverlayViewDelegate {
    private let imageView = NSImageView()
    private let overlay = ImageAnalysisOverlayView()
    private var shown: CGImage?
    private var analysis: Task<Void, Never>?
    private var rightClickMonitor: Any?
    /// The app was made active for the menu (see `rightClicked`); it steps back once it closes.
    private var activatedForMenu = false

    private static let analyzer = ImageAnalyzer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.animates = false
        imageView.frame = bounds
        imageView.autoresizingMask = [.width, .height]
        addSubview(imageView)
        overlay.frame = bounds
        overlay.autoresizingMask = [.width, .height]
        overlay.trackingImageView = imageView
        overlay.preferredInteractionTypes = .automatic
        overlay.delegate = self
        addSubview(overlay)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show(_ image: CGImage) {
        guard image !== shown else { return }
        shown = image
        imageView.image = NSImage(cgImage: image, size: .zero)
        overlay.analysis = nil
        analysis?.cancel()
        analysis = Task { [weak self] in
            let configuration = ImageAnalyzer.Configuration([.text, .machineReadableCode, .visualLookUp])
            let result = try? await Self.analyzer.analyze(image, orientation: .up, configuration: configuration)
            guard let self, !Task.isCancelled, self.shown === image else { return }
            self.overlay.analysis = result
        }
    }

    func stop() {
        analysis?.cancel()
        analysis = nil
        if let rightClickMonitor { NSEvent.removeMonitor(rightClickMonitor) }
        rightClickMonitor = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            stop()
        } else if rightClickMonitor == nil {
            rightClickMonitor = NSEvent.addLocalMonitorForEvents(matching: .rightMouseDown) { [weak self] event in
                self?.rightClicked(event)
                return event
            }
        }
    }

    /// The system's menu is tracked by AppKit's menu loop, which followed the pointer a second late
    /// while the app was not active (the island's own menus poll the pointer instead,
    /// `IslandMenu`). The right-click on the picture is the user asking for it, so the app is
    /// made active for it, as the assistant is for its field.
    private func rightClicked(_ event: NSEvent) {
        guard event.window === window, !NSApp.isActive,
              bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        activatedForMenu = true
        NSApp.activate()
    }

    // MARK: ImageAnalysisOverlayViewDelegate

    func contentsRect(for overlayView: ImageAnalysisOverlayView) -> CGRect {
        // The picture's own rect inside the fitted image view, unit coordinates.
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0,
              bounds.width > 0, bounds.height > 0 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        let fit = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = CGSize(width: image.size.width * fit / bounds.width, height: image.size.height * fit / bounds.height)
        return CGRect(x: (1 - size.width) / 2, y: (1 - size.height) / 2, width: size.width, height: size.height)
    }

    func overlayView(_ overlayView: ImageAnalysisOverlayView, didClose menu: NSMenu) {
        guard activatedForMenu else { return }
        activatedForMenu = false
        // A chosen item may have opened a window of its own (the share sheet, Look Up): the app
        // stays active for it. Otherwise the app in front before the click gets the keyboard back.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard NSApp.isActive else { return }
            let others = NSApp.windows.filter { window in
                // By their names alone: a popover is a panel at the island's own level. (A closed one is still
                // in the list, out of sight.)
                window.isVisible && window !== self.window
                    && ["Sharing", "LookUp", "Popover"].contains { window.className.contains($0) }
            }
            if others.isEmpty, NSApp.keyWindow == nil || NSApp.keyWindow === self.window { NSApp.deactivate() }
        }
    }

    isolated deinit {
        analysis?.cancel()
        if let rightClickMonitor { NSEvent.removeMonitor(rightClickMonitor) }
    }
}

/// The system's Quick Look view for a file that is not a picture (a PDF, a text, a film…).
private struct QuickLookView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .compact) ?? QLPreviewView()
        view.shouldCloseWithWindow = false
        view.autostarts = false
        view.previewItem = url as NSURL
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        if (view.previewItem as? NSURL) as URL? != url { view.previewItem = url as NSURL }
    }

    static func dismantleNSView(_ view: QLPreviewView, coordinator: ()) {
        view.close()
    }
}
