import SwiftUI

/// Where a system symbol's ink is, from its frame's middle, at one point of size: read once each from a
/// picture of it at a large size (a symbol's frame has room round it, and play's ink sits to its right).
@MainActor enum SymbolInk {
    private static var known: [String: CGRect] = [:]
    private static let reference: CGFloat = 100
    /// Fainter than this (of 255) is not ink: the last fringe of an edge.
    private static let threshold: UInt8 = 8

    static func bounds(of symbol: String) -> CGRect {
        if let rect = known[symbol] { return rect }
        // As `WidgetSymbol` sets it.
        let renderer = ImageRenderer(content: Image(systemName: symbol).font(.system(size: reference, weight: .semibold)).foregroundStyle(.white))
        renderer.scale = 1
        let rect = renderer.cgImage.flatMap { ink(in: $0) }.map {
            CGRect(x: $0.minX / reference, y: $0.minY / reference, width: $0.width / reference, height: $0.height / reference)
        } ?? CGRect(x: -0.5, y: -0.5, width: 1, height: 1)
        known[symbol] = rect
        return rect
    }

    /// The smallest rectangle holding every pixel drawn in `image`, from its middle; nil: an empty one.
    static func ink(in image: CGImage) -> CGRect? {
        let width = image.width, height = image.height
        var alpha = [UInt8](repeating: 0, count: width * height)
        let isDrawn = alpha.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard isDrawn else { return nil }
        var left = width, right = -1, top = height, bottom = -1
        // The bitmap's first row is the picture's top.
        for y in 0..<height {
            for x in 0..<width where alpha[y * width + x] > threshold {
                left = min(left, x)
                right = max(right, x)
                top = min(top, y)
                bottom = max(bottom, y)
            }
        }
        guard left <= right else { return nil }
        return CGRect(x: CGFloat(left) - CGFloat(width) / 2, y: CGFloat(top) - CGFloat(height) / 2,
                      width: CGFloat(right - left + 1), height: CGFloat(bottom - top + 1))
    }
}
