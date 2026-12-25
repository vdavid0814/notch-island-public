import AppKit
import Foundation
import Testing
@testable import NotchIslandKit

// Siri's search against sources that answer late or never, what its steps say in the log and the
// breadcrumbs, and the clipboard's files on disk.

/// Holds the state closures' answers until they are given.
@MainActor private final class LateStates {
    var waiting: [(command: AssistantCommand, isSwitching: Bool, found: @MainActor (Bool?) -> Void)] = []
    var switched: [String] = []

    var system: AssistantSystem {
        AssistantSystem(
            state: { self.waiting.append(($0, $1, $2)) },
            setControl: { self.switched.append("\($0.rawValue) \($1)") }
        )
    }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct SiriRobustnessTests {
    func model(_ sources: AssistantSources = stubSources(), filesAllowed: Bool = true) -> AssistantModel {
        let defaults = UserDefaults(suiteName: "SiriRobustnessTests.\(UUID().uuidString)")!
        if filesAllowed { defaults.set(true, forKey: AssistantModel.filesKey) }
        let model = AssistantModel(defaults: defaults, sources: sources)
        model.sourceLimit = .milliseconds(80)
        model.begin()
        return model
    }

    // MARK: Sources that do not answer

    @Test func anAppListThatNeverAnswersIsNotReadOverAndOver() async {
        let reads = Shared(0)
        var sources = stubSources()
        sources.allApps = {
            reads.value += 1
            try? await Task.sleep(for: .seconds(3600))
            return []
        }
        let model = model(sources)
        model.open(.applications)
        // Went round without a pause for as long as Applications was open: never settled.
        await model.settle()
        #expect(reads.value == 1)
    }

    @Test func theFirstFilesReadWaitsForTheFoldersPrompt() async {
        var sources = stubSources(files: ["Budget.txt"])
        let files = sources.files, isAnswered = Shared(false)
        sources.files = { query, limit, scope in
            // The user reads macOS's prompt for longer than a source may take. (Until told, not by the clock: a busy Mac was
            // later than any time set here.)
            while !isAnswered.value, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(5)) }
            return await files(query, limit, scope)
        }
        let model = model(sources, filesAllowed: false)
        model.open(.files)
        model.query = "budget"
        for _ in 0..<50 where !model.isAwaitingFileAccess { try? await Task.sleep(for: .milliseconds(5)) }
        try? await Task.sleep(for: .milliseconds(200))
        // Siri stays open for the click on Allow.
        #expect(model.isAwaitingFileAccess)
        isAnswered.value = true
        await model.settle()
        #expect(!model.isAwaitingFileAccess)
        #expect(model.rows.contains { if case .hit(let hit) = $0 { hit.name == "Budget.txt" } else { false } })
    }

    /// The caller that got the fallback asks again at once: the hanging source is not asked with it.
    @Test func aSourceIsOverdueBeforeItsCallerGoesOn() async {
        let owner = UUID().uuidString
        for round in 0..<20 {
            let calls = Shared(0)
            let source = "overdue-\(round)"
            for _ in 0..<2 {
                _ = await SourceDeadline.value(source, owner: owner, within: .milliseconds(5), fallback: 0) {
                    calls.value += 1
                    try? await Task.sleep(for: .seconds(3600))
                    return 1
                }
            }
            #expect(calls.value == 1)
        }
    }

    // MARK: Switches that take a moment

    @Test func aSwitchsStateMayLandLaterButNotInTheNextOpening() async {
        let late = LateStates()
        let model = AssistantModel(defaults: UserDefaults(suiteName: "SiriRobustnessTests.\(UUID().uuidString)")!, sources: stubSources())
        model.system = late.system
        model.begin()
        model.open(.system)
        await model.settle()
        #expect(model.commandStates[.control(.wifi)] == nil)
        let first = late.waiting.filter { $0.command == .control(.wifi) }
        #expect(!first.isEmpty)
        first.first?.found(true)
        #expect(model.commandStates[.control(.wifi)] == true)
        // Read again, it is something else now.
        first.first?.found(false)
        #expect(model.commandStates[.control(.wifi)] == false)
        model.end()
        model.begin()
        first.first?.found(true)
        #expect(model.commandStates[.control(.wifi)] == nil)
    }

    @Test func aSwitchGoesByTheStateReadForIt() async throws {
        let late = LateStates()
        let model = AssistantModel(defaults: UserDefaults(suiteName: "SiriRobustnessTests.\(UUID().uuidString)")!, sources: stubSources())
        model.system = late.system
        model.begin()
        model.open(.system)
        late.waiting = []
        model.perform(.command(.control(.wifi)))
        // Not before the answer: it could switch the wrong way.
        #expect(late.switched.isEmpty)
        let asked = try #require(late.waiting.first { $0.isSwitching })
        asked.found(true)
        #expect(late.switched == ["wifi false"])
    }

    // MARK: What the steps say

    @Test func aRowsNameInTheFlowIsItsKindNotWhose() {
        let file = AssistantHit(kind: .file, url: URL(fileURLWithPath: "/Users/someone/Documents/Divorce.pdf"), name: "Divorce.pdf",
                                contentType: nil, lastUsed: nil)
        let contact = AssistantContact(id: "42", name: "Anna", organization: nil, phones: ["+36301234567"], emails: [])
        let rows: [AssistantRow] = [
            .hit(file), .contact(contact), .contactAction(contact.actions[0]),
            .definition(AssistantDefinition(word: "Anna", text: "Anna")),
        ]
        for row in rows {
            for secret in ["Divorce", "someone", "Anna", "36301234567"] { #expect(!row.flowName.contains(secret), "\(row.flowName)") }
        }
        #expect(AssistantRow.hit(file).flowName == "hit:file")
        #expect(AssistantRow.command(.control(.wifi)).flowName == "command:control:wifi")
    }

    @Test func typedTextLeavesNothingInABreadcrumb() {
        let step = "siri: picked web for \(DiagnosticsFlow.typed(#"say "hello" to Anna"#))"
        #expect(TelemetryMapping.redacted(step) == #"siri: picked web for "‹19›""#)
    }

    // MARK: Pictures

    @Test func aPictureIsNoLargerThanItIsDrawn() throws {
        // Just fills the slot both ways, and is never made larger than it is.
        #expect(SiriPictures.longestSide(of: CGSize(width: 6000, height: 4000), filling: CGSize(width: 600, height: 300)) == 600)
        #expect(SiriPictures.longestSide(of: CGSize(width: 4000, height: 6000), filling: CGSize(width: 600, height: 300)) == 900)
        #expect(SiriPictures.longestSide(of: CGSize(width: 200, height: 100), filling: CGSize(width: 600, height: 300)) == 200)

        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 800, bitsPerSample: 8, samplesPerPixel: 4,
                                                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let data = try #require(rep.representation(using: .png, properties: [:]))
        let image = try #require(SiriPictures.image(from: data, filling: CGSize(width: 300, height: 100)))
        #expect(image.size == CGSize(width: 300, height: 200))
        #expect(SiriPictures.image(from: Data("no picture".utf8), filling: CGSize(width: 300, height: 100)) == nil)
    }
}

