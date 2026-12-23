import SwiftUI

/// The eight handles round a part in the panel under Customize's editor — a button's symbol, a line, a time,
/// a shape — drawn and found alike in each: small squares on its corners and the middles of its sides.
enum PanelHandles {
    /// A handle round a part: -1, 0 or 1 on each axis from its middle.
    struct Handle: Hashable {
        let x: Int
        let y: Int

        var position: FrameResizePosition {
            switch (x, y) {
            case (-1, -1): .topLeading
            case (0, -1): .top
            case (1, -1): .topTrailing
            case (-1, 0): .leading
            case (1, 0): .trailing
            case (-1, 1): .bottomLeading
            case (0, 1): .bottom
            default: .bottomTrailing
            }
        }
    }

    static let all: [Handle] = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
        .map { Handle(x: $0.0, y: $0.1) }

    /// A handle's side on screen.
    static let size: CGFloat = 5
    /// From the part's edge to the handles' middles.
    static let pad: CGFloat = 2
    /// A press this near a handle's middle takes it (on screen).
    static let reach: CGFloat = 5

    /// Those there is room for: the middles of its sides always, its corners where there is room
    /// for three in a row both ways.
    static func shown(round frame: CGRect) -> [Handle] {
        let room = 3 * size + 2
        let corners = frame.height + 2 * pad >= room && frame.width + 2 * pad >= room
        return all.filter { handle in corners || handle.x == 0 || handle.y == 0 }
    }

    static func position(of handle: Handle, round frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX + CGFloat(handle.x) * (frame.width / 2 + pad),
                y: frame.midY + CGFloat(handle.y) * (frame.height / 2 + pad))
    }

    /// The handle a press at `point` takes: the nearest within reach.
    static func hit(_ point: CGPoint, round frame: CGRect) -> Handle? {
        shown(round: frame)
            .map { ($0, hypot(position(of: $0, round: frame).x - point.x, position(of: $0, round: frame).y - point.y)) }
            .filter { $0.1 <= reach }
            .min { $0.1 < $1.1 }?.0
    }

    /// The handles drawn round `frame`.
    static func drawn(round frame: CGRect) -> some View {
        ForEach(shown(round: frame), id: \.self) { handle in
            Rectangle()
                .fill(.white)
                .frame(width: size, height: size)
                .overlay { Rectangle().strokeBorder(.black.opacity(0.5), lineWidth: 1) }
                .position(position(of: handle, round: frame))
        }
        .allowsHitTesting(false)
    }
}
