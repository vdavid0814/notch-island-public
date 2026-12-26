import SwiftUI

/// 0.9.6's tiles: what is new at the notch, in photographs of it (`demo/picture`) and in the app's own views with made-up
/// content — nothing of what is on this Mac. With Reduce Motion, or while the page is hidden, nothing in them moves.
struct ActivityPictureView: View {
    let picture: ReleaseNotes.Highlight.ActivityPicture

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelHiding) private var panelHiding

    var body: some View {
        Group {
            switch picture {
            case .join: JoinTile()
            case .lyrics: LyricsDemoTile(animate: !reduceMotion && panelHiding?.isHidden != true)
            case .agent: AgentTile()
            case .lockScreen: LockScreenTile()
            case .live: LiveTile()
            case .icon: IconTile()
            case .nowPlaying: NowPlayingWordsTile()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.controlActiveState, .key)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    fileprivate static func photo(_ name: String, _ type: String = "jpg") -> NSImage? {
        Bundle.main.url(forResource: name, withExtension: type, subdirectory: "SettingsPictures/WhatsNew").flatMap(NSImage.init(contentsOf:))
    }
}

/// A photograph's part, `crop` in its own pixels, `width` wide.
private struct PhotoPart: View {
    let image: NSImage?
    /// The whole photograph's size in the pixels `crop` is told in.
    let whole: CGSize
    let crop: CGRect
    let width: CGFloat

    var body: some View {
        let k = width / crop.width
        if let image {
            Image(nsImage: image).resizable().interpolation(.high)
                .frame(width: whole.width * k, height: whole.height * k)
                .offset(x: -crop.minX * k, y: -crop.minY * k)
                .frame(width: width, height: crop.height * k, alignment: .topLeading)
                .clipped()
        }
    }
}

/// The notice five minutes before a call, and the one that comes again as it starts.
private struct JoinTile: View {
    private static let images = [ActivityPictureView.photo("JoinSoon"), ActivityPictureView.photo("JoinNow")]
    private static let whole = CGSize(width: 808, height: 172)

    var body: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 13, bottomTrailingRadius: 13, style: .continuous)
        VStack(spacing: 16) {
            ForEach(Self.images.indices, id: \.self) { index in
                PhotoPart(image: Self.images[index], whole: Self.whole, crop: CGRect(origin: .zero, size: Self.whole), width: 270)
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(.white.opacity(0.14)) }
                    .shadow(color: (index == 0 ? Color.blue : .green).opacity(0.5), radius: 13)
            }
        }
        .scaled(CGSize(width: 276, height: 134))
    }
}

/// The Lyrics widget's own list, a made-up song running through four of its lines.
private struct LyricsDemoTile: View {
    let animate: Bool

    private static let lines = LyricsDemo.lines
    /// From a breath before the refrain to its last word.
    private static let from: TimeInterval = 26.4, to: TimeInterval = 40.2
    private static let size = CGSize(width: 176, height: 160)
    @State private var clock = PlaybackClock(elapsed: LyricsDemoTile.from, at: .now, rate: 0)
    @State private var moment = LyricsDemo.picture

    var body: some View {
        let list = CGSize(width: Self.size.width - 22 + 2 * LyricsScrollView.margin, height: Self.size.height - 16)
        Group {
            if animate {
                LyricsList(lines: Self.lines.map(\.text), timed: Self.lines, clock: clock, moment: moment, points: 17, isInteractive: false)
            } else {
                LyricsStill(lines: Self.lines.map(\.text), moment: LyricsDemo.picture, points: 17, size: list)
            }
        }
        .frame(width: list.width, height: list.height)
        .frame(width: Self.size.width, height: Self.size.height)
        .foregroundStyle(.white)
        .background(.black.opacity(0.5), in: .rect(cornerRadius: 19, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(.white.opacity(0.16)) }
        .shadow(color: .pink.opacity(0.5), radius: 14)
        .scaled(Self.size)
        .task(id: animate) {
            guard animate else { return }
            while !Task.isCancelled {
                clock = PlaybackClock(elapsed: Self.from, at: .now, rate: 1)
                // As `LyricsCenter` goes by it: awake at a change of line only.
                while !Task.isCancelled {
                    let position = clock.position(at: .now)
                    guard position < Self.to else { break }
                    let now = LyricsMoment(Self.lines, at: position)
                    if now != moment { moment = now }
                    let next = LyricsMoment.next(Self.lines, after: position) ?? 1
                    do { try await Task.sleep(for: .seconds(min(max(next, 0.02), Self.to - position))) } catch { return }
                }
            }
        }
    }
}

/// A coding agent's question: what it asks, and the two answers, each cut close out of one photograph.
private struct AgentTile: View {
    private static let image = ActivityPictureView.photo("Agent")
    private static let whole = CGSize(width: 928, height: 370)

