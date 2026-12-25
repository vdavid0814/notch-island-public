import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import NotchIslandKit

/// What the main thread no longer does, or no longer does twice.
@MainActor @Suite(.serialized) struct OffMainTests {
    @Test func aPatternIsCompiledOnce() throws {
        let first = try #require(Patterns.compiled(#"^(\d+) apples$"#))
        #expect(Patterns.compiled(#"^(\d+) apples$"#) === first)
        #expect(Patterns.compiled(#"^(\d+) pears$"#) !== first)
        #expect(Patterns.compiled("(") == nil)
    }

    /// The mark kept by its size is the mark, wherever it is drawn.
    @Test func theMarkIsTheSameAnywhere() {
        let here = SpotlightMark().path(in: CGRect(x: 0, y: 0, width: 40, height: 40))
        let there = SpotlightMark().path(in: CGRect(x: 100, y: 30, width: 60, height: 40))
        #expect(!here.isEmpty)
        #expect(there.boundingRect.offsetBy(dx: -110, dy: -30).insetBy(dx: -0.001, dy: -0.001).contains(here.boundingRect))
        #expect(there == here.offsetBy(dx: 110, dy: 30))
        #expect(SpotlightMark().path(in: .zero).isEmpty)
    }

    /// Typing never waits for the privacy daemon again once the answer is known.
    @Test func contactsAccessIsAskedOffTheMainThread() async throws {
        let onMain = Shared(0), asked = Shared(0)
        var sources = stubSources(apps: [])
        sources.contactsAccess = {
            asked.value += 1
            if Thread.isMainThread { onMain.value += 1 }
            return .granted
        }
        let model = AssistantModel(defaults: UserDefaults(suiteName: "OffMainTests.\(UUID().uuidString)")!, sources: sources)
        model.settings = { SiriSettings() }
        model.begin()
        for _ in 0..<100 where asked.value == 0 { try await Task.sleep(for: .milliseconds(20)) }
        try await Task.sleep(for: .milliseconds(100))
        let before = onMain.value
        for text in ["a", "an", "ann", "anna"] {
            model.query = text
            await model.settle()
        }
        #expect(asked.value > 0 && onMain.value == before)
    }
}
