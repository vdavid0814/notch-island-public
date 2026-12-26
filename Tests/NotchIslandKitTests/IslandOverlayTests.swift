import AppKit
import Testing
@testable import NotchIslandKit

/// What the island does with several things open or due at once, on a model of its own: no screen, so
/// no window, and nothing of the user's is written.
@MainActor @Suite("The island with several things at once")
struct IslandOverlayTests {
    private static func withModel(_ body: (AppModel, IslandController) async throws -> Void) async rethrows {
        let name = "ni2.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = Preferences(defaults: defaults)
        preferences.hapticsEnabled = false
        preferences.timerSound = false
        let model = AppModel(preferences: preferences)
        try await body(model, model.controller)
    }

    private static func wait(_ seconds: Double = 40, until condition: () -> Bool) async throws {
        let deadline = Date.now.addingTimeInterval(seconds)
        while !condition(), Date.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func settingsAskedForAgainClosesSiriOverIt() async {
        await Self.withModel { model, controller in
            controller.openSettings()
            controller.openAssistant()
            #expect(model.island.presentation.isAssistant)
            controller.openSettings()
            #expect(model.island.presentation.isSettings)
        }
    }

    @Test func aClickElsewhereClosesSiriAndSettingsInOneChange() async throws {
        try await Self.withModel { model, controller in
            controller.openSettings()
            controller.openAssistant()
            var seen: [IslandPresentation] = []
            model.island.didTransition = { _, to in seen.append(to) }
            controller.closeKeyboardOverlay()
            try await Self.wait { model.island.presentation.isIdle }
            #expect(seen == [.idle])
        }
    }

    /// Esc in Siri still steps back to the Settings it was opened over.
    @Test func closingSiriAloneGoesBackToSettings() async {
        await Self.withModel { model, controller in
            controller.openSettings()
            controller.openAssistant()
            controller.closeAssistant()
            #expect(model.island.presentation.isSettings)
        }
    }

    @Test func thePanelAskedForTakesSettingsPlace() async {
        await Self.withModel { model, controller in
            controller.openSettings()
            controller.expand(page: .timer, userInitiated: true)
            #expect(model.island.presentation == .expanded(.timer))
            controller.collapse()
            #expect(model.island.presentation == .idle)

            controller.openAssistant()
            controller.showWhatsNew()
            #expect(model.island.presentation == .expanded(.whatsNew))
            controller.collapse()
        }
    }

    /// After an update it comes by itself: never out from under what the user is doing.
    @Test func whatsNewByItselfWaitsForSettings() async throws {
        try await Self.withModel { model, controller in
            controller.openSettings()
            controller.showWhatsNew(byItself: true)
            #expect(model.island.presentation.isSettings)
            controller.closeSettings()
            try await Self.wait { !model.island.presentation.isSettings }
            #expect(model.island.presentation == .expanded(.whatsNew))
            controller.collapse()
        }
    }

    /// What the closed panel is kept on (`IslandContentStack.keptPage`) is what a plain opening shows.
    @Test func thePageOpenedNextIsNeverWhatsNew() async {
        await Self.withModel { model, controller in
            for page in [ExpandedPage.whatsNew, .appInfo, .timer] {
                controller.expand(page: page, userInitiated: true)
                #expect(model.island.presentation == .expanded(page))
                controller.collapse()
                let next = controller.pageOpenedNext
                #expect(next == (page == .timer ? .timer : model.pickerPages.first))
                controller.expand(userInitiated: true)
                #expect(next.map { model.island.presentation == .expanded($0) } == true)
                controller.collapse()
            }
        }
    }

    /// With an agent's question up a plain opening brings its card, also after Siri or Settings took the
    /// panel's place.
    @Test func theQuestionsCardIsBackAfterSiriOrSettings() async throws {
        try await Self.withModel { model, controller in
            model.agents.demo(.command)
            for open in [controller.openAssistant, { controller.openSettings() }] {
                controller.expand(page: .timer, userInitiated: true)
                #expect(model.island.presentation == .expanded(.timer))
                open()
                controller.closeKeyboardOverlay()
                try await Self.wait { !model.island.presentation.isOpen }
                controller.expand(userInitiated: true)
                #expect(model.island.presentation == .expanded(.agent))
                controller.collapse()
            }
            model.agents.demo(nil)
        }
    }

    /// An update offered has no card of its own: it is a row under the panel's widgets (`LiveStrip`).
    @Test func anUpdateOfferedOpensThePanel() async throws {
        try await Self.withModel { model, controller in
            model.updater.injectDemo(true)
            controller.expand(page: .timer, userInitiated: true)
            controller.openAssistant()
            controller.closeKeyboardOverlay()
            try await Self.wait { !model.island.presentation.isOpen }
            controller.expand(userInitiated: true)
            #expect(model.island.presentation == .expanded(.timer))
            controller.collapse()
        }
    }

    // MARK: A finished timer

    /// The charger plugged in over a finished timer: the timer's banner comes back after it.
    @Test func aFinishedTimerComesBackAfterAnotherBanner() async throws {
        try await Self.withModel { model, controller in
            controller.start()
            defer { controller.stop() }
            // Again if other suites kept the main thread past the banner's own half a minute.
            for _ in 0..<5 {
                model.timers.start(duration: 0.02)
                try await Self.wait { model.island.presentation == .banner(.timerFinished) }
                model.banners.post(.power(.connected), duration: 0.05)
                try await Self.wait { model.banners.current != .power(.connected) }
                try await Self.wait { model.banners.current == .timerFinished || !model.timers.isCountdownActive }
                if model.banners.current == .timerFinished { break }
            }
            #expect(model.banners.current == .timerFinished)
            // Done: neither comes back.
            model.timers.acknowledge()
            model.banners.dismiss(.timerFinished)
            try await Task.sleep(for: .milliseconds(100))
            #expect(model.banners.current == nil)
            #expect(!model.timers.isCountdownActive)
        }
    }

    // MARK: Windows

    @Test func theMenuBarsBlackIsNoPassingWindow() {
        #expect(!IslandWindowController.isPassing(BandCoverPanel()))
        let alert = NSPanel(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        alert.isReleasedWhenClosed = false
        #expect(!IslandWindowController.isPassing(alert))
        alert.level = .modalPanel
        #expect(IslandWindowController.isPassing(alert))
    }

    @Test func settingsLiesUnderTheNotchOfAnyScreen() {
        let metrics = NotchMetrics(displayID: 2, screenFrame: CGRect(x: 1512, y: 200, width: 1920, height: 1080),
                                   notchRect: CGRect(x: 1512 + 870, y: 1256, width: 180, height: 24), isPhysical: false)
        let frame = SettingsWindow.frame(size: CGSize(width: 1001, height: 640), metrics: metrics)
        #expect(frame.maxY == metrics.screenFrame.maxY)
        #expect(abs(frame.midX - metrics.notchRect.midX) <= 0.5)
        #expect(frame.size == CGSize(width: 1001, height: 640) && frame.minX == frame.minX.rounded())
    }
}

@MainActor @Suite struct LiquidCardStateTests {
    private let card = LiquidBlob(rect: CGRect(x: 1200, y: 800, width: 300, height: 60), radius: 20)

    /// Spoken for as soon as it is sent, before the frames of its way out are worked out.
    @Test func theCardCountsAsUpFromTheStart() {
        let state = LiquidCardState()
        #expect(!state.isShown && state.target == nil)
        state.prepare(towards: card)
        #expect(state.isShown && state.motion == nil)
        #expect(state.target == card)
        #expect(!state.isLeaving && !state.isAnimating)
        // Called off before it left.
        state.stop()
        #expect(!state.isShown && state.target == nil)
    }

    @Test func theFirstMotionTakesOver() {
        let state = LiquidCardState()
        state.notch = CGRect(x: 660, y: 950, width: 190, height: 32)
        state.prepare(towards: card)
        let from = LiquidFlow.start(notch: state.notch, towards: card.rect)
        state.start(.out(start: .now, from: from, to: card))
        #expect(state.isShown && state.target == card)
        state.start(.back(start: .now, from: card))
        #expect(state.isLeaving && state.target == nil)
        // On its way already: nothing new is due.
        state.prepare(towards: card)
        #expect(state.target == nil)
        state.stop()
        #expect(!state.isShown)
    }
}
