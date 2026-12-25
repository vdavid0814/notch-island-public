import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// Settings is kept, its window only ordered out: what is in it stands still then, and while the session is
/// locked over it. (In the serialized suite of the other tests of the one Settings window.)
extension SettingsWindowTests {
    @MainActor @Suite struct AtRestTests {
        private func window(_ model: AppModel) -> SettingsWindow {
            SettingsWindow.reused(model: model, placement: IslandSettingsView.placement(model.layout),
                                  frame: CGRect(origin: CGPoint(x: -10_000, y: -10_000), size: IslandSettingsView.surfaceSize(model.layout)))
        }

        /// General's picture as Settings' window holds it.
        private func loop(in window: NSWindow) -> GrowthLoopView {
            let loop = GrowthLoopView(frame: CGRect(x: 0, y: 0, width: 120, height: 80))
            loop.duration = 0.4
            window.contentView?.addSubview(loop)
            return loop
        }

        @Test func aLoopingPictureWorksOutNothingWhileSettingsIsClosed() {
            let model = AppModel()
            model.island.apply(.settings, animation: nil)
            let window = window(model)
            window.show()
            let loop = loop(in: window)
            #expect(loop.timer != nil)
            // Said again at a change of page: the loop goes on, not from its start.
            let running = loop.timer
            NotificationCenter.default.post(name: SettingsPresence.didChange, object: nil)
            #expect(loop.timer === running)

            window.hide(fade: nil)
            #expect(loop.isInClosedSettings && loop.timer == nil)
            // Going again before its pages are seen.
            window.prestage()
            #expect(loop.timer != nil)
            window.endPrestage()
            #expect(loop.timer == nil)
        }

        /// The tour and What's New show the same picture in windows of their own.
        @Test func aPictureElsewhereLoopsWhateverSettingsDoes() {
            _ = NSApplication.shared
            SettingsWindow.current?.hide(fade: nil)
            let window = NSWindow(contentRect: CGRect(x: -10_000, y: -10_000, width: 200, height: 200), styleMask: .borderless,
                                  backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            let loop = loop(in: window)
            #expect(!loop.isInClosedSettings && loop.timer != nil)
            loop.removeFromSuperview()
            #expect(loop.timer == nil)
        }

        @Test func lockedOverSettingsItsPicturesStandStillAndAreBackBeforeItIs() {
            let model = AppModel()
            model.island.apply(.settings, animation: nil)
            let window = window(model)
            window.show()
            let loop = loop(in: window)
            // A live picture (the gallery's, the stage's): out of its place while Settings is not shown.
            let place = NSView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
            window.contentView?.addSubview(place)
            let picture = DeferringHostingView(rootView: Color.clear)
            picture.pausesWithSettings = true
            place.addSubview(picture)

            window.setSuspended(true)
            #expect(!window.isVisible && !SettingsPresence.shared.isShown && SettingsPresence.shared.isAway)
            #expect(picture.superview == nil && loop.timer == nil)

            window.setSuspended(false)
            #expect(window.isVisible && SettingsPresence.shared.isShown && !SettingsPresence.shared.isAway)
            #expect(picture.superview === place && loop.timer != nil)

            // Closed meanwhile: it does not come back.
            window.setSuspended(true)
            model.island.apply(.idle, animation: nil)
            window.setSuspended(false)
            #expect(!window.isVisible && !SettingsPresence.shared.isShown && !SettingsPresence.shared.isAway)
            window.hide(fade: nil)
        }

        /// Locked between two steps of the preparation, with a page drawn unseen: it is over, and the pictures
        /// do not follow the models behind the lock.
        @Test func lockedWhileDrawnAheadTheWindowIsPutAway() {
            let model = AppModel()
            let window = window(model)
            var steps = 0
            while !window.isRehearsing, steps < 20, SettingsWindow.prepareNextPage(model: model) { steps += 1 }
            #expect(window.isRehearsing && SettingsPresence.shared.isShown && window.isVisible)
            window.setSuspended(true)
            #expect(!window.isRehearsing && !SettingsPresence.shared.isShown && !SettingsPresence.shared.isAway)
            #expect(!window.isVisible && window.alphaValue == 1 && !window.ignoresMouseEvents)
            // Nothing to bring back: it was never seen.
            window.setSuspended(false)
            #expect(!window.isVisible && !SettingsPresence.shared.isShown)
            // The preparation goes on, and has nothing more to draw.
            #expect(!SettingsWindow.prepareNextPage(model: model))
        }

        /// Settings closed while a wallpaper loads: what comes of it is not kept.
        @Test func aWallpaperStoppedHalfWayIsNotKept() async {
            _ = NSApplication.shared
            let library = WallpaperLibrary()
            let load = Task { await library.image(for: .system, detail: .swatch) }
            await Task.yield()
            library.purge()
            _ = await load.value
            #expect(library.cached(.system, detail: .swatch) == nil)
        }
    }
}

/// The pointer over the shelf is watched only while the shelf is shown: kept, it is only transparent.
@MainActor @Suite struct PointerFollowerTests {
    @Test func onlyAShownPageWatchesThePointer() {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: CGRect(x: -10_000, y: -10_000, width: 100, height: 100), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = PointerFollowerView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        window.contentView?.addSubview(view)
        #expect(view.monitors.isEmpty)
        view.isShown = true
        #expect(!view.monitors.isEmpty)
        view.isShown = false
        #expect(view.monitors.isEmpty)
        // Shown before it is in a window: watched once it is.
        view.removeFromSuperview()
        view.isShown = true
        #expect(view.monitors.isEmpty)
        window.contentView?.addSubview(view)
        #expect(!view.monitors.isEmpty)
        view.removeFromSuperview()
        #expect(view.monitors.isEmpty)
    }