/// The clipboard's files, in folders of their own (never the user's: `ClipboardHistory.imagesFolder`).
@Suite struct ClipboardStoreTests {
    private func store() throws -> (store: ClipboardStore, list: URL, images: URL) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ClipboardStoreTests-\(UUID().uuidString)")
        let list = folder.appendingPathComponent("list.json"), images = folder.appendingPathComponent("images")
        return (ClipboardStore(list: list, images: images), list, images)
    }

    private func names(_ folder: URL) -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? [])
    }

    @Test func theNewestListIsTheOneOnDisk() throws {
        let (store, list, _) = try store()
        defer { try? FileManager.default.removeItem(at: list.deletingLastPathComponent()) }
        for round in 0..<50 { store.save([ClipboardItem(text: "copy \(round)", copied: .now)]) }
        store.finish()
        let saved = try JSONDecoder().decode([ClipboardItem].self, from: Data(contentsOf: list))
        #expect(saved.map(\.text) == ["copy 49"])
    }

    @Test func aPictureOnItsWayIntoTheListIsNotCleanedUp() throws {
        let (store, list, images) = try store()
        defer { try? FileManager.default.removeItem(at: list.deletingLastPathComponent()) }
        let isOld = store.storeImage(Data("old".utf8), named: "old.png")
        let isNew = store.storeImage(Data("new".utf8), named: "new.png")
        #expect(isOld && isNew)
        store.listed("old.png")
        // A list written before the new one was in it.
        store.deleteImages(except: [])
        store.finish()
        #expect(names(images) == ["new.png"])
        // Listed: kept while the list has it, and gone once it does not.
        store.listed("new.png")
        store.deleteImages(except: ["new.png"])
        store.finish()
        #expect(names(images) == ["new.png"])
        store.deleteImages(except: [])
        store.finish()
        #expect(names(images).isEmpty)
    }

    /// A picture is made ready first, away from the main thread; another copy placed meanwhile wins.
    @MainActor @Test func placingTextOverAPictureOnItsWayKeepsTheText() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let history = ClipboardHistory(pasteboard: board, storeURL: nil)
        let picture = history.place(ClipboardItem(text: "Image", copied: .now, kind: .image, image: "missing-\(UUID().uuidString).png"))
        #expect(picture != nil)
        #expect(history.place(ClipboardItem(text: "hello", copied: .now)) == nil)
        await picture?.value
        #expect(board.string(forType: .string) == "hello")
    }
}
