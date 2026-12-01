import AppKit
import SwiftUI

/// The tour's welcome over the whole screen: the desktop and everything on it blurred and dimmed,
/// "Let's Set Up Your Notch" in the middle. It goes on by itself (`TourFocus.hold`) or at a click.
final class TourWelcomePanel: NSPanel {
    private static var current: TourWelcomePanel?

    static func show(model: AppModel) {
        guard current == nil, let screen = SettingsWindow.current?.screen ?? NSScreen.main else { return }
        let panel = TourWelcomePanel(frame: screen.frame)
        // What is behind the panel, blurred (the desktop, other apps, Settings).
        let blur = NSVisualEffectView()
        blur.blendingMode = .behindWindow
        blur.material = .fullScreenUI
        blur.state = .active
        let host = NSHostingView(rootView: TourWelcomeView { model.showTour(TourFocus.welcome.next) })
        // The screen's size, whatever the headline would like.
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.frame = blur.bounds
        host.autoresizingMask = [.width, .height]
        blur.addSubview(host)
        panel.contentView = blur
        panel.setFrame(screen.frame, display: false)
        current = panel
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.4
            panel.animator().alphaValue = 1
        }
    }

    static func hide() {
        guard let panel = current else { return }
        current = nil
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.35
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated {
                panel.orderOut(nil)
                panel.contentView = nil
            }
        }
    }

    private init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Over Settings and the island. Set after isFloatingPanel, which puts the level back to floating.
        isFloatingPanel = true
        let settings = SettingsWindow.current?.level.rawValue ?? 0
        level = NSWindow.Level(rawValue: max(settings, IslandPanel.coveringLevel.rawValue) + 1)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    // Clicks only: the keyboard stays where it was.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private struct TourWelcomeView: View {
    let next: () -> Void

    @State private var shown = false

    var body: some View {
        ZStack {
            // Dimmed over the blur, in What's New's colours from the middle out.
            Color.black.opacity(0.45)
            RadialGradient(colors: [.purple.opacity(0.25), .blue.opacity(0.12), .clear], center: .center, startRadius: 20, endRadius: 700)
            TourHeadline(focus: .welcome, size: 72)
                .scaleEffect(shown ? 1 : 0.9)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : 16)
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture(perform: next)
        .onAppear {
            withAnimation(.spring(duration: 0.8, bounce: 0.2).delay(0.1)) { shown = true }
        }
    }
}
