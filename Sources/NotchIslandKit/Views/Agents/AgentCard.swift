import AppKit
import SwiftUI

/// The sizes of an agent's question, and its text as it is drawn: the island is as high as it is long, to a limit, and
/// what is longer scrolls.
enum AgentCardMetrics {
    nonisolated static let width: CGFloat = 480
    static let title: CGFloat = 38
    static let gap: CGFloat = 8
    static let bottom: CGFloat = 13
    /// Round the text, inside its box.
    static let inset: CGFloat = 9
    static let side: CGFloat = 16
    static let boxHeights: ClosedRange<CGFloat> = 34...236

    /// Under the notch, for `request`.
    static func height(_ request: AgentRequest) -> CGFloat {
        title + gap + boxHeight(request) + gap + 2 + RecordingCard.rowHeight + bottom
    }

    static func boxHeight(_ request: AgentRequest) -> CGFloat {
        let most = boxHeights.upperBound - 2 * inset
        // Longer than fits by its letters or its lines alone: not measured.
        var lines = 0
        for part in request.parts { lines += part.text.utf8.reduce(1) { $0 + ($1 == 10 ? 1 : 0) } }
        let isLong = lines > 40 || request.parts.reduce(0) { $0 + $1.text.utf8.count } > 6000
        let height = isLong ? most : text(request).boundingRect(with: NSSize(width: width - 2 * side - 2 * inset - 1, height: 10_000),
                                                                options: [.usesLineFragmentOrigin, .usesFontLeading]).height
        return min(max(height.rounded(.up) + 2 * inset, boxHeights.lowerBound), boxHeights.upperBound)
    }

    static func text(_ request: AgentRequest) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for (index, part) in request.parts.enumerated() {
            let style = NSMutableParagraphStyle()
            // A word longer than the line is broken, never cut.
            style.lineBreakMode = .byWordWrapping
            style.paragraphSpacingBefore = index > 0 && part.look != request.parts[index - 1].look ? 4 : 0
            var attributes: [NSAttributedString.Key: Any] = [.paragraphStyle: style]
            let code = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
            switch part.look {
            case .plain: attributes[.font] = NSFont.systemFont(ofSize: 12.5); attributes[.foregroundColor] = NSColor.white.withAlphaComponent(0.72)
            case .code: attributes[.font] = code; attributes[.foregroundColor] = NSColor.white
            case .label: attributes[.font] = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .semibold); attributes[.foregroundColor] = NSColor.white.withAlphaComponent(0.72)
            case .removed: attributes[.font] = code; attributes[.foregroundColor] = NSColor(red: 1, green: 0.66, blue: 0.63, alpha: 1)
            case .added: attributes[.font] = code; attributes[.foregroundColor] = NSColor(red: 0.56, green: 0.94, blue: 0.64, alpha: 1)
            }
            var text = part.text
            // Told apart without their colours as well.
            if part.look == .removed || part.look == .added {
                let mark = part.look == .removed ? "− " : "+ "
                text = text.split(separator: "\n", omittingEmptySubsequences: false).map { mark + $0 }.joined(separator: "\n")
            }
            if index > 0 { result.append(NSAttributedString(string: "\n", attributes: attributes)) }
            result.append(NSAttributedString(string: text, attributes: attributes))
        }
        return result
    }
}

enum AgentStyle {
    /// Waits for the user.
    static let waiting = Color(red: 1, green: 0.62, blue: 0.2)
    static let working = Color(red: 0.55, green: 0.75, blue: 1)
    static let symbol = "apple.terminal.fill"
}

/// What a coding agent asks for, coming down from the notch and under the pointer alike: what it wants to do, all of it to be
/// read (longer than the card, it scrolls), and Deny and Allow. ↗ answers it where the agent runs, ✕ leaves it to be answered there.
///
/// Its buttons are the user's to press and nobody else's (`AgentCenter.click`): no key presses them, and in the moment the
/// question comes up they do nothing.
struct AgentCard: View {
    let presentation: IslandPresentation

    @Environment(AppModel.self) private var model
    @State private var isCalm = true

    var body: some View {
        let agents = model.agents
        if let request = agents.request ?? agents.shown {
            let layout = model.layout, height = layout.notch.height
            let split = NotchSplit(layout: layout, presentation: presentation, outerInset: Metrics.Compact.inset, clearance: Metrics.Compact.notchClearance)
            VStack(spacing: 0) {
                NotchSplitBand(split: split, height: height) {
                    Image(systemName: request.kind == .question || request.kind == .plan ? "questionmark.bubble.fill" : "hand.raised.fill")
                        .font(.system(size: height * 0.42, weight: .semibold))
                        .foregroundStyle(AgentStyle.waiting)
                        .padding(.leading, 6)
                } trailing: {
                    if agents.requests.count > 1 {
                        Text("1 of \(agents.requests.count)")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.trailing, 6)
                    }
                }
                VStack(spacing: 0) {
                    AgentCardTitle(request: request)
                        .frame(height: AgentCardMetrics.title, alignment: .leading)
                        .padding(.bottom, AgentCardMetrics.gap)
                    AgentTextBox(request: request)
                        .padding(.bottom, AgentCardMetrics.gap + 2)
                    buttons(request)
                }
                .padding(.horizontal, AgentCardMetrics.side)
                .padding(.bottom, AgentCardMetrics.bottom)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .task(id: request.id) {
                isCalm = true
                try? await Task.sleep(for: .seconds(AgentCenter.calm))
                if !Task.isCancelled { isCalm = false }
            }
            .onAppear { agents.cardShown() }
        }
    }

