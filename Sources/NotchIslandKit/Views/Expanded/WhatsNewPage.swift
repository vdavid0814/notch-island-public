import SwiftUI

/// What the version that runs brought (`ReleaseNotes.current`), in the notch after an update, as high
/// as its rows want (`IslandLayout.size(for:)`), on the island's own surface, in the look of How
/// NotchIsland Works (`InfoPageShell`): by topic as a release's notes are, full rows of three cards.
/// Opened from Settings (`AppModel.openWhatsNewFromSettings`), two fingers lead back there.
/// Written with the `whats-new` skill at each release. Kept open until Done (or a click elsewhere).
struct WhatsNewPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.panelHiding) private var panelHiding
    private var isPanelHidden: Bool { panelHiding?.isHidden == true }
    /// From Settings the cards come in as How NotchIsland Works's do (`AppInfoMenu`).
    @State private var contentIn = true
    @State private var swipe = AssistantSwipe()

    private var isFromSettings: Bool { model.settingsInfo == .whatsNew }

    var body: some View {
        WhatsNewContent(solidGround: false) { model.controller.collapse() }
            .opacity(contentIn ? 1 : 0)
            .offset(y: contentIn ? 0 : -10)
            .onChange(of: isFromSettings, initial: true) { _, fromSettings in
                // Two fingers go back to Settings and forward again only if it came from there.
                if fromSettings {
                    swipe.start { [weak model] back in model?.swipeSettings(back: back) }
                    contentIn = false
                    comeIn()
                } else {
                    swipe.stop()
                    contentIn = true
                }
            }
            .onChange(of: isPanelHidden) { _, hidden in
                // Closed: whatever comes next is no longer a step from Settings.
                if hidden, isFromSettings { model.settingsHistory.withoutRecording { model.settingsInfo = nil } }
                // Opened again: on the highlights, the first topic behind them.
                if hidden {
                    model.whatsNewSection = ReleaseNotes.current.sections.first ?? .new
                    model.whatsNewDetails = false
                } else {
                    comeIn()
                }
            }
            .onDisappear { swipe.stop() }
    }

    /// The cards come in, once the panel is shown. Begun while it was still hidden (Settings kept, the
    /// page kept from its last time: the step comes a moment before the panel shows), the animation was
    /// left at its start and the page stayed empty.
    private func comeIn() {
        guard !contentIn, !isPanelHidden else { return }
        withAnimation(.spring(duration: 0.45, bounce: 0.1).delay(0.1)) { contentIn = true }
    }
}

/// The highlights first (`WhatsNewHighlights`), then from More Details the topics and their cards.
struct WhatsNewContent: View {
    var solidGround = true
    let close: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.islandGlassStyle) private var glassStyle

    var body: some View {
        let notes = ReleaseNotes.current
        Group {
            if model.whatsNewDetails || notes.highlights.isEmpty {
                InfoPageShell(topics: notes.sections, title: \.title, label: "What's new in NotchIsland \(notes.version)",
                              solidGround: solidGround, scrolls: false, opening: model.whatsNewSection,
                              back: notes.highlights.isEmpty ? nil : { show(details: false) }, picked: { section in
                    // The window unfolds and folds to the topic's rows, as Widgets' stage does for Size.
                    withAnimation(.spring(StudioStageSpring.unfold)) { model.whatsNewSection = section }
                }, close: close) { section in
                    Topic(notes: notes, section: section)
                }
                .transition(.opacity)
            } else {
                WhatsNewHighlights(notes: notes, more: { show(details: true) }, close: close)
                    .transition(.opacity)
            }
        }
        // Keep the glass visible while separating the notes from text in the window behind them.
        // The panel clips this shade to the island, including the margins outside the cards.
        .background {
            if !solidGround && glassStyle == .liquidGlass {
                Color.black.opacity(0.36).padding(-40)
            }
        }
    }

    /// The window unfolds to the first topic's rows, or folds back to the highlights'.
    private func show(details: Bool) {
        withAnimation(.spring(StudioStageSpring.unfold)) {
            model.whatsNewSection = ReleaseNotes.current.sections.first ?? .new
            model.whatsNewDetails = details
        }
    }
}

/// A topic's rows, all as high: every tab looks the same, whatever its cards say.
private struct Topic: View {
    let notes: ReleaseNotes
    let section: ReleaseNotes.Section

    var body: some View {
        let stats = section == .performance ? notes.stats : []
        VStack(spacing: InfoRow<EmptyView>.spacing) {
            if !stats.isEmpty {
                InfoRow {
                    ForEach(stats) { stat in
                        InfoStat(title: stat.title, symbol: stat.symbol, tint: stat.tint, value: stat.value, detail: stat.detail)
                            .infoColumns()
                    }
                }
            }
            InfoCardGrid(cards: notes.items(section), columns: notes.columns(section))
        }
        .environment(\.infoRowHeight, ReleaseNotes.rowHeight(rows: notes.rows(section)))
        // From the same top on every tab.
        .frame(height: ReleaseNotes.cardsHeight(rows: notes.rows(section)), alignment: .top)
    }
}
