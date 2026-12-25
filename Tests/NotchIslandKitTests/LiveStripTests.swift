import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// What is going on, under the open panel's widgets.
@Suite struct LiveStripTests {
    @Test(arguments: IslandScale.allCases) func thePanelIsTallerByItsRowsOnly(_ scale: IslandScale) {
        var layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: scale, screen: CGSize(width: 1280, height: 832))
        let bare = layout.size(for: .expanded(.home)), shelf = layout.size(for: .expanded(.shelf))
        let others: [IslandPresentation] = [.idle, .settings, .expanded(.whatsNew), .expanded(.agent), .compact(.agentWorking)]
        let before = others.map(layout.size(for:))
        #expect(layout.liveStripHeight == 0)
        var last: CGFloat = 0
        for rows in 1...LiveItem.most {
            layout.liveRows = rows
            #expect(layout.liveStripHeight > last)
            last = layout.liveStripHeight
            #expect(layout.size(for: .expanded(.home)) == CGSize(width: bare.width, height: bare.height + last))
            #expect(layout.size(for: .expanded(.shelf)) == CGSize(width: shelf.width, height: shelf.height + last))
        }
        // Nothing else grows with it.
        #expect(others.map(layout.size(for:)) == before)
        #expect(layout.size(for: .expanded(.home)).height < 832)
    }

    @Test func itStandsUnderThePanelsOwnPages() {
        #expect(ExpandedPage.allCases.allSatisfy(\.hasLiveStrip) && ExpandedPage.newCustom().hasLiveStrip)
        for page: ExpandedPage in [.whatsNew, .appInfo, .camera, .cameraFull, .agent, .recording] { #expect(!page.hasLiveStrip) }
    }

    @Test func moreThanFitAreCounted() {
        let items = (0..<5).map { LiveItem(id: "\($0)", kind: .working, symbol: "", color: .red, title: "\($0)", text: "a") }
        #expect(LiveItem.fitted(Array(items.prefix(3))) == Array(items.prefix(3)))
        let fitted = LiveItem.fitted(items)
        #expect(fitted.count == LiveItem.most && fitted.last?.more == 2 && fitted.first?.more == 0)
    }

    @MainActor @Test func agentsAtWorkAreNamed() {
        let model = AppModel()
        #expect(!model.currentLiveItems.contains { $0.kind == .working })
        model.agents.demo(.working)
        let row = model.currentLiveItems.first { $0.kind == .working }
        #expect(row?.title == "Claude Code is working" && row?.text == AgentDemo.project && row?.since != nil && row?.action != nil)
        // The strip follows only through the controller; until then nothing is taller.
        #expect(model.layout.liveRows == 0)
        model.controller.updateLiveItems()
        #expect(model.layout.liveRows == model.currentLiveItems.count)
        model.agents.demo(.several)
        #expect(model.currentLiveItems.filter { $0.kind == .working }.count == 3)
        // A question comes first and only leads to its card: it cannot be allowed from the row.
        model.agents.demo(.command)
        #expect(model.currentLiveItems.first { $0.kind == .question }?.title == AgentDemo.command.requests[0].title)
        if let question = model.currentLiveItems.first(where: { $0.kind == .question }) { model.act(on: question) }
        #expect(model.agents.isWaiting)
        model.agents.demo(nil)
        #expect(!model.currentLiveItems.contains { [.working, .question, .done].contains($0.kind) })
    }

    @MainActor @Test func aPictureHasNone() {
        let model = AppModel()
        model.agents.demo(.working)
        model.isPictureScene = true
        #expect(model.currentLiveItems.isEmpty)
        model.agents.demo(nil)
    }

    /// Pressed beside its buttons, a row never stops a recording or installs anything.
    @MainActor @Test func theRowItselfOnlyLeads() {
        let model = AppModel()
        model.recorder.demo(true)
        let row = model.currentLiveItems.first { $0.kind == .recording }
        #expect(row != nil)
        if let row { model.look(at: row) }
        #expect(model.recorder.isRecording)
        if let row { model.act(on: row) }
        #expect(!model.recorder.isRecording)
    }
}

/// The open panel with what is going on under it, made up, to look at: `NI_INSPECT=<folder> Scripts/test.sh --filter
/// LiveStripPictures`. Without it, only that it is drawn.
@MainActor struct LiveStripPictures {
    private func draw(_ name: String, _ model: AppModel, page: ExpandedPage = .home) throws {
        model.controller.updateLiveItems()
        let size = model.layout.size(for: .expanded(page))
        let host = NSHostingView(rootView: ExpandedView(page: page, thumbnails: ThumbnailCache())
            .frame(width: size.width, height: size.height)
            .background(.black)
            .environment(model)
            .environment(\.colorScheme, .dark)
            .environment(\.appearsActive, true))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -6000, y: -6000), size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        guard let folder = ProcessInfo.processInfo.environment["NI_INSPECT"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name + ".png"))
    }

    @Test func thePanel() throws {
        let model = AppModel()
        try draw("none", model)
        model.agents.demo(.working)
        try draw("working", model)
        try draw("shelf", model, page: .shelf)
        model.agents.demo(.command)
        try draw("question", model)
        model.agents.demo(.done)
        try draw("done", model)
        model.agents.demo(nil)
        let start = Date().addingTimeInterval(270)
        model.meetings.demo([CalendarEvent(id: "a", title: "Quarterly planning with the whole product and marketing team, part two", start: start, end: start.addingTimeInterval(2700),
                                           isAllDay: false, calendarID: "", red: 0.35, green: 0.62, blue: 1, location: nil, call: MeetingLink(MeetingDemo.links[.zoom] ?? ""))], lead: 5)
        try draw("meeting", model)
        model.recorder.demo(true)
        model.agents.demo(.several)
        #expect(model.currentLiveItems.count == LiveItem.most)
        try draw("full", model)
        model.recorder.demo(false)
        model.agents.demo(nil)
        model.meetings.demo(nil)
    }
}
