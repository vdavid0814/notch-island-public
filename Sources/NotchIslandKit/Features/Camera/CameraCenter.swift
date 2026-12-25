import AVFoundation
import AppKit

/// The Mac's camera for the Camera widget (`CameraWidget`) and its larger stages in the island
/// (`CameraStageView`): one capture session, run only while the user has it on *and* a view of it
/// is on screen.
///
/// Every view that shows the camera (the widget, the enlarged island) says so while it is shown
/// (`attach`/`detach`, from `whileShown`): with none left — the island closed, the page switched,
/// the widget removed — the camera stops a moment later (a stage switch hands it from one view to
/// the other within that moment) and is off, so its green light never stays on behind the user.
/// The session starts and stops on a queue of its own: `startRunning` blocks for a few hundred
/// milliseconds while the camera wakes.
@Observable final class CameraCenter {
    /// The user turned it on (and macOS lets it run).
    private(set) var isOn = false
    /// macOS refused the camera (Privacy & Security ▸ Camera).
    private(set) var isDenied = false
    /// The panel's page the camera grew from: yellow and red go back to it.
    var returnPage: ExpandedPage = .home

    /// The session the preview layers show (`CameraPreview`): made at the first On, so nothing of
    /// the camera's stack is loaded (or kept in memory) by a Mac that never turns it on.
    @ObservationIgnored private(set) lazy var session = SessionBox()
    /// The one picture of the session, moved to whichever view shows the camera (`CameraPreview`):
    /// the session rebuilds its capture graph whenever a preview layer is added or taken away, and
    /// rebuilt while running with two layers crossing (the widget's fading out as the island's came
    /// in) it failed and every picture stayed black (seen live). Moving one layer touches nothing.
    @ObservationIgnored private(set) lazy var previewLayer: AVCaptureVideoPreviewLayer = {
        let layer = AVCaptureVideoPreviewLayer(session: session.session)
        layer.videoGravity = .resizeAspectFill
        return layer
    }()
    @ObservationIgnored private var errorObserver: (any NSObjectProtocol)?
    /// The camera in the session.
    @ObservationIgnored private var input: AVCaptureDeviceInput?
    @ObservationIgnored private var restarts = CameraRestarts()
    @ObservationIgnored private var viewers: Set<UUID> = []
    @ObservationIgnored private let release = DelayedAction()
    /// Auto-start already ran in this opening: Off (or red) keeps it off until the island closes.
    @ObservationIgnored private var autoStarted = false
    /// What macOS says of the camera, and the page of System Settings that changes it; tests give their own.
    @ObservationIgnored private let authorization: () -> AVAuthorizationStatus
    @ObservationIgnored private let openPrivacy: @MainActor () -> Void

    /// How long the camera waits for another view of it before it stops: a stage switch (the
    /// widget to the island and back) takes one turn, a close is longer.
    static let releaseDelay: TimeInterval = 0.4

