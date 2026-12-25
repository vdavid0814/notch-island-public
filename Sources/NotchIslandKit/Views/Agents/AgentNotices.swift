import AppKit
import SwiftUI

/// A coding agent in the pill: at work, a terminal and a dot fading slowly in and out (or how many work); waiting for the user,
/// a hand and the dot in orange. The fade is the render server's (`PulsingDot`): the app draws nothing meanwhile.
struct AgentCompact: View {
    let isWaiting: Bool
    let split: NotchSplit
    let height: CGFloat
    let glyphSide: CGFloat

    @Environment(AppModel.self) private var model

    var body: some View {
        let count = isWaiting ? model.agents.requests.count : model.agents.working.count
        let color = isWaiting ? AgentStyle.waiting : AgentStyle.working
        NotchSplitBand(split: split, height: height) {
            Image(systemName: isWaiting ? "hand.raised.fill" : AgentStyle.symbol)
                .font(.system(size: glyphSide * 0.56, weight: .semibold))
                .foregroundStyle(isWaiting ? AnyShapeStyle(color) : AnyShapeStyle(.primary))
                .frame(width: glyphSide, height: glyphSide)
        } trailing: {
            Group {
                if count > 1 {
                    Text(count, format: .number)
                        .font(.callout.weight(.semibold).monospacedDigit())
                        .foregroundStyle(color)
                        .contentTransition(.numericText())
                        .animation(Motion.content, value: count)
                        .lineLimit(1)
                        .minimumScaleFactor(Metrics.Compact.timeMinimumScale)
                } else {
                    PulsingDot(color: NSColor(color), diameter: glyphSide * 0.36)
                        .frame(width: glyphSide * 0.36, height: glyphSide * 0.36)
                }
            }
            .frame(width: glyphSide, height: glyphSide)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isWaiting ? Text("A coding agent is waiting for you") : Text("^[\(max(count, 1)) coding agent](inflect: true) at work"))
    }
}

/// An agent is done, was stopped by an error, or waits for the user where it runs: which, how it put it, and ↗ there.
struct AgentNoticeBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let notice = model.agents.notice {
            let layout = model.layout, height = layout.notch.height
            let split = NotchSplit(layout: layout, presentation: .banner(.agentNotice), outerInset: Metrics.Compact.inset, clearance: Metrics.Compact.notchClearance)
            VStack(spacing: 0) {
                NotchSplitBand(split: split, height: height) {
                    Image(systemName: Self.symbol(notice.kind))
                        .font(.system(size: height * 0.44, weight: .semibold))
                        .foregroundStyle(notice.kind == .done ? UpdateStyle.green : AgentStyle.waiting)
                        .padding(.leading, 6)
                } trailing: {
                    if let time = notice.seconds.flatMap(Self.time) {
                        Text(verbatim: time)
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.trailing, 6)
                    }
                }
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 1) {
                        MarqueeTitle(text: Self.title(notice), fontSize: 15.5, color: .labelColor, hold: 1.2, isLeading: true)
                            .frame(height: 20)
                        if !notice.text.isEmpty {
                            Text(verbatim: notice.text)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if notice.host != nil || model.agents.isDemo {
                        Button {
                            model.agents.open(notice)
                        } label: {
                            Image(systemName: "arrow.up.forward")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: RecordingCard.rowHeight, height: RecordingCard.rowHeight)
                                .contentShape(.circle)
                                .glassEffect(Glass.regular.interactive(), in: .circle)
                        }
                        .buttonStyle(.plain)
                        .help(notice.host.map { String(localized: "Open \($0.name)") } ?? "")
                        .accessibilityLabel(Text("Open"))
                    }
                }
                .padding(.horizontal, split.contentInset + 6)
                .frame(maxHeight: .infinity)
            }
            .contentShape(.rect)
            .onTapGesture { model.agents.open(notice) }
        }
    }

    static func symbol(_ kind: AgentCenter.Notice.Kind) -> String {
        switch kind {
        case .done: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        case .needsUser: "hand.raised.fill"
        }
    }

    static func title(_ notice: AgentCenter.Notice) -> String {
        switch notice.kind {
        case .done: String(localized: "\(notice.project) is done")
        case .failed: String(localized: "\(notice.project) stopped")
        case .needsUser: String(localized: "\(notice.project) needs you")
        }
    }

    /// "4 min"; nothing for a turn over at once.
    static func time(_ seconds: TimeInterval) -> String? {
        guard seconds.isFinite, seconds >= 10 else { return nil }
        if seconds < 60 { return String(localized: "\(Int(seconds)) s") }
        let minutes = Int((seconds / 60).rounded())
        return minutes < 60 ? String(localized: "\(minutes) min") : String(localized: "\(minutes / 60) h \(minutes % 60) min")
    }
}
