import AppKit
import SwiftUI

/// A handle on a selection's outline: the four corners and the middle of each edge. The board
/// resizes widgets by their corners only.
enum ResizeHandle: CaseIterable {
    case topLeading, top, topTrailing, leading, trailing, bottomLeading, bottom, bottomTrailing

    static let corners: [ResizeHandle] = [.topLeading, .topTrailing, .bottomLeading, .bottomTrailing]

    /// The handles shown on `rect` (on screen) with handles `size` wide: the middles of its sides
    /// always, its corners where three fit in a row both ways (a flat part's corners would sit on
    /// the middles of its ends).
    static func shown(on rect: CGRect, size: CGFloat) -> [ResizeHandle] {
        let room = 3 * size + 2
        guard rect.width < room || rect.height < room else { return allCases }
        return allCases.filter { !corners.contains($0) }
    }

    /// Where the handles of a part on `rect` sit: on it, or round it where it is so small that they would cover
    /// each other, and all of it (a thin line, a dot).
    static func outline(round rect: CGRect, size: CGFloat) -> CGRect {
        let least = 2 * size + 2
        return rect.insetBy(dx: min((rect.width - least) / 2, 0), dy: min((rect.height - least) / 2, 0))
    }

    /// The vertical edge it drags: -1 the leading one, 1 the trailing one, 0 neither.
    var horizontal: Int {
        switch self {
        case .topLeading, .leading, .bottomLeading: -1
        case .top, .bottom: 0
        case .topTrailing, .trailing, .bottomTrailing: 1
        }
    }

    /// The horizontal edge it drags: -1 the top, 1 the bottom, 0 neither.
    var vertical: Int {
        switch self {
        case .topLeading, .top, .topTrailing: -1
        case .leading, .trailing: 0
        case .bottomLeading, .bottom, .bottomTrailing: 1
        }
    }

    var movesLeading: Bool { horizontal < 0 }
    var movesTop: Bool { vertical < 0 }

    /// The pointer over it: the system's resize arrows for its edge or corner.
    var pointer: PointerStyle {
        let position: FrameResizePosition = switch self {
        case .topLeading: .topLeading
        case .top: .top
        case .topTrailing: .topTrailing
        case .leading: .leading
        case .trailing: .trailing
        case .bottomLeading: .bottomLeading
        case .bottom: .bottom
        case .bottomTrailing: .bottomTrailing
        }
        return .frameResize(position: position)
    }

    /// Where it sits on `frame`.
    func position(on frame: CGRect) -> CGPoint {
        CGPoint(x: horizontal < 0 ? frame.minX : horizontal > 0 ? frame.maxX : frame.midX,
                y: vertical < 0 ? frame.minY : vertical > 0 ? frame.maxY : frame.midY)
    }

    /// `start` with this handle's edges moved by `translation`, never smaller than `minimum`.
    func resized(_ start: CGRect, by translation: CGSize, minimum: CGSize) -> CGRect {
        var minX = start.minX, maxX = start.maxX, minY = start.minY, maxY = start.maxY
        if horizontal < 0 { minX = min(start.minX + translation.width, maxX - minimum.width) }
        else if horizontal > 0 { maxX = max(start.maxX + translation.width, minX + minimum.width) }
        if vertical < 0 { minY = min(start.minY + translation.height, maxY - minimum.height) }
        else if vertical > 0 { maxY = max(start.maxY + translation.height, minY + minimum.height) }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

struct HandleDot: View {
    /// Its pointer is on the pointers' stack.
    @State private var isPushed = false

    var body: some View {
        Circle()
            .fill(.white)
            .overlay(Circle().strokeBorder(Color.islandAccent, lineWidth: 2))
            .frame(width: 12, height: 12)
            .shadow(color: .black.opacity(0.4), radius: 2)
            .frame(width: 26, height: 26)
            .contentShape(.rect)
            .onHover(perform: point)
            // Gone from under the pointer (another widget picked, the editor closed), it is never left: the crosshair stayed
            // over the whole app.
            .onDisappear { point(false) }
    }

    private func point(_ isInside: Bool) {
        guard isInside != isPushed else { return }
        isPushed = isInside
        if isInside { NSCursor.crosshair.push() } else { NSCursor.pop() }
    }
}
