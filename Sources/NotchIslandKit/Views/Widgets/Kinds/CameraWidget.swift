import AVFoundation
import SwiftUI

/// The Camera widget: off, a control as Screen Recording is (the camera symbol, its name and On or
/// Off; a click turns it on). On, the camera's live picture fills the widget, cut to its outline,
/// with a small Off button and the green button that grows it to fill the island
/// (`CameraStageView`). With "Turn on when the notch opens" it comes on by itself as the island
/// opens, once an opening.
struct CameraWidget: View {
    let widget: IslandWidget
    let room: WidgetRoom

    @Environment(AppModel.self) private var model
    @Environment(\.isWidgetPreview) private var isPreview
    @State private var viewer = UUID()

    static func autoStarts(_ widget: IslandWidget) -> Bool { widget.config.autoStart == true }

    /// The live picture here: on, and not grown into the island meanwhile.
    private var showsLive: Bool {
        !isPreview && model.camera.isOn && !model.island.page.isCamera
    }

    var body: some View {
        ZStack {
            ControlWidget(control: .camera, widget: widget, room: room)
                .opacity(showsLive ? 0 : 1)
                .allowsHitTesting(!showsLive)
            if showsLive {
                live
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(Motion.content, value: showsLive)
        .whileShown {
            guard !isPreview else { return }
            model.camera.attach(viewer)
            if Self.autoStarts(widget) { model.camera.autoStart() }
        } stop: {
            if !isPreview { model.camera.detach(viewer) }
        }
    }

    /// The picture over the whole widget, with its two lights.
    private var live: some View {
        let outer = room.outer
        return CameraPreview(layer: model.camera.previewLayer)
            .frame(width: outer.width, height: outer.height)
            .clipShape(UnevenRoundedRectangle(cornerRadii: room.corners, style: .continuous))
            .overlay {
                CameraLights(room: room, isRound: WidgetMetrics.isRound(widget)) { model.camera.turnOff() } enlarge: { model.showCamera(.camera) }
            }
            .frame(width: room.width, height: room.height)
    }
}

/// Off and the green button over the picture: in its top corners, concentric with them (on one row, in
/// the middle of its round ends); on one cell side by side, as a window has them.
struct CameraLights: View {
    let room: WidgetRoom
    let isRound: Bool
    let turnOff: () -> Void
    let enlarge: () -> Void

    var body: some View {
        let outer = room.outer
        let light = isRound ? 12 : CameraLight.size(for: outer)
        HStack(spacing: 4) {
            CameraLight(kind: .close, diameter: light, action: turnOff)
                .help("Turn the camera off")
                .padding(.leading, isRound ? 0 : inset(room.corners.topLeading, light))
            if !isRound { Spacer(minLength: 0) }
            CameraLight(kind: .enlarge, diameter: light, action: enlarge)
                .help("Make the camera larger")
                .padding(.trailing, isRound ? 0 : inset(room.corners.topTrailing, light))
        }
        .padding(.top, isRound ? 6 : inset(room.corners.topLeading, light))
        .frame(width: outer.width, height: outer.height, alignment: .top)
    }

    private func inset(_ radius: CGFloat, _ light: CGFloat) -> CGFloat {
        ConcentricGeometry.cornerInset(radius: radius, part: light, padding: 0, closest: 8)
    }
}

/// A round button in the colours of a macOS window's traffic lights: red closes, yellow makes it
/// smaller, green larger. Its symbol shows always, as it does in the island (no window title bar
/// to hover first).
struct CameraLight: View {
    enum Kind { case close, shrink, enlarge }

    let kind: Kind
    let diameter: CGFloat
    let action: () -> Void

    @State private var isHovering = false

    /// macOS's own traffic-light colours.
    static let red = Color(red: 1.0, green: 0.37, blue: 0.34)
    static let yellow = Color(red: 1.0, green: 0.74, blue: 0.18)
    static let green = Color(red: 0.16, green: 0.79, blue: 0.25)

    /// Large enough to hit in a small widget, never larger than a window's light by much.
    static func size(for widget: CGSize) -> CGFloat {
        min(22, max(16, min(widget.width, widget.height) * 0.16)).rounded()
    }

    private var color: Color {
        switch kind {
        case .close: Self.red
        case .shrink: Self.yellow
        case .enlarge: Self.green
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(color)
                Circle().strokeBorder(.black.opacity(0.18), lineWidth: 0.5)
                glyph
                    .foregroundStyle(.black.opacity(isHovering ? 0.72 : 0.55))
            }
            .frame(width: diameter, height: diameter)
            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            .contentShape(.circle)
        }
        .buttonStyle(CameraLightPress())
        .onHover { isHovering = $0 }
        .accessibilityLabel(label)
    }

    @ViewBuilder private var glyph: some View {
        let points = diameter * 0.5
        switch kind {
        case .close:
            Image(systemName: "xmark").font(.system(size: points * 0.9, weight: .bold))
        case .shrink:
            Image(systemName: "minus").font(.system(size: points, weight: .heavy))
        case .enlarge:
            // The window's green light: two triangles pointing away from each other, corner to corner.
            ZoomGlyph().frame(width: points, height: points)
        }
    }

    private var label: String {
        switch kind {
        case .close: String(localized: "Close camera")
        case .shrink: String(localized: "Smaller")
        case .enlarge: String(localized: "Larger")
        }
    }
}

/// The green light's mark: two filled triangles in opposite corners, as macOS draws it.
nonisolated private struct ZoomGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width, h = rect.height
        let gap = w * 0.12
        // Top-left triangle.
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.72 - gap, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.72 - gap))
        path.closeSubpath()
        // Bottom-right triangle.
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - w * 0.72 + gap, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - h * 0.72 + gap))
        path.closeSubpath()
        return path
    }
}

/// Pressed, a light dims a little, as a window's does.
private struct CameraLightPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.12 : 0)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.18), value: configuration.isPressed)
    }
}

/// The camera's live picture, filling its view (cropped to it, mirrored as a mirror is): the one
/// preview layer (`CameraCenter.previewLayer`), which the render server draws, so the island's
/// SwiftUI does no work per frame. The view made last takes the layer; the one it leaves (fading
/// out) is black meanwhile.
struct CameraPreview: NSViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer

    func makeNSView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.adopt(layer)
        return view
    }

    func updateNSView(_ view: PreviewView, context: Context) {}

    static func dismantleNSView(_ view: PreviewView, coordinator: ()) {
        view.release()
    }

    final class PreviewView: NSView {
        private weak var preview: AVCaptureVideoPreviewLayer?

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer = CALayer()
            layer?.backgroundColor = NSColor.black.cgColor
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        func adopt(_ preview: AVCaptureVideoPreviewLayer) {
            self.preview = preview
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            // Moved, not copied: taken from the view that had it.
            preview.removeFromSuperlayer()
            layer?.addSublayer(preview)
            preview.frame = bounds
            CATransaction.commit()
        }

        /// Gives the layer up only if it is still here (a newer view may have taken it).
        func release() {
            guard let preview, preview.superlayer === layer else { return }
            preview.removeFromSuperlayer()
        }

        override func layout() {
            super.layout()
            guard let preview, preview.superlayer === layer else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            preview.frame = bounds
            CATransaction.commit()
        }
    }
}
