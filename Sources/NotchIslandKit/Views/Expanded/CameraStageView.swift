import SwiftUI

/// The camera grown out of the widget into the island (`ExpandedPage.camera`, larger than the
/// panel) or almost over the whole screen (`ExpandedPage.cameraFull`): the live picture fills the
/// island, under the notch too, and a macOS window's traffic lights sit in its top-leading corner
/// under the notch's band —
///
/// - red: the camera off, back to the panel as it was;
/// - yellow: back to the widget's size on the panel, the camera still on;
/// - green: from the island's size almost over the whole screen, and back.
///
/// The island's outline carries the growth (out of the notch, as every opening); the picture comes
/// in with it from the top, as the content of an opening does.
struct CameraStageView: View {
    let page: ExpandedPage

    @Environment(AppModel.self) private var model
    @State private var viewer = UUID()

    var body: some View {
        let layout = model.layout
        let diameter = (Self.lightDiameter * min(1.2, max(1, layout.factor))).rounded()
        CameraPreview(layer: model.camera.previewLayer)
            .overlay {
                // A faint shade under the lights and down from the notch, so they read over a bright room.
                LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .center)
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .topLeading) {
                HStack(spacing: (diameter * 0.5).rounded()) {
                    CameraLight(kind: .close, diameter: diameter) { model.closeCamera() }
                        .help("Turn the camera off")
                    CameraLight(kind: .shrink, diameter: diameter) { model.showCamera(model.camera.returnPage) }
                        .help("Back to the widget")
                    CameraLight(kind: .enlarge, diameter: diameter) {
                        model.showCamera(page == .cameraFull ? .camera : .cameraFull)
                    }
                    .help(page == .cameraFull ? "Back to the island's size" : "Almost full screen")
                }
                .padding(.leading, Self.lightInset * layout.factor)
                .padding(.top, layout.notch.height + Self.lightInset * 0.6 * layout.factor)
            }
            .overlay {
                if !model.camera.isOn { notRunning }
            }
            .whileShown {
                model.camera.attach(viewer)
                // Grown from a widget that was on: it stays on. Opened straight onto this stage (a
                // reopened island), it turns on again.
                model.camera.turnOn(byClick: false)
            } stop: {
                model.camera.detach(viewer)
            }
    }

    static let lightDiameter: CGFloat = 16
    static let lightInset: CGFloat = 18

    /// Waiting for the camera (or for the user's answer to macOS's question): its symbol, quiet.
    private var notRunning: some View {
        VStack(spacing: 8) {
            Image(systemName: model.camera.isDenied ? "video.slash" : "video")
                .font(.system(size: 30, weight: .semibold))
            Text(model.camera.isDenied ? "NotchIsland may not use the camera" : "Turning the camera on…")
                .font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(.secondary)
        .allowsHitTesting(false)
    }
}
