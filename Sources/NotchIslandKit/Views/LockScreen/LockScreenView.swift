import SwiftUI

/// The lock-screen window's root.
struct LockScreenRoot: View {
    let model: AppModel

    var body: some View {
        LockScreenView()
            .environment(model)
            .environment(\.appearsActive, true)
            .environment(\.colorScheme, .dark)
            .foregroundStyle(.white)
    }
}

/// The notch on the Lock Screen: the island's pill, and the song's card under the pointer. Always black, as the iPhone's
/// island is there: it lies over any wallpaper and next to macOS's own clock.
struct LockScreenView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let lock = model.lockScreen, layout = model.layout
        if let content = lock.content {
            let isOpen = lock.isOpen
            let size = LockScreenLayout.size(layout, pill: content.pill, isOpen: isOpen)
            let shape = IslandShape(bottomRadius: isOpen ? LockScreenLayout.cardRadius : layout.bottomRadius(for: .compact(.nowPlaying)),
                                    shoulderRadius: isOpen ? LockScreenLayout.cardShoulder : layout.shoulderRadius(for: .compact(.nowPlaying)))
            Color.clear
                .overlay(alignment: .top) {
                    if isOpen {
                        LockScreenCard(size: size, pill: content.pill)
                            .transition(.opacity)
                    } else {
                        LockScreenPill(pill: content.pill)
                            .id(content.pill)
                            .transition(.opacity)
                    }
                }
                .frame(width: size.width, height: size.height)
                .background { shape.fill(.black) }
                .clipShape(shape)
                .containerShape(shape)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}

/// Beside the notch, as the island has it.
struct LockScreenPill: View {
    let pill: LockScreenContent.Pill

    @Environment(AppModel.self) private var model

    var body: some View {
        let layout = model.layout, height = layout.notch.height
        let split = NotchSplit(layout: layout, presentation: .compact(pill == .song ? .nowPlaying : .timer),
                               outerInset: Metrics.Compact.inset, clearance: Metrics.Compact.notchClearance)
        let glyph = max(0, height - 2 * Metrics.Compact.inset)
        switch pill {
        case .song: NowPlayingCompact(split: split, height: height, glyphSide: glyph)
        case .countdown: TimerCompact(mode: .countdown, split: split, height: height, glyphSide: glyph)
        case .stopwatch: TimerCompact(mode: .stopwatch, split: split, height: height, glyphSide: glyph)
        case .charge:
            let level = model.power.state.level
            NotchSplitBand(split: split, height: height) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: glyph * 0.56, weight: .semibold))
                    .foregroundStyle(.green)
                    .frame(width: glyph, height: glyph)
            } trailing: {
                Text("\(level)%")
                    .font(.callout.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(Motion.content, value: level)
                    .lineLimit(1)
                    .minimumScaleFactor(Metrics.Compact.timeMinimumScale)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Charging, \(level) percent"))
        }
    }
}

/// The song, its controls and its line; a timer that runs beside the notch.
struct LockScreenCard: View {
    let size: CGSize
    let pill: LockScreenContent.Pill

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let inset: CGFloat = 14
    private static let cover: CGFloat = 50

    var body: some View {
        let media = model.media, height = model.layout.notch.height, side = max(0, height - 2 * Metrics.Compact.inset)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                timer
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                Spacer(minLength: model.layout.notch.width)
                EqualizerView(isAnimating: media.isPlaying && !reduceMotion && !model.activity.prefersReducedWork,
                              onBattery: model.power.isOnBattery, size: CGSize(width: side, height: side * 0.8),
                              barWidth: side * Metrics.Compact.equalizerBarShare, tint: media.artworkColor,
                              palette: media.artworkPalette)
                    .frame(width: side, height: side * 0.8)
                    .accessibilityHidden(true)
            }
            .frame(height: height)
            HStack(spacing: 10) {
                ArtworkView(image: media.artwork, bundleIdentifier: media.item?.bundleIdentifier, minimumRadius: 9)
                    .frame(width: Self.cover, height: Self.cover)
                VStack(alignment: .leading, spacing: 1) {
                    MarqueeTitle(text: media.item?.title ?? "", fontSize: 15.5, color: .white, hold: 1.2, isLeading: true)
                        .frame(height: 20)
                    // A station has none: its name alone, in the middle.
                    if let artist = media.item?.artist, !artist.isEmpty {
                        MarqueeTitle(text: artist, fontSize: 12.5, color: .white.withAlphaComponent(0.6), weight: .medium,
                                     hold: 1.2, isLeading: true)
                            .frame(height: 17)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: [media.item?.title, media.item?.artist].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")))
                HStack(spacing: 8) {
                    button("backward.fill", String(localized: "Previous"), .previous)
                    button(media.isPlaying ? "pause.fill" : "play.fill",
                           media.isPlaying ? String(localized: "Pause") : String(localized: "Play"), .togglePlayPause)
                    button("forward.fill", String(localized: "Next"), .next)
                }
            }
            .frame(height: Self.cover)
            PlaybackScrubber(clock: media.clock, duration: media.item?.duration, isPlaying: media.isPlaying,
                             track: (media.item?.title ?? "") + "\n" + (media.item?.artist ?? ""))
                .frame(height: 34)
                .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LockScreenLayout.cardShoulder + Self.inset)
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    /// The timer whose place the card took.
    @ViewBuilder private var timer: some View {
        switch pill {
        case .countdown:
            Label { CountdownReadout(state: model.timers.countdown) } icon: { Image(systemName: "timer") }
                .labelIconToTitleSpacing(5)
        case .stopwatch:
            Label { StopwatchReadout(state: model.timers.stopwatch) } icon: { Image(systemName: "stopwatch") }
                .labelIconToTitleSpacing(5)
        case .song, .charge: EmptyView()
        }
    }

    private func button(_ symbol: String, _ name: String, _ command: MediaCommand) -> some View {
        Button {
            model.lockScreen.press(command)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 34, height: 34)
                .contentShape(.circle)
                .glassEffect(Glass.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(name))
    }
}
