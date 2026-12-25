import AppKit
import SwiftUI

/// The page picker's bar: the system's segmented control in the tabs role, set up as the one SwiftUI's
/// `Picker` makes for `.pickerStyle(.tabs)` (read from it: segments spread equally, symbols at their own
/// size, the control size's font), in a view of our own.
///
/// SwiftUI's bar was asked for its size over and over at every turn of a page, though only the
/// selection had changed: about a third of the main thread's work for the turn (sampled, Dec 24). Its
/// size follows from the segments and the control size alone, so this one is measured when they change.
struct PageBar: NSViewRepresentable {
    struct Segment: Equatable {
        let title: String
        let symbol: String
        let tint: IslandTheme.RGB?
    }

    let label: String
    let segments: [Segment]
    /// The selected segment; −1: none.
    @Binding var selection: Int
    var showsHelp = true
    /// A selection changed in code slides over, as a click's does; false: it is there at once.
    var slides = true

    func makeNSView(context: Context) -> Bar {
        let bar = Bar()
        bar.trackingMode = .selectOne
        bar.role = .tabs
        bar.borderShape = .capsule
        bar.segmentDistribution = .fillEqually
        bar.target = context.coordinator
        bar.action = #selector(Coordinator.changed(_:))
        bar.setAccessibilityLabel(label)
        return bar
    }

    func updateNSView(_ bar: Bar, context: Context) {
        context.coordinator.selection = $selection
        bar.show(segments, help: showsHelp, size: Self.size(context.environment.controlSize))
        guard bar.selectedSegment != selection else { return }
        // The system's bar slides its glass only where AppKit animates what is set on it.
        if slides, selection >= 0, bar.selectedSegment >= 0, bar.window != nil, !context.environment.accessibilityReduceMotion {
            NSAnimationContext.animate(PageSlide.animation) { bar.selectedSegment = selection }
        } else {
            bar.selectedSegment = selection
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView bar: Bar, context: Context) -> CGSize? { bar.intrinsicContentSize }

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    private static func size(_ size: ControlSize) -> NSControl.ControlSize {
        switch size {
        case .mini: .mini
        case .small: .small
        case .large: .large
        case .extraLarge: .extraLarge
        default: .regular
        }
    }

    final class Coordinator: NSObject {
        var selection: Binding<Int>

        init(selection: Binding<Int>) { self.selection = selection }

        @objc func changed(_ bar: NSSegmentedControl) {
            selection.wrappedValue = bar.selectedSegment
            // Not taken (a page that cannot be edited on Settings' stage): the bar shows what is.
            DispatchQueue.main.async { [weak self, weak bar] in
                guard let self, let bar, bar.selectedSegment != selection.wrappedValue else { return }
                bar.selectedSegment = selection.wrappedValue
            }
        }
    }

    final class Bar: NSSegmentedControl {
        private var segments: [Segment] = []
        private var showsHelp = false
        private var measured: NSSize?

        /// The island's panel is never key: without this the first click would only be spent on it.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override var intrinsicContentSize: NSSize {
            if let measured { return measured }
            let size = super.intrinsicContentSize
            measured = size
            return size
        }

        /// Measured for the screen it is on: once more when it comes into a window or to another screen.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil { remeasure() }
        }

        override func viewDidChangeBackingProperties() {
            super.viewDidChangeBackingProperties()
            remeasure()
        }

        private func remeasure() {
            guard let old = measured else { return }
            measured = nil
            if intrinsicContentSize != old { invalidateIntrinsicContentSize() }
        }

        func show(_ new: [Segment], help: Bool, size: NSControl.ControlSize) {
            var isRemeasured = false
            if controlSize != size || font == nil || segments.isEmpty {
                controlSize = size
                font = .systemFont(ofSize: NSFont.systemFontSize(for: size))
                isRemeasured = true
            }
            if segments != new || showsHelp != help {
                if segmentCount != new.count { segmentCount = new.count }
                for (index, segment) in new.enumerated() where !segments.indices.contains(index) || segments[index] != segment || showsHelp != help {
                    setImage(Self.image(segment), forSegment: index)
                    setImageScaling(.scaleNone, forSegment: index)
                    setToolTip(help ? segment.title : nil, forSegment: index)
                }
                segments = new
                showsHelp = help
                isRemeasured = true
            }
            if isRemeasured {
                measured = nil
                invalidateIntrinsicContentSize()
            }
        }

        private static func image(_ segment: Segment) -> NSImage? {
            let image = segment.tint.flatMap { PageSymbolLabel.image(segment.symbol, tint: $0) }
                ?? NSImage(systemSymbolName: segment.symbol, accessibilityDescription: segment.title)
            image?.accessibilityDescription = segment.title
            return image
        }
    }
}
