import Foundation
import ScreenCaptureKit
import Testing
@testable import NotchIslandKit

// What becomes of a report that did not go (or only half), of macOS's own reports, of an update
// check without a network, and of an anchored window's copy that macOS stopped.

@Suite struct DiagnosticsOutboxTests {
    private func file(_ name: String) -> URL { URL(fileURLWithPath: "/outbox/\(name).json") }

    private func envelope(media: [DiagnosticsMediaFile]) -> DiagnosticsEnvelope {
        var envelope = DiagnosticsEnvelope(kind: .bug, reason: nil, sender: "Béla", installID: "abc", facts: [], findings: [],
                                           feedback: DiagnosticsFeedback(kind: .bug, title: "T", details: "D"),
                                           files: [.init(name: "report.txt", text: "x")])
        envelope.media = media
        return envelope
    }

    private func picture(_ name: String) -> DiagnosticsMediaFile {
        DiagnosticsMediaFile(name: name, path: "/x/\(name)", contentType: "image/png", bytes: 1, isVideo: false)
    }

    @Test func aFullOutboxNeverLetsGoOfPicturesThatDidNotGo() {
        let waiting = [(file: file("1"), hasMedia: true), (file: file("2"), hasMedia: false), (file: file("3"), hasMedia: false),
                       (file: file("4"), hasMedia: true), (file: file("5"), hasMedia: false)]
        #expect(DiagnosticsCenter.overflow(waiting, limit: 2) == [file("2")])
        #expect(DiagnosticsCenter.overflow(waiting, limit: 3).isEmpty)
        #expect(DiagnosticsCenter.overflow(Array(repeating: (file: file("1"), hasMedia: true), count: 20), limit: 8).isEmpty)
    }

    @Test func onlyThePicturesThatDidNotGoAreLeftForThePostedReport() throws {
        let one = picture("one.png"), two = picture("two.png")
        let sent = envelope(media: [one, two])
        #expect(sent.remainder([], postedIn: "77") == nil)
        let left = try #require(sent.remainder([two], postedIn: "77"))
        // The same delivery (its file in the outbox is written over), without the report again.
        #expect(left.id == sent.id && left.created == sent.created)
        #expect(left.media == [two] && left.files.isEmpty && left.postedIn == "77")
        // A plain channel has no thread, and the report is posted all the same.
        #expect(sent.remainder([two], postedIn: nil)?.postedIn == "")
        // Reports that waited before this was known are whole ones.
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(sent)) as? [String: Any])
        object["postedIn"] = nil
        let old = try JSONDecoder().decode(DiagnosticsEnvelope.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.postedIn == nil && old.media == sent.media)
    }

    @Test func aRefusalIsNotARateLimitOrAServerInTrouble() {
        typealias Failure = DiagnosticsUploader.Failure
        #expect(Failure.status(400, "").isRefusal && Failure.status(404, "").isRefusal && Failure.status(413, "").isRefusal)
        #expect(!Failure.status(500, "").isRefusal && !Failure.status(408, "").isRefusal && !Failure.status(0, "").isRefusal)
        #expect(!Failure.rateLimited(retryAfter: 5).isRefusal)
    }
}

@Suite struct SystemReportsCarriedTests {
    @Test func onlyTheAttachedReportsAndTheOnesThatNeverCanBeAreDoneWith() {
        var section = DiagnosticsReport.Section(DiagnosticsSystemReports.title)
        section.add("Waiting", "5")
        section.add("system-1-hang.json", "Main thread hung 2.40 s\n  NotchIsland +0x10")
        section.add("system-2-cpu.json", "CPU exception\n  (too large to attach)")
        section.add("system-3-hang.json", "unreadable")
        section.add("system-4-hang.json", "Main thread hung 1.10 s")
        let report = DiagnosticsReport(sections: [section], attachments: [
            .init(name: "log.txt", text: ""), .init(name: "NotchIsland.ips", text: ""), .init(name: "system-4-hang.json", text: "{}"),
        ])
        #expect(DiagnosticsSystemReports.carried(by: report) == ["system-4-hang.json", "system-2-cpu.json", "system-3-hang.json"])
    }

    @Test func aReportIsAttachedWholeOrNotAtAll() {
        #expect(DiagnosticsSystemReports.attachment("system-a.json", Data("{\"a\":1}".utf8))?.text == "{\"a\":1}")
        #expect(DiagnosticsSystemReports.attachment("system-b.json", Data(count: DiagnosticsSystemReports.perFile + 1)) == nil)
    }

    @Test func aReportThatCannotBeReadIsToldSo() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("system-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for index in 0..<6 { try Data("{}".utf8).write(to: folder.appendingPathComponent("system-\(index)-hang.json")) }
        let (section, attachments, _) = DiagnosticsSystemReports.collect(in: folder)
        #expect(attachments.isEmpty)
        // One report's worth at a time: the newest, the others with the next.
        #expect(section.entries.map(\.key) == ["Waiting", "system-2-hang.json", "system-3-hang.json", "system-4-hang.json", "system-5-hang.json"])
        #expect(section.entries[0].value.hasPrefix("6 ("))
    }
}

