import AppKit
import SwiftUI

/// macOS's own volume card, line for line (measured from its window's image, macOS 27 as of
/// Nov 24 2026, in the card's 308 × 66 pt capsule): the output's picture on the left and sixteen
/// segments, lit white up to the level, the rest grey. Where the island lies on macOS's card, every
/// line falls on its own, so nothing doubles where the fade style's glass lets it through.
struct SystemVolumeCardContent: View {
    let name: String

    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppModel.self) private var model

    static let size = SystemVolumeCard.Kind.volume.size
    /// The output's picture: its ink 25 × 18.5 pt, 19 pt in from the card's left edge.
    static let iconCenter = CGPoint(x: 31.5, y: 33.25)
    static let iconSize: CGFloat = 19
    /// The segments: sixteen (macOS's volume steps), 12.5 × 4 pt, 13.43 pt apart, from 62.5 pt.
    static let segments = (count: 16, first: 62.5, width: 12.5, pitch: 13.43, height: 4.0)
    static var barWidth: CGFloat { segments.pitch * CGFloat(segments.count - 1) + segments.width }
    static let barTop: CGFloat = 31
    /// The empty segments: white this faint over the card (#6A6A6A on #2B2B2B, measured); black on
    /// the light island.
    static func faint(_ scheme: ColorScheme) -> Color { scheme == .light ? .black : .white }
    static let trackOpacity = 0.3

    var body: some View {
        let reading = model.levels.reading(.volume)
        let level = reading.isMuted ? 0 : CGFloat(min(max(reading.value, 0), 1))
        ZStack(alignment: .topLeading) {
            Button { model.levels.toggleMute() } label: {
                Image(systemName: Self.symbol(forOutput: name))
                    .font(.system(size: Self.iconSize))
                    .symbolRenderingMode(.hierarchical)
                    .opacity(reading.isMuted ? 0.45 : 1)
            }
            .buttonStyle(.plain)
            .help(reading.isMuted ? "Unmute" : "Mute")
            .position(Self.iconCenter)
            segmentRow(Self.faint(colorScheme).opacity(Self.trackOpacity))
                .offset(x: Self.segments.first, y: Self.barTop)
            // The level in the theme's colour (white by default, as macOS's; black on the light
            // island, `SliderPicture.accent`), cut at the level, so a level between two steps lights
            // part of a segment.
            segmentRow(SliderPicture.accent(colorScheme))
                .mask(alignment: .leading) {
                    Rectangle().frame(width: Self.barWidth * level)
                }
                .opacity(level > 0 ? 1 : 0)
                .offset(x: Self.segments.first, y: Self.barTop)
            // The bar takes a click or a drag anywhere along it, as macOS's does.
            Color.clear
                .frame(width: Self.barWidth + 8, height: 22)
                .contentShape(.rect)
                .offset(x: Self.segments.first - 4, y: Self.barTop + Self.segments.height / 2 - 11)
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        model.island.isInteracting = true
                        let x = value.location.x - 4
                        let new = Double(min(max(x / Self.barWidth, 0), 1))
                        // Every percent, settled and clicked as every slider's (`SliderTicks.settle`).
                        if let settled = SliderTicks.settle(from: reading.value, to: new, in: 0...1) {
                            model.levels.set(.volume, to: settled)
                        }
                    }
                    .onEnded { _ in model.island.isInteracting = false })
                .accessibilityRepresentation {
                    Slider(value: Binding(get: { reading.value }, set: { model.levels.set(.volume, to: $0) }).sliderTicks(in: 0...1)) { Text("Volume") }
                }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }

    private func segmentRow(_ fill: Color) -> some View {
        HStack(spacing: Self.segments.pitch - Self.segments.width) {
            ForEach(0..<Self.segments.count, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(fill)
                    .frame(width: Self.segments.width, height: Self.segments.height)
            }
        }
        .frame(width: Self.barWidth, height: Self.segments.height, alignment: .leading)
    }

    /// The picture macOS's card shows for the output: the headphones' own, or a speaker.
    static func symbol(forOutput name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("airpods") || lower.contains("beats") {
            return AirPodsInfo(name: name, model: .init(name: name, productID: nil), left: nil, right: nil, chargingCase: nil, single: nil).symbol
        }
        if lower.contains("headphone") || lower.contains("headset") { return "headphones" }
        return "speaker.wave.2.fill"
    }
}

/// The volume over macOS's card under the notch: the card's lines, where macOS draws them (centred
/// under the notch, one point below the menu bar's height and `top` more).
struct SystemVolumeCovering: View {
    @Environment(AppModel.self) private var model
    /// The output's name, asked of CoreAudio once while the banner is up, not in every `body`.
    @State private var outputName = OutputName()

    var body: some View {
        let notch = model.layout.notch
        SystemVolumeCardContent(name: outputName.value)
            .padding(.top, notch.height + 1 + SystemVolumeCard.Kind.volume.top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Read on first use, then kept for the view's life.
private final class OutputName {
    lazy var value = LiquidCard.outputName()
}

/// The AirPods over macOS's card under the notch, the same way.
struct SystemAirPodsCovering: View {
    let info: AirPodsInfo

    @Environment(AppModel.self) private var model

    var body: some View {
        let notch = model.layout.notch
        LiquidAirPodsContent(info: info)
            .frame(width: SystemVolumeCard.Kind.airPods.size.width, height: SystemVolumeCard.Kind.airPods.size.height)
            .padding(.top, notch.height + 1 + SystemVolumeCard.Kind.airPods.top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