    /// The page shown again under a pointer that rests: told at once. Hidden, what it lit stays for as long as the
    /// page fades out, and no longer. (A window of the pointer's surroundings, never on the screen.)
    @Test func aRestingPointerIsToldAsThePageIsShown() async throws {
        _ = NSApplication.shared
        let pointer = NSEvent.mouseLocation
        let window = NSWindow(contentRect: CGRect(x: pointer.x - 4000, y: pointer.y - 4000, width: 8000, height: 8000),
                              styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        var told: [Bool] = []
        let view = PointerFollowerView(frame: CGRect(x: 0, y: 0, width: 8000, height: 8000))
        view.onChange = { told.append($0 != nil) }
        window.contentView?.addSubview(view)
        try await Task.sleep(for: .milliseconds(50))
        #expect(told.isEmpty)
        view.isShown = true
        try await Task.sleep(for: .milliseconds(100))
        #expect(told.first == true && told.last == true)
        view.isShown = false
        #expect(told.last == true)
        try await Task.sleep(for: .milliseconds(900))
        #expect(told.last == false)
        view.removeFromSuperview()
    }

    private struct Page: View {
        let panel: PanelHiding, page: PanelPageShown

        var body: some View {
            PointerFollower { _ in }
                .environment(\.panelHiding, panel)
                .environment(\.panelPageShown, page)
        }
    }

    /// The panel closed and kept, and another page of it shown.
    @Test func itFollowsThePanelAndItsPage() async throws {
        _ = NSApplication.shared
        let panel = PanelHiding(false), page = PanelPageShown(false)
        let window = NSWindow(contentRect: CGRect(x: -10_000, y: -10_000, width: 100, height: 100), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Page(panel: panel, page: page))
        window.contentView = host
        defer { window.contentView = nil }
        func isShown() async throws -> Bool? {
            try await Task.sleep(for: .milliseconds(50))
            host.layoutSubtreeIfNeeded()
            return host.firstSubview(of: PointerFollowerView.self)?.isShown
        }
        #expect(try await isShown() == false)
        page.isShown = true
        #expect(try await isShown() == true)
        panel.isHidden = true
        #expect(try await isShown() == false)
        panel.isHidden = false
        #expect(try await isShown() == true)
    }
}

@MainActor @Suite struct SpotlightPictureAppsTests {
    private func app(_ name: String, category: String? = nil) -> AssistantHit {
        AssistantHit(kind: .app, url: URL(fileURLWithPath: "/Applications/\(name).app"), name: name, contentType: nil, lastUsed: nil,
                     category: category)
    }

    @Test func theAppsAreByNameAndTheQuerysOwnFirst() {
        let found = SpotlightPictureApps.Found([
            app("Zoom"), app("Mimestream", category: "public.app-category.productivity"), app("Mail", category: "public.app-category.productivity"),
            app("Grammarly"), app("Safari", category: "public.app-category.utilities"), app("Maps", category: "public.app-category.navigation"),
        ])
        #expect(found.all.map(\.name) == ["Grammarly", "Mail", "Maps", "Mimestream", "Safari", "Zoom"])
        // "ma" at the start of a word, inside a name, then its letters in order.
        #expect(found.queryHits.map(\.name) == ["Mail", "Maps", "Grammarly", "Mimestream"])
        #expect(found.recent.map(\.name) == ["Safari", "Mail", "Maps"])
        #expect(found.groups.count == 3 && found.groups.first == AssistantGallery.group(of: "public.app-category.productivity"))
    }