    /// This Mac has a camera (built in or connected): the gallery offers the widget.
    nonisolated static var hasCamera: Bool { _hasCamera }
    nonisolated private static let _hasCamera: Bool = {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified)
        return !discovery.devices.isEmpty
    }()

    init(authorization: @escaping () -> AVAuthorizationStatus = { AVCaptureDevice.authorizationStatus(for: .video) },
         openPrivacy: @escaping @MainActor () -> Void = CameraCenter.openPrivacySettings) {
        self.authorization = authorization
        self.openPrivacy = openPrivacy
    }

    // MARK: Viewers

    /// A view of the camera came on screen.
    func attach(_ id: UUID) {
        viewers.insert(id)
        release.cancel()
    }

    /// A view of the camera left the screen; with none left the camera stops a moment later.
    func detach(_ id: UUID) {
        viewers.remove(id)
        guard viewers.isEmpty else { return }
        release.schedule(after: Self.releaseDelay) { [weak self] in
            guard let self, self.viewers.isEmpty else { return }
            self.autoStarted = false
            self.turnOff()
        }
    }

    /// The widget came on screen with "Turn on when the notch opens": once an opening.
    func autoStart() {
        guard !autoStarted else { return }
        autoStarted = true
        turnOn(byClick: false)
    }

    // MARK: On and off

    func toggle() { isOn ? turnOff() : turnOn() }

    /// - Parameter byClick: the user asked for the camera just now. A camera macOS refuses opens
    ///   System Settings only then: turned on by itself as the notch opens, it came up at every opening.
    func turnOn(byClick: Bool = true) {
        guard !isOn else { return }
        switch authorization() {
        case .authorized:
            start()
        case .notDetermined:
            // macOS asks; the answer comes on a queue of its own.
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isDenied = !granted
                    if granted, !self.viewers.isEmpty { self.start() }
                }
            }
        default:
            isDenied = true
            guard byClick else { return }
            Log.app.notice("camera: access denied; opening Privacy & Security")
            openPrivacy()
        }
    }

    private static func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    func turnOff() {
        guard isOn else { return }
        isOn = false
        let box = session
        Self.queue.async { box.session.stopRunning() }
        Log.app.notice("camera: off")
    }

    private func start() {
        isDenied = false
        restarts = CameraRestarts()
        guard configure() else { return }
        isOn = true
        let box = session
        Self.queue.async { box.session.startRunning() }
        Log.app.notice("camera: on")
        // Turned on with nothing showing it (a click as the island closed): it stops again.
        if viewers.isEmpty { detach(UUID()) }
    }

    /// The system's preferred camera (Continuity Camera when the user picked it), else the first. Picked
    /// at every start: the last one may be gone since (an iPhone, a monitor's), and its session stayed
    /// black until the app quit. The same one still there changes nothing.
    private func configure() -> Bool {
        guard let device = AVCaptureDevice.systemPreferredCamera ?? AVCaptureDevice.default(for: .video) else {
            Log.app.error("camera: no camera to open")
            return false
        }
        if let input, input.device.isConnected, input.device.uniqueID == device.uniqueID { return true }
        guard let new = try? AVCaptureDeviceInput(device: device) else {
            Log.app.error("camera: no camera to open")
            return false
        }
        let capture = session.session
        capture.beginConfiguration()
        if let input { capture.removeInput(input) }
        input = nil
        capture.sessionPreset = .high
        if capture.canAddInput(new) {
            capture.addInput(new)
            input = new
        }
        capture.commitConfiguration()
        guard input != nil else {
            Log.app.error("camera: the camera was not taken")
            return false
        }
        // Mirrored, as a mirror (and FaceTime) shows you.
        if let connection = previewLayer.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = true
        }
        guard errorObserver == nil else { return true }
        // A camera taken by another app, or woken badly: started again while it should run (another
        // one, if it is gone), but not for ever.
        errorObserver = NotificationCenter.default.addObserver(forName: AVCaptureSession.runtimeErrorNotification,
                                                               object: capture, queue: .main) { [weak self] note in
            let error = (note.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription ?? "?"
            MainActor.assumeIsolated {
                guard let self, self.isOn else { return }
                guard self.restarts.admit(at: .now), self.configure() else {
                    Log.app.error("camera: runtime error, turned off: \(error, privacy: .public)")
                    return self.turnOff()
                }
                Log.app.error("camera: runtime error, starting again: \(error, privacy: .public)")
                let box = self.session
                Self.queue.async { box.session.startRunning() }
            }
        }
        return true
    }

    private static let queue = DispatchQueue(label: "notchisland.camera", qos: .userInitiated)

    /// The capture session, handed to the camera's queue to start and stop.
    final class SessionBox: @unchecked Sendable {
        let session = AVCaptureSession()
    }
}

/// How often the camera is started again after an error. One that is gone, or kept by another app,
/// answers each start with the next error: without an end to it the two went on for as long as the
/// camera was on.
nonisolated struct CameraRestarts: Sendable {
    static let limit = 3
    static let window: TimeInterval = 10

    private var times: [Date] = []

    /// Whether to start again now: at most `limit` times within `window`.
    mutating func admit(at now: Date) -> Bool {
        times.removeAll { now.timeIntervalSince($0) >= Self.window }
        guard times.count < Self.limit else { return false }
        times.append(now)
        return true
    }
}