    var body: some View {
        VStack(spacing: 10) {
            part(CGRect(x: 0, y: 52, width: 440, height: 204), shape: .rect(cornerRadius: 14, style: .continuous))
                .shadow(color: .orange.opacity(0.4), radius: 12)
            part(CGRect(x: 574, y: 256, width: 354, height: 100), shape: .rect(cornerRadius: 14, style: .continuous))
                .shadow(color: .green.opacity(0.5), radius: 12)
        }
        .scaled(CGSize(width: 190, height: 152))
    }

    private func part(_ crop: CGRect, shape: RoundedRectangle) -> some View {
        PhotoPart(image: Self.image, whole: Self.whole, crop: crop, width: 186)
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.16)) }
    }
}

/// The song's card on the Lock Screen.
private struct LockScreenTile: View {
    private static let image = ActivityPictureView.photo("LockScreen")
    private static let whole = CGSize(width: 810, height: 500)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        PhotoPart(image: Self.image, whole: Self.whole, crop: CGRect(origin: .zero, size: Self.whole), width: 190)
            .overlay(alignment: .bottom) {
                Image(systemName: "lock.fill").font(.system(size: 21, weight: .semibold)).foregroundStyle(.white.opacity(0.92))
                    .shadow(color: .black.opacity(0.4), radius: 3)
                    .padding(.bottom, 16)
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.16)) }
            .shadow(color: .indigo.opacity(0.65), radius: 13)
            .scaled(CGSize(width: 194, height: 122))
    }
}

/// Rows of the open island's own.
private struct LiveTile: View {
    /// Made up; the recording's time runs from the page's opening.
    @State private var since = Date.now.addingTimeInterval(-134)

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { LiveRow(item: $0, height: 40) }
        }
        .padding(.vertical, 5)
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(width: 236)
        .background(.black.opacity(0.42), in: .rect(cornerRadius: 20, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.16)) }
        .shadow(color: .red.opacity(0.4), radius: 13)
        .scaled(CGSize(width: 240, height: 134))
    }

    private var items: [LiveItem] {
        [LiveItem(id: "recording", kind: .recording, symbol: "record.circle", color: RecordingStyle.red, title: String(localized: "Recording the screen"),
                  text: "", since: since, action: "stop.fill"),
         LiveItem(id: "question", kind: .question, symbol: "hand.raised.fill", color: AgentStyle.waiting, title: String(localized: "Run a command"),
                  text: "Claude Code", action: "chevron.right"),
         LiveItem(id: "meeting", kind: .meeting, symbol: "video.fill", color: Color(red: 0.35, green: 0.62, blue: 1), title: String(localized: "Design Review"),
                  text: "5 min · Zoom", action: "video.fill")]
    }
}

/// The new icon in four of macOS's styles, as Icon Composer makes them from the app's own.
private struct IconTile: View {
    private static let icons = ["IconDefault", "IconDark", "IconClearDark", "IconTintedDark"].compactMap { ActivityPictureView.photo($0, "png") }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Self.icons.indices, id: \.self) { index in
                Image(nsImage: Self.icons[index]).resizable().interpolation(.high).frame(width: 54, height: 54)
            }
        }
        .shadow(color: .cyan.opacity(0.5), radius: 10)
        .scaled(CGSize(width: 228, height: 60))
    }
}

/// Now Playing with the words beside the player.
private struct NowPlayingWordsTile: View {
    var body: some View {
        DemoWidget(.nowPlaying, 9, 3, adding: [.lyrics])
            .shadow(color: .orange.opacity(0.45), radius: 14)
            .scaled(DemoWidget.size(9, 3))
    }
}
