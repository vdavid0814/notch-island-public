import SwiftUI

/// An ongoing activity in the pill that hugs the notch: one glyph in each ear, never taller than the
/// notch itself (a taller pill reads as a window stuck to the screen).
struct CompactView: View {
    let activity: CompactActivity

    @Environment(AppModel.self) private var model

    var body: some View {
        let layout = model.layout
        let split = NotchSplit(
            layout: layout,
            // (The pill's glyphs stay in their places over a line of the song.)
            presentation: .compact(activity == .lyrics ? .nowPlaying : activity),
            outerInset: Metrics.Compact.inset,
            clearance: Metrics.Compact.notchClearance
        )
        let glyphSide = max(0, layout.notch.height - 2 * Metrics.Compact.inset)

        switch activity {
        case .nowPlaying:
            NowPlayingCompact(split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .lyrics:
            LyricsCompact(split: split, glyphSide: glyphSide)
        case .timer:
            TimerCompact(mode: .countdown, split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .stopwatch:
            TimerCompact(mode: .stopwatch, split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .recording:
            RecordingCompact(split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .update:
            UpdateCompact(split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .meeting:
            MeetingCompact(split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .agentWaiting, .agentWorking:
            AgentCompact(isWaiting: activity == .agentWaiting, split: split, height: layout.notch.height, glyphSide: glyphSide)
        case .shelf:
            ShelfCompact(split: split, height: layout.notch.height, glyphSide: glyphSide)
        }
    }
}

/// Files waiting on the shelf, in the pill: a tray in the leading ear, how many in the trailing one.
struct ShelfCompact: View {
    let split: NotchSplit
    let height: CGFloat
    let glyphSide: CGFloat

    @Environment(AppModel.self) private var model

    var body: some View {
        let count = model.shelf.items.count
        NotchSplitBand(split: split, height: height) {
            Image(systemName: "tray.full.fill")
                .font(.system(size: glyphSide * 0.58, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: glyphSide, height: glyphSide)
        } trailing: {
            Text(count, format: .number)
                .font(.callout.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
                .animation(Motion.content, value: count)
                .lineLimit(1)
                .minimumScaleFactor(Metrics.Compact.timeMinimumScale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("^[\(count) file](inflect: true) on the shelf"))
    }
}
