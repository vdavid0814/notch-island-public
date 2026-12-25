import AppKit
import Foundation
import Testing
@testable import NotchIslandKit

/// One press, one effect: the buttons whose command got lost, or went twice.
@MainActor @Suite(.serialized) struct AdapterPressTests {
    /// The adapter's child, made up: it prints the lines put into `feed` and writes down the commands it
    /// is sent. No player hears of them.
    final class FakePlayer {
        let folder: URL
        let source: MediaRemoteAdapterSource
        private(set) var shown: NowPlayingSnapshot?

        init() throws {
            folder = FileManager.default.temporaryDirectory.appendingPathComponent("AdapterPressTests-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let installation = AdapterInstallation(directory: folder)
            try Data().write(to: folder.appendingPathComponent("feed"))
            try Data().write(to: folder.appendingPathComponent("sent"))
            try #"""
            my ($framework, $command, @rest) = @ARGV;
            my $folder = $0; $folder =~ s{/[^/]*$}{};
            if ($command eq 'stream') {
                $| = 1;
                open my $feed, '<', "$folder/feed" or exit 1;
                while (1) {
                    while (my $line = <$feed>) { print $line }
                    seek $feed, 0, 1;
                    select undef, undef, undef, 0.02;
                }
            }
            open my $sent, '>>', "$folder/sent" or exit 1;
            print $sent join(' ', $command, @rest) . "\n";
            """#.write(to: installation.scriptURL, atomically: true, encoding: .utf8)
            source = MediaRemoteAdapterSource(installation: installation)
            source.onEvent = { [weak self] event in
                if case .nowPlaying(let snapshot) = event { self?.shown = snapshot }
            }
        }

        func report(_ line: String) throws {
            let feed = try FileHandle(forWritingTo: folder.appendingPathComponent("feed"))
            try feed.seekToEnd()
            try feed.write(contentsOf: Data((line + "\n").utf8))
            try feed.close()
        }

        var sent: [String] {
            ((try? String(contentsOf: folder.appendingPathComponent("sent"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        }

        func sent(_ count: Int) async -> [String] {
            for _ in 0..<250 where sent.count < count { try? await Task.sleep(for: .milliseconds(20)) }
            return sent
        }

        /// A song playing, reported.
        func play() async throws {
            source.start()
            try report(#"{"type":"data","diff":false,"payload":{"title":"One","artist":"A","bundleIdentifier":"org.videolan.vlc","uniqueIdentifier":"1","duration":600,"elapsedTime":60,"playbackRate":1,"playing":true}}"#)
            for _ in 0..<250 where shown == nil { try? await Task.sleep(for: .milliseconds(20)) }
            try #require(shown?.isPlaying == true)
        }

        func end() {
            source.stop()
            try? FileManager.default.removeItem(at: folder)
        }
    }

    @Test func pausedAndPlayedAgainBeforeThePlayerAnswers() async throws {
        let player = try FakePlayer()
        defer { player.end() }
        try await player.play()
        player.source.send(.togglePlayPause)
        #expect(player.shown?.isPlaying == false)
        // The player has said nothing yet: the second press is not a second pause. (Nothing is waited for in between: later
        // than `quickPress` it would be one. So the two commands' children may end in either order.)
        player.source.send(.togglePlayPause)
        #expect(player.shown?.isPlaying == true)
        #expect(await player.sent(2).sorted() == ["send 0", "send 1"])
    }

    @Test func aPauseThePlayerDidNotTakeIsNotForgottenByNext() async throws {
        let player = try FakePlayer()
        defer { player.end() }
        try await player.play()
        player.source.send(.togglePlayPause)
        _ = await player.sent(1)
        try player.report(#"{"type":"data","diff":true,"payload":{"playing":true}}"#)
        try await Task.sleep(for: .milliseconds(400))
        player.source.send(.next)
        #expect(player.shown?.isPlaying == true)
        _ = await player.sent(2)
        player.source.send(.togglePlayPause)
        #expect(await player.sent(3) == ["send 1", "send 4", "send 1"])
    }

    @Test func withNoStreamThePressesStillAlternateAndNextGoesOnce() async throws {
        let player = try FakePlayer()
        defer { player.end() }
        try await player.play()
        player.source.setSuspended(true)
        player.source.send(.togglePlayPause)
        _ = await player.sent(1)
        try await Task.sleep(for: .milliseconds(700))
        player.source.send(.togglePlayPause)
        #expect(await player.sent(2) == ["send 1", "send 0"])
        player.source.send(.next)
        _ = await player.sent(3)
        // Past the answer's time (2.5 s): nobody listened, so nothing is sent in its place.
        try await Task.sleep(for: .milliseconds(3000))
        #expect(player.sent == ["send 1", "send 0", "send 4"])
    }

    @Test func betweenTwoTracksTheButtonDoesWhatItShows() {
        #expect(MediaController.inTrackGap(.togglePlayPause, showsPlaying: true) == .pause)
        #expect(MediaController.inTrackGap(.togglePlayPause, showsPlaying: false) == .play)
        #expect(MediaController.inTrackGap(.next, showsPlaying: true) == .next)
    }
}

@MainActor @Suite struct PressOnceTests {
    func defaults() throws -> UserDefaults { try #require(UserDefaults(suiteName: "PressOnceTests.\(UUID().uuidString)")) }

    /// Turned off, an automatic report does not go, whoever asked for it before.
    @Test func noAutomaticReportWithDiagnosticsOff() async throws {
        let center = DiagnosticsCenter(defaults: try defaults(), destinations: DiagnosticsDestinations(), outbox: nil)
        center.isEnabled = false
        #expect(await center.sendReport(.problem) == false)
        #expect(center.state == .idle)
    }

    @Test func twoActionsMakeAFileEachWithTheSpinnerToTheEnd() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("PressOnceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("a.txt")
        try "a".write(to: file, atomically: true, encoding: .utf8)
        let shelf = ShelfStore(defaults: try defaults())
        shelf.add([file])
        let ids = shelf.items.map(\.id)
        shelf.run(.compress, on: ids)
        shelf.run(.compress, on: ids)
        #expect(shelf.isWorking)
        var stoppedEarly = false
        for _ in 0..<500 where shelf.items.count < 3 {
            stoppedEarly = stoppedEarly || !shelf.isWorking
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(!stoppedEarly)
        // An archive each, none written over the other.
        #expect(!shelf.isWorking && shelf.items.count == 3)
    }

    @Test func aReplyTypedWhileSiriAnswersWaitsAndAnEditedOneDoesNot() {
        let model = AssistantModel()
        model.showSample(SiriReply(), isResponding: true)
        model.query = "and tomorrow"
        model.activateSelection()
        #expect(model.waitingReply == "and tomorrow")
        model.query = "and tomorrow in"
        #expect(model.waitingReply == nil)
    }

    @Test func updateIsNotPassedOverForACheck() {
        let updater = AppUpdater()
        updater.injectDemo(true)
        #expect(!updater.isInstalling && !updater.isBusy)
        updater.injectDemo(false)
    }
}
