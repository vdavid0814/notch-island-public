import SwiftUI

/// What is going on, under the open panel's widgets and a faint line, on a tile as theirs: a row each, its symbol, what it is and how it stands, and
/// at its end the button for it (`LiveItem`). The panel is that much taller while there is any (`IslandLayout.liveStripHeight`).
struct LiveStrip: View {
    let items: [LiveItem]

    @Environment(AppModel.self) private var model

    var body: some View {
        let layout = model.layout
        VStack(spacing: 0) {
            // (The line Spotlight's and the Studio's parts have between them.)
            Divider().overlay(Color.white.opacity(0.15))
                .frame(height: IslandLayout.liveLine)
                .padding(.bottom, IslandLayout.liveGap)
            VStack(spacing: 0) {
                ForEach(items) { LiveRow(item: $0, height: layout.liveRowHeight).transition(.opacity) }
            }
            .padding(.vertical, IslandLayout.liveInset)
            .padding(.leading, 6)
            .padding(.trailing, IslandLayout.liveInset + (layout.liveRowHeight * 0.13).rounded())
            // The widgets' own glass, so that what is behind the island does not run into the words.
            .infoTileBackground(radius: 20)
            // The rows make room and close up with the island's outline (the page's own size is set without a move: `IslandRootView`).
            .animation(IslandController.liveAnimation, value: items.map(\.id))
            .onChange(of: items.map(\.id)) { FloatingDot.shared.islandMoves() }
        }
        .frame(height: layout.liveStripHeight, alignment: .top)
        .padding(.horizontal, IslandLayout.boardSideInset + layout.boardInset)
    }
}

/// (What's New shows some, made up, `ActivityPictureView`.)
struct LiveRow: View {
    let item: LiveItem
    let height: CGFloat

    @Environment(AppModel.self) private var model

    var body: some View {
        let side = (height * 0.74).rounded()
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: item.symbol)
                    .font(.system(size: height * 0.38, weight: .semibold))
                    .foregroundStyle(item.color)
                    .frame(width: side)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 7) {
                        Text(verbatim: item.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                        if item.kind == .working {
                            PulsingDot(color: NSColor(item.color), diameter: 6, floats: true).frame(width: 6, height: 6)
                        }
                    }
                    HStack(spacing: 0) {
                        if !item.text.isEmpty { Text(verbatim: item.since == nil ? item.text : item.text + " · ") }
                        if let since = item.since { TickingClock(anchor: since, countsDown: false).monospacedDigit().layoutPriority(1) }
                        if item.more > 0 { Text(" · \(item.more) more").layoutPriority(1) }
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
            .onTapGesture { model.look(at: item) }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            if item.isClosable {
                button("xmark", side, tint: nil, String(localized: "Close")) { model.close(item) }
            }
            if let action = item.action {
                button(action, side, tint: tint, item.help) { model.act(on: item) }
            }
        }
        .frame(height: height)
    }

    /// The ones that do something at once have its colour; those that only lead somewhere are plain glass.
    private var tint: Color? {
        switch item.kind {
        case .recording: RecordingStyle.red
        case .update: UpdateStyle.green
        case .meeting: item.symbol == "video.fill" ? MeetingStyle.join : nil
        case .question: AgentStyle.waiting
        case .done, .working: nil
        }
    }

    private func button(_ symbol: String, _ side: CGFloat, tint: Color?, _ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: side * 0.42, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: side, height: side)
                .contentShape(.circle)
                .glassEffect(tint.map { Glass.regular.tint($0.opacity(0.75)).interactive() } ?? Glass.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
        .accessibilityLabel(Text(verbatim: help))
    }
}
