import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import NotchIslandKit

/// A bug report being filled in is kept when About's page is let go, until it is sent or cancelled.
@MainActor @Suite struct FeedbackFormTests {
    private func attachment() async throws -> DiagnosticsMediaFile {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: url) }
        let context = try #require(CGContext(data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
        #expect(CGImageDestinationFinalize(destination))
        return try await DiagnosticsMedia.prepare(url)
    }

    private func exists(_ file: DiagnosticsMediaFile) -> Bool { FileManager.default.fileExists(atPath: file.path) }

    private func filledIn() -> FeedbackForm {
        let form = FeedbackForm()
        form.draft = DiagnosticsFeedback(kind: .bug)
        form.draft?.title = "Spotlight finds no apps"
        form.draft?.details = "Nothing is listed."
        return form
    }

    @Test func cancelledNothingOfItIsLeft() async throws {
        let form = filledIn(), kept = try await attachment(), removed = try await attachment()
        form.attach(kept)
        form.attach(removed)
        #expect(form.media == [kept, removed] && exists(kept))
        form.remove(removed)
        #expect(form.media == [kept] && !exists(removed))
        form.cancel()
        #expect(form.draft == nil && form.media.isEmpty && !exists(kept))
        // A video ready only after the form was closed.
        let late = try await attachment()
        form.attach(late)
        #expect(form.media.isEmpty && !exists(late))
    }

    @Test(arguments: [true, false]) func sentOrKeptForLaterItIsNoLongerTheForms(delivers: Bool) async throws {
        let form = filledIn(), file = try await attachment()
        defer { DiagnosticsMedia.discard([file]) }
        form.attach(file)
        form.attachDiagnostics = false
        var handed: (DiagnosticsFeedback, Bool, [DiagnosticsMediaFile])?
        let sent = await form.send { feedback, attaches, media in
            #expect(form.isSending)
            handed = (feedback, attaches, media)
            return delivers
        }
        #expect(sent == delivers)
        #expect(handed?.0.title == "Spotlight finds no apps" && handed?.1 == false && handed?.2 == [file])
        #expect(form.draft == nil && form.media.isEmpty && !form.isSending)
        // Its copy is the outbox's now, deleted there once it has gone.
        #expect(exists(file))
    }

    @Test func aFormNotFilledInIsNotSent() async {
        let form = FeedbackForm()
        form.draft = DiagnosticsFeedback(kind: .feature)
        let sent = await form.send { _, _, _ in true }
        #expect(!sent && form.draft != nil)
    }
}
