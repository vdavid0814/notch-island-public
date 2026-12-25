import Foundation
import Observation

/// About's bug report or feature request while it is being filled in: its text, and the pictures and
/// videos attached. Kept here, until it is sent or cancelled, and not by its page: a page is let go a
/// minute after it is left (`SettingsPageDeckView.unkeptPagesLinger`), what was typed went with it, and
/// its attachments' copies stayed on the disk for good.
@Observable final class FeedbackForm {
    /// The form being filled in; nil: About shows the two buttons.
    var draft: DiagnosticsFeedback?
    var attachDiagnostics = true
    private(set) var isSending = false
    /// Screenshots and videos attached to the form, ready to send.
    private(set) var media: [DiagnosticsMediaFile] = []
    /// Files being made ready (a video is re-encoded, which takes a few seconds).
    private(set) var preparing: [String] = []
    var mediaFailure: String?

    /// Closed without sending: nothing of it is left, the attachments' copies neither.
    func cancel() {
        DiagnosticsMedia.discard(media)
        clear()
    }

    /// Handed to `deliver`, which sends it or keeps it in the outbox, the attachments with it: either
    /// way no longer the form's. Whether it was sent.
    func send(by deliver: (DiagnosticsFeedback, _ attachDiagnostics: Bool, [DiagnosticsMediaFile]) async -> Bool) async -> Bool {
        guard let draft, draft.isComplete, !isSending else { return false }
        isSending = true
        let delivered = await deliver(draft, attachDiagnostics, media)
        isSending = false
        clear()
        return delivered
    }

    private func clear() {
        draft = nil
        media = []
        mediaFailure = nil
    }

    func remove(_ file: DiagnosticsMediaFile) {
        DiagnosticsMedia.discard([file])
        media.removeAll { $0.id == file.id }
    }

    func add(_ urls: [URL]) {
        mediaFailure = nil
        let room = DiagnosticsMedia.maxFiles - media.count - preparing.count
        if urls.count > room { mediaFailure = "At most \(DiagnosticsMedia.maxFiles) pictures or videos." }
        for url in urls.prefix(max(0, room)) {
            let name = url.lastPathComponent
            preparing.append(name)
            Task {
                do {
                    let file = try await DiagnosticsMedia.prepare(url)
                    attach(file)
                } catch {
                    mediaFailure = error.localizedDescription
                }
                if let index = preparing.firstIndex(of: name) { preparing.remove(at: index) }
            }
        }
    }

    /// A copy made ready, unless the form was closed meanwhile.
    func attach(_ file: DiagnosticsMediaFile) {
        if draft == nil {
            DiagnosticsMedia.discard([file])
        } else {
            media.append(file)
        }
    }
}
