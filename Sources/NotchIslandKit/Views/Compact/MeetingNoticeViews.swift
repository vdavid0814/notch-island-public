import AppKit
import SwiftUI

/// The minutes left to a call, in the pill: a camera in its calendar's colour in the leading ear, "5 min" in the trailing
/// one, "Now" in green once it starts. Static but for the minutes.
struct MeetingCompact: View {
    let split: NotchSplit
    let height: CGFloat
    let glyphSide: CGFloat

    @Environment(AppModel.self) private var model

    var body: some View {
        if let notice = model.meetings.ongoing ?? model.meetings.lastOngoing {
            NotchSplitBand(split: split, height: height) {
                MeetingSymbol(event: notice.event, size: glyphSide * 0.52)
                    .frame(width: glyphSide, height: glyphSide)
            } trailing: {
                MeetingTimeLeft(notice: notice)
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(notice.hasStarted ? Text("\(MeetingStyle.title(notice.event)) has started") : Text("\(MeetingStyle.title(notice.event)) in \(notice.timeLeft)"))
        }
    }
}

/// An event about to start: a camera (or a calendar page) and the time left beside the notch, and under it what it is, ✕ and,
/// for a call, Join.
struct MeetingBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let notice = model.meetings.shown { MeetingRow(notice: notice, presentation: .banner(.meeting)) }
    }
}

/// The pointer over the minutes left: the same, for as long as it stays. A click anywhere else on it opens the panel.
struct MeetingCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let notice = model.meetings.ongoing ?? model.meetings.lastOngoing {
            MeetingRow(notice: notice, presentation: .expanded(.meeting))
                .contentShape(.rect)
                .onTapGesture { model.controller.openPanelWhileRecording() }
        }
    }
}

/// The notice and the card: one look, so that the pill opens into what the notice was.
private struct MeetingRow: View {
    let notice: MeetingNotice
    let presentation: IslandPresentation

    @Environment(AppModel.self) private var model

    var body: some View {
        let layout = model.layout, height = layout.notch.height
        let split = NotchSplit(layout: layout, presentation: presentation, outerInset: Metrics.Compact.inset,
                               clearance: Metrics.Compact.notchClearance)
        VStack(spacing: 0) {
            NotchSplitBand(split: split, height: height) {
                MeetingSymbol(event: notice.event, size: height * 0.44)
                    .padding(.leading, Self.inset)
            } trailing: {
                MeetingTimeLeft(notice: notice)
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .padding(.trailing, Self.inset)
            }
            HStack(spacing: 10) {
                Button(action: showInCalendar) { MeetingTitle(event: notice.event, detail: notice.detail) }
                    .buttonStyle(.plain)
                    .help("Show in Calendar")
                Button {
                    model.meetings.close(notice.event)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: RecordingCard.rowHeight, height: RecordingCard.rowHeight)
                        .contentShape(.circle)
                        .glassEffect(Glass.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .help(notice.event.call == nil ? "Close" : "Not this meeting")
                .accessibilityLabel(Text("Close"))
                if let call = notice.event.call {
                    Button {
                        model.meetings.join(notice.event)
                    } label: {
                        Text("Join")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(height: RecordingCard.rowHeight)
                            .contentShape(.capsule)
                            .glassEffect(Glass.regular.tint(MeetingStyle.join.opacity(0.75)).interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .help("Join in \(call.service.title)")
                }
            }
            .padding(.horizontal, split.contentInset + Self.inset)
            .frame(maxHeight: .infinity)
        }
    }

    /// From the island's own inset to the row, as the recording's and the update's cards have it.
    private static let inset: CGFloat = 6

    private func showInCalendar() {
        guard !model.meetings.isDemo else { return }
        MeetingStyle.showInCalendar(notice.event)
        model.banners.dismiss(.meeting)
        model.controller.collapse()
    }
}

/// Its calendar's colour as a bar, its title over its time and place. A title too long for its row glides through once.
private struct MeetingTitle: View {
    let event: CalendarEvent
    let detail: String

    var body: some View {
        HStack(spacing: 9) {
            Capsule()
                .fill(MeetingStyle.color(event))
                .frame(width: 4, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                MarqueeTitle(text: MeetingStyle.title(event), fontSize: 15.5, color: .labelColor, hold: 1.2, isLeading: true)
                    .frame(height: 20)
                // A place too long for the row fades out at its end.
                ViewThatFits(in: .horizontal) {
                    Text(detail).fixedSize()
                    Text(detail).fixedSize()
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                        .mask {
                            HStack(spacing: 0) {
                                Color.black
                                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 14)
                            }
                        }
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(MeetingStyle.title(event)), \(detail)"))
    }
}

/// A camera for a call, a calendar page for anything else, in the calendar's colour.
private struct MeetingSymbol: View {
    let event: CalendarEvent
    let size: CGFloat

    var body: some View {
        Image(systemName: event.call == nil ? "calendar" : "video.fill")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(MeetingStyle.color(event))
            .accessibilityHidden(true)
    }
}

/// "5 min", counting down; "Now" in green.
private struct MeetingTimeLeft: View {
    let notice: MeetingNotice

    var body: some View {
        Text(notice.timeLeft)
            .foregroundStyle(notice.hasStarted ? AnyShapeStyle(MeetingStyle.join) : AnyShapeStyle(.primary))
            .contentTransition(.numericText(countsDown: true))
            .animation(Motion.content, value: notice.minutes)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

enum MeetingStyle {
    /// Join, as a call is answered on the iPhone.
    static let join = UpdateStyle.green

    /// The calendar's own colour, no darker than can be told from the notch's black.
    static func color(_ event: CalendarEvent) -> Color {
        let (r, g, b) = lifted(event.red, event.green, event.blue)
        return Color(red: r, green: g, blue: b)
    }

    nonisolated static func lifted(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
        let light = 0.2126 * r + 0.7152 * g + 0.0722 * b, least = 0.4
        guard light < least else { return (r, g, b) }
        let white = (least - light) / (1 - light)
        return (r + (1 - r) * white, g + (1 - g) * white, b + (1 - b) * white)
    }

    static func title(_ event: CalendarEvent) -> String {
        let title = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? String(localized: "New Event") : title
    }

    static func showInCalendar(_ event: CalendarEvent) {
        if let url = event.calendarURL { NSWorkspace.shared.open(url) }
    }
}