    /// One reading for the page's two pictures, let go with them.
    @Test func thePicturesShareOneReading() async throws {
        var apps: SpotlightPictureApps? = .shared()
        weak let first = apps
        #expect(SpotlightPictureApps.shared() === apps)
        let deadline = Date.now.addingTimeInterval(50)
        while apps?.isRead == false, Date.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        #expect(apps?.found.all.isEmpty == false && apps?.found.groups.isEmpty == false)
        apps = nil
        #expect(first == nil)
    }
}

@MainActor @Suite struct FrameNumbersTests {
    @Test func aNumberTypedOverIsAWholeNumberOfPoints() {
        #expect(FrameNumbers.shown(119.6) == "120" && FrameNumbers.shown(1200) == "1200" && FrameNumbers.shown(nil).isEmpty)
        #expect(FrameNumbers.typed("120", over: 80) == 120)
        #expect(FrameNumbers.typed("120", over: nil) == 120)
        // The number it shows, nothing, and no number set nothing.
        #expect(FrameNumbers.typed("80", over: 80.3) == nil)
        #expect(FrameNumbers.typed("", over: 80) == nil && FrameNumbers.typed("wide", over: 80) == nil)
    }
}

extension Driven {
    /// Beside other suites with windows of their own the field lost the keyboard half-way through a number.
    @MainActor @Suite struct NumberFieldDriveTests {
        /// The parts, the one picked, and what was set on which.
        @Observable final class Parts {
            var picked = "a"
            var width: [String: CGFloat] = ["a": 80, "b": 50]
            @ObservationIgnored var set: [String] = []
        }

        private struct Fields: View {
            let parts: Parts

            var body: some View {
                let picked = parts.picked
                FrameNumbers(part: picked, values: [("W", parts.width[picked], { new in
                    parts.width[picked] = new
                    parts.set.append("\(picked) \(Int(new))")
                })])
                .frame(width: 90, height: 30)
            }
        }

        private final class KeyPanel: NSPanel { override var canBecomeKey: Bool { true } }

        /// Typed in a field on a window: nothing is set on the way, Return sets it, and what was being typed goes to
        /// the part it was typed for, whether another is picked or the field is taken away.
        @Test func whatIsTypedIsSetOnceOnItsOwnPart() async throws {
            _ = NSApplication.shared
            let parts = Parts()
            let panel = KeyPanel(contentRect: CGRect(x: -10_000, y: -10_000, width: 90, height: 30), styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            var host: NSHostingView<Fields>? = NSHostingView(rootView: Fields(parts: parts))
            host?.frame = CGRect(x: 0, y: 0, width: 90, height: 30)
            panel.contentView?.addSubview(try #require(host))
            panel.orderFrontRegardless()
            panel.makeKey()
            defer { panel.orderOut(nil) }
            try await Task.sleep(for: .milliseconds(100))
            let field = try #require(host?.firstSubview(of: NSTextField.self))
            #expect(field.stringValue == "80")

            func type(_ text: String) async throws {
                if field.currentEditor() == nil { panel.makeFirstResponder(field) }
                let editor = try #require(field.currentEditor() as? NSTextView)
                editor.selectAll(nil)
                for character in text {
                    editor.insertText(String(character), replacementRange: editor.selectedRange())
                    try await Task.sleep(for: .milliseconds(30))
                }
            }

            try await type("120")
            #expect(parts.set.isEmpty && field.stringValue == "120")
            (field.currentEditor() as? NSTextView)?.insertNewline(nil)
            try await Task.sleep(for: .milliseconds(100))
            #expect(parts.set == ["a 120"])

            // Another part picked half-way: the number is the first one's, and the field shows the other's.
            try await type("95")
            parts.picked = "b"
            try await Task.sleep(for: .milliseconds(100))
            #expect(parts.set == ["a 120", "a 95"] && parts.width["b"] == 50)
            #expect((field.currentEditor()?.string ?? field.stringValue) == "50")

            // Taken away half-way.
            try await type("64")
            host?.removeFromSuperview()
            host = nil
            #expect(parts.set == ["a 120", "a 95", "b 64"])
        }
    }
}