@Suite struct CrashReportImagesTests {
    /// The second binary has no UUID: the third's frames stay the third's.
    @Test func aBinaryWithoutAUUIDKeepsItsPlace() throws {
        let ips = """
        {"app_name":"NotchIsland","app_version":"0.9.5","build_version":"61"}
        {"exception":{"type":"EXC_CRASH"},"faultingThread":0,
         "threads":[{"frames":[{"imageOffset":16,"imageIndex":0},{"imageOffset":32,"imageIndex":1},{"imageOffset":48,"imageIndex":2},{"imageOffset":64,"imageIndex":3}]}],
         "usedImages":[{"base":1000,"size":10,"uuid":"AAAA","name":"first"},{"base":2000,"size":10,"name":"nameless"},{"base":3000,"size":10,"uuid":"CCCC","name":"third"}]}
        """
        let crash = try #require(NativeCrash.ips(ips))
        #expect(crash.threads[0].frames.map(\.imageUUID) == ["aaaa", "cccc"])
        #expect(crash.threads[0].frames.map(\.instructionAddress) == [1016, 3048])
        #expect(crash.images.map(\.name) == ["first", "third"])
    }
}

@Suite struct LoggedNamesTests {
    @Test func aBannersHeadphonesAreLoggedWithoutTheirName() {
        var info = AirPodsInfo(name: "Anna’s AirPods Pro", model: .airPodsPro, left: 80, right: 79, chargingCase: 86, single: nil)
        #expect("\(info)" == "airPodsPro L 80% R 79% case 86%")
        // As the log writes a banner and the island's transitions.
        #expect(String(describing: IslandPresentation.banner(.airPods(info))).contains("airPodsPro L 80%"))
        #expect(!String(describing: IslandPresentation.banner(.airPods(info))).contains("Anna"))
        info.listeningMode = .transparency
        #expect("\(info)".hasSuffix("transparency"))
    }

    @Test func anErrorIsLoggedByItsNumberNotItsWords() {
        let missing = URL(fileURLWithPath: "/nowhere/Divorce.pdf")
        var caught: (any Error)?
        do { try FileManager.default.moveItem(at: missing, to: missing.appendingPathExtension("x")) } catch { caught = error }
        let line = caught.map(Log.code) ?? ""
        #expect(line.hasPrefix("NSCocoaErrorDomain ") && !line.contains("Divorce") && !line.contains("nowhere"))
    }
}

@MainActor @Suite struct UpdateCheckTests {
    private func release(_ version: String) -> AppUpdater.Release {
        .init(version: version, diskImage: URL(string: "https://example.invalid/NotchIsland.dmg")!, notes: "")
    }

    @Test func aReleaseFoundIsNotTheLastOneLookedFor() {
        let found = release("0.9.6")
        #expect(AppUpdater.looksAgain(from: .available(found), isDemo: false))
        #expect(!AppUpdater.looksAgain(from: .available(found), isDemo: true))
        #expect(AppUpdater.looksAgain(from: .idle, isDemo: false) && AppUpdater.looksAgain(from: .failed(""), isDemo: false))
        #expect(!AppUpdater.looksAgain(from: .downloading(found, progress: nil), isDemo: false))
        #expect(!AppUpdater.looksAgain(from: .differentSigner(found, staged: URL(fileURLWithPath: "/x")), isDemo: false))
    }

    @Test func aCheckThatFailsKeepsTheReleaseFoundBefore() {
        let found = release("0.9.6"), newer = release("0.9.7")
        #expect(AppUpdater.state(after: nil, current: "0.9.5", found: found) == .available(found))
        #expect(AppUpdater.state(after: newer, current: "0.9.5", found: found) == .available(newer))
        #expect(AppUpdater.state(after: release("0.9.5"), current: "0.9.5", found: found) == .upToDate("0.9.5"))
        if case .failed = AppUpdater.state(after: nil, current: "0.9.5", found: nil) {} else { Issue.record("not failed") }
    }
}

@Suite struct AnchorStopTests {
    /// Only "Stop Sharing" gives the live copy up; anything else that ends the stream starts it again.
    @Test func onlyTheUserEndsTheCopyForGood() {
        #expect(StopWatch.isByUser(SCStreamError(.userStopped)))
        #expect(!StopWatch.isByUser(SCStreamError(.failedApplicationConnectionInterrupted)))
        #expect(!StopWatch.isByUser(SCStreamError(.systemStoppedStream)))
        #expect(!StopWatch.isByUser(URLError(.timedOut)))
    }
}