    private func buttons(_ request: AgentRequest) -> some View {
        let agents = model.agents, place = agents.host(of: request)?.name ?? ""
        let there = place.isEmpty ? (request.asker == request.project ? String(localized: "Show It") : String(localized: "Answer in the Terminal")) : String(localized: "Answer in \(place)")
        return HStack(spacing: 10) {
            if request.kind == .permission {
                round("arrow.up.forward", there) { agents.answerThere(request) }
                Spacer(minLength: 8)
                round("xmark", String(localized: "Not here: it goes on asking where it runs")) { agents.click(.leave, on: request) }
                wide("Deny", tint: nil) { agents.click(.deny, on: request) }
                    .opacity(isCalm ? 0.45 : 1)
                wide("Allow", tint: UpdateStyle.green) { agents.click(.allow, on: request) }
                    .opacity(isCalm ? 0.45 : 1)
            } else {
                Spacer(minLength: 8)
                round("xmark", String(localized: "Close")) { agents.click(.leave, on: request) }
                wide(LocalizedStringKey(there), tint: nil) { agents.answerThere(request) }
            }
        }
        .animation(.easeOut(duration: 0.2), value: isCalm)
        .frame(height: RecordingCard.rowHeight)
    }

    private func round(_ symbol: String, _ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: RecordingCard.rowHeight, height: RecordingCard.rowHeight)
                .contentShape(.circle)
                .glassEffect(Glass.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
        .accessibilityLabel(Text(verbatim: help))
    }

    private func wide(_ title: LocalizedStringKey, tint: Color?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(height: RecordingCard.rowHeight)
                .contentShape(.capsule)
                .glassEffect(tint.map { Glass.regular.tint($0.opacity(0.75)).interactive() } ?? Glass.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .focusable(false)
    }
}

/// "Run a command" over the folder it is asked in.
private struct AgentCardTitle: View {
    let request: AgentRequest

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            MarqueeTitle(text: request.title, fontSize: 15.5, color: .labelColor, hold: 1.2, isLeading: true)
                .frame(height: 20)
            Text(verbatim: [request.asker, request.project, request.agentName].compactMap { $0 }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                .joined(separator: " · "))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// All of what is asked, in a box that scrolls; while there is more below, it says so.
private struct AgentTextBox: View {
    let request: AgentRequest
    @State private var hasMore = false

    var body: some View {
        AgentTextView(request: request, hasMore: $hasMore)
            // Dark under it on glass, so that it is read over anything; on black a shade lighter than the island.
            .background(.white.opacity(0.09), in: .rect(cornerRadius: 12, style: .continuous))
            .background(.black.opacity(0.62), in: .rect(cornerRadius: 12, style: .continuous))
            .clipShape(.rect(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .bottomTrailing) {
                Label("More below", systemImage: "chevron.down")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AgentStyle.waiting, in: .capsule)
                    .padding(7)
                    .opacity(hasMore ? 1 : 0)
                    .allowsHitTesting(false)
                    .animation(.easeOut(duration: 0.15), value: hasMore)
            }
    }
}

/// The text in AppKit's own scroller: a file of thousands of lines is laid out only where it is looked at.
private struct AgentTextView: NSViewRepresentable {
    let request: AgentRequest
    @Binding var hasMore: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView(), text = NSTextView()
        text.isEditable = false
        text.isSelectable = false
        text.drawsBackground = false
        text.textContainerInset = NSSize(width: AgentCardMetrics.inset, height: AgentCardMetrics.inset)
        text.textContainer?.lineFragmentPadding = 0
        text.textContainer?.widthTracksTextView = true
        text.isVerticallyResizable = true
        text.autoresizingMask = .width
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        scroll.documentView = text
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.appearance = NSAppearance(named: .darkAqua)
        scroll.contentView.postsBoundsChangedNotifications = true
        text.postsFrameChangedNotifications = true
        context.coordinator.watch(scroll)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.hasMore = $hasMore
        guard context.coordinator.shown != request.id, let text = scroll.documentView as? NSTextView else { return }
        context.coordinator.shown = request.id
        text.textStorage?.setAttributedString(AgentCardMetrics.text(request))
        text.setAccessibilityLabel(request.text)
        text.scroll(.zero)
        context.coordinator.look(scroll)
    }

    final class Coordinator: NSObject {
        var shown: UUID?
        var hasMore: Binding<Bool>?

        func watch(_ scroll: NSScrollView) {
            for (name, object) in [(NSView.boundsDidChangeNotification, scroll.contentView as NSView), (NSView.frameDidChangeNotification, scroll.documentView ?? scroll)] {
                NotificationCenter.default.addObserver(self, selector: #selector(moved(_:)), name: name, object: object)
            }
        }

        @objc private func moved(_ note: Notification) {
            if let scroll = (note.object as? NSView)?.enclosingScrollView { look(scroll) }
        }

        func look(_ scroll: NSScrollView) {
            guard let document = scroll.documentView else { return }
            let more = document.frame.height - scroll.contentView.bounds.maxY > 6
            // Not within the update that brought the text.
            Task { @MainActor [weak self] in
                if self?.hasMore?.wrappedValue != more { self?.hasMore?.wrappedValue = more }
            }
        }
    }
}
