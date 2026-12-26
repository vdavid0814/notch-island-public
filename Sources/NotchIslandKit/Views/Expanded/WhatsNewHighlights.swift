import SwiftUI

/// What's New's first page: the version's highlights as tiles of pictures round its title, and More
/// Details, which leads to every change in cards by topic (`WhatsNewContent`). As high as three rows of
/// cards (`ReleaseNotes.highlightRows`): the left and right columns two tiles each, the middle a wide
/// one over the title and two under it.
struct WhatsNewHighlights: View {
    let notes: ReleaseNotes
    let more: () -> Void
    let close: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The tiles come in one after another as the page opens.
    @State private var tilesIn = false
    /// The trial slider and the opening picture share this value only while the page is open.
    @State private var previewBounce = Motion.defaultBounceLevel

    var body: some View {
        VStack(spacing: Metrics.Spacing.small) {
            HStack {
                Spacer()
                Button("Done", systemImage: "checkmark", action: close)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .labelStyle(.iconOnly)
                    .help("Close")
            }
            GeometryReader { proxy in
                bento(in: CGSize(width: proxy.size.width - 8, height: proxy.size.height - 8))
                    .padding(4)
            }
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("What's new in NotchIsland \(notes.version)"))
        .onAppear {
            if reduceMotion { tilesIn = true } else { withAnimation(.spring(duration: 0.6, bounce: 0.2)) { tilesIn = true } }
        }
    }

    private func bento(in size: CGSize) -> some View {
        let gap = InfoRow<EmptyView>.spacing
        let column = (size.width - 3 * gap) / 4
        let upper = ((size.height - gap) * 0.55).rounded()
        let lower = size.height - gap - upper
        let wide = 2 * column + gap
        let top = (size.height * 0.33).rounded()
        let bottom = (size.height * 0.28).rounded()
        return HStack(alignment: .top, spacing: gap) {
            VStack(spacing: gap) {
                tile(0).frame(width: column, height: upper)
                tile(1).frame(width: column, height: lower)
            }
            VStack(spacing: gap) {
                tile(2).frame(width: wide, height: top)
                hero.frame(width: wide, height: size.height - top - bottom - 2 * gap)
                HStack(spacing: gap) {
                    tile(3).frame(width: column, height: bottom)
                    tile(4).frame(width: column, height: bottom)
                }
            }
            VStack(spacing: gap) {
                tile(5).frame(width: column, height: upper)
                tile(6).frame(width: column, height: lower)
            }
        }
    }

    @ViewBuilder private func tile(_ index: Int) -> some View {
        if notes.highlights.indices.contains(index) {
            let item = notes.highlights[index]
            let wide = index == 2
            let compact = index == 3 || index == 4
            let layout = wide ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 7))
            layout {
                HighlightVisual(visual: item.visual, previewBounce: $previewBounce)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                VStack(spacing: 4) {
                    Text(item.title)
                        .font(.system(size: wide ? 18 : 15.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(wide ? 2 : 1).minimumScaleFactor(0.83)
                    if !item.caption.isEmpty {
                        Text(item.caption)
                            .font(.system(size: wide ? 13.5 : 12.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.84))
                            .lineLimit(wide ? 5 : compact ? 2 : 3)
                            .minimumScaleFactor(0.87)
                    }
                }
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.6), radius: 2)
                .frame(maxWidth: .infinity)
                .frame(width: wide ? 162 : nil)
                .layoutPriority(1)
            }
            .padding(.horizontal, 12).padding(.vertical, compact ? 10 : 12)
            .background(LinearGradient(colors: [.clear, .black.opacity(0.26)], startPoint: .center, endPoint: .bottom),
                        in: .rect(cornerRadius: 20))
            .infoTileBackground(radius: 20)
            .accessibilityElement(children: .contain)
            .opacity(tilesIn ? 1 : 0)
            .scaleEffect(tilesIn ? 1 : 0.94)
            .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.15).delay(0.04 * Double(index)), value: tilesIn)
        }
    }

    private var hero: some View {
        VStack(spacing: 7) {
            Text(verbatim: "NotchIsland \(notes.version)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.white.opacity(0.1), in: .capsule)
                .overlay { Capsule().strokeBorder(.white.opacity(0.14)) }
            Text("What's \(Text("New").foregroundStyle(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing)))")
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !notes.summary.isEmpty {
                Text(notes.summary)
                    .font(.system(size: 14.5))
                    .foregroundStyle(.white.opacity(0.84))
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.9)
                    .padding(.horizontal, 12)
            }
            Button(action: more) {
                HStack(spacing: 6) {
                    Text("More Details")
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 14, weight: .semibold))
                .padding(.horizontal, 6)
            }
            .buttonStyle(.glassProminent)
            .tint(.blue)
            .controlSize(.large)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct HighlightVisual: View {
    let visual: ReleaseNotes.Highlight.Visual
    @Binding var previewBounce: Double

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Group {
                switch visual {
                case .track(let picture): TrackPictureView(picture: picture)
                case .island(let picture): IslandPictureView(picture: picture, bounce: $previewBounce)
                case .widget(let picture): WidgetPictureView(picture: picture)
                case .activity(let picture): ActivityPictureView(picture: picture)
                case .bubbles(let bubbles): Bubbles(bubbles: bubbles, size: size)
                case let .gauge(value, unit, fraction, tint, note):
                    Gauge(value: value, unit: unit, fraction: fraction, tint: tint, note: note,
                          diameter: min(size.width, size.height) - 4)
                case .bars(let bars): Bars(bars: bars, height: size.height)
                case let .flow(from, into): Flow(from: from, into: into, size: size)
                case let .iconStyles(symbol, tint): IconStyles(symbol: symbol, tint: tint, size: size)
                case let .orbit(center, around): Orbit(center: center, around: around, size: size)
                }
            }
            .frame(width: size.width, height: size.height)
        }
    }
}

/// A round, glossy symbol: its colour lighter at the top, a shine over it, a glow of it under it.
private struct GlossyBubble: View {
    let bubble: ReleaseNotes.Highlight.Bubble
    let diameter: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [bubble.tint.mix(with: .white, by: 0.35), bubble.tint,
                                                  bubble.tint.mix(with: .black, by: 0.15)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(RadialGradient(colors: [.white.opacity(0.5), .clear], center: UnitPoint(x: 0.32, y: 0.22),
                                         startRadius: 0, endRadius: diameter * 0.45))
            Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1)
            Image(systemName: bubble.symbol)
                .font(.system(size: diameter * 0.42, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: bubble.tint.opacity(0.45), radius: diameter * 0.16, y: diameter * 0.08)
    }
}

private struct Bubbles: View {
    let bubbles: [ReleaseNotes.Highlight.Bubble]
    let size: CGSize

    var body: some View {
        let count = CGFloat(max(1, bubbles.count))
        // Overlapping by a fifth; the middle one a little larger than the rest.
        let diameter = min(size.height * 0.8, size.width / (count - 0.2 * (count - 1)) * 0.92)
        let middle = Double(bubbles.count - 1) / 2
        HStack(spacing: -diameter * 0.2) {
            ForEach(bubbles.indices, id: \.self) { index in
                let off = abs(Double(index) - middle)
                GlossyBubble(bubble: bubbles[index], diameter: diameter * (1 - 0.07 * off))
                    .zIndex(-off)
            }
        }
    }
}

/// A ring of ticks filled to `fraction` from the lower left, the number in it.
private struct Gauge: View {
    let value: String
    let unit: String
    let fraction: Double
    let tint: Color
    let note: String
    let diameter: CGFloat

    var body: some View {
        let line = max(8, diameter * 0.09)
        let filled = 0.75 * min(1, max(0, fraction))
        ZStack {
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: line, dash: [2, 3]))
            Circle()
                .trim(from: 0, to: filled)
                .stroke(AngularGradient(colors: [tint.mix(with: .white, by: 0.4), tint], center: .center,
                                        startAngle: .zero, endAngle: .degrees(270)),
                        style: StrokeStyle(lineWidth: line, dash: [2, 3]))
            Circle()
                .fill(.white)
                .frame(width: line * 1.3, height: line * 1.3)
                .shadow(color: tint, radius: 4)
                .offset(x: diameter / 2 - line / 2)
                .rotationEffect(.degrees(360 * filled))
        }
        .rotationEffect(.degrees(135))
        .frame(width: diameter - line, height: diameter - line)
        .overlay {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(verbatim: value).font(.system(size: diameter * 0.26, weight: .bold, design: .rounded))
                    Text(verbatim: unit).font(.system(size: diameter * 0.1, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.7))
                }
                .foregroundStyle(.white)
                if !note.isEmpty {
                    Text(note).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.55))
                }
            }
        }
    }
}

/// Before and after: bars as high as their amounts, the last in its colour.
private struct Bars: View {
    let bars: [ReleaseNotes.Highlight.Bar]
    let height: CGFloat

    var body: some View {
        let most = bars.map(\.amount).max() ?? 1
        let room = max(20, height - 44)
        HStack(alignment: .bottom, spacing: 18) {
            ForEach(bars.indices, id: \.self) { index in
                let bar = bars[index]
                VStack(spacing: 5) {
                    Text(verbatim: bar.value)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                        .fixedSize()
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(LinearGradient(colors: [bar.tint.mix(with: .white, by: 0.3), bar.tint],
                                             startPoint: .top, endPoint: .bottom))
                        .opacity(index == bars.count - 1 ? 1 : 0.45)
                        .frame(width: 40, height: max(10, room * bar.amount / most))
                        .shadow(color: index == bars.count - 1 ? bar.tint.opacity(0.4) : .clear, radius: 8, y: 3)
                    Text(verbatim: bar.label)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
    }
}

/// Small symbols in a column, an arrow, and the one they go into.
private struct Flow: View {
    let from: [ReleaseNotes.Highlight.Bubble]
    let into: ReleaseNotes.Highlight.Bubble
    let size: CGSize

    var body: some View {
        let small = min(30, (size.height - 12) / CGFloat(max(1, from.count)) - 4)
        HStack(spacing: 10) {
            VStack(spacing: 6) {
                ForEach(from.indices, id: \.self) { GlossyBubble(bubble: from[$0], diameter: small) }
            }
            Image(systemName: "chevron.right.2")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white.opacity(0.45))
            GlossyBubble(bubble: into, diameter: min(size.height * 0.75, size.width - small - 50))
        }
    }
}

/// One symbol as an icon in each of macOS's styles, named under it.
private struct IconStyles: View {
    let symbol: String
    let tint: Color
    let size: CGSize

    var body: some View {
        let side = min((size.width - 16) / 3, size.height * 0.55)
        HStack(spacing: 8) {
            style(String(localized: "Clear"), side: side) {
                RoundedRectangle(cornerRadius: side * 0.26, style: .continuous).fill(.white.opacity(0.14))
                    .overlay { RoundedRectangle(cornerRadius: side * 0.26, style: .continuous).strokeBorder(.white.opacity(0.4)) }
                    .overlay { glyph(side).foregroundStyle(.white) }
            }
            style(String(localized: "Dark"), side: side) {
                RoundedRectangle(cornerRadius: side * 0.26, style: .continuous).fill(.black)
                    .overlay { RoundedRectangle(cornerRadius: side * 0.26, style: .continuous).strokeBorder(.white.opacity(0.18)) }
                    .overlay { glyph(side).foregroundStyle(LinearGradient(colors: [tint.mix(with: .white, by: 0.3), tint],
                                                                          startPoint: .top, endPoint: .bottom)) }
            }
            style(String(localized: "Tinted"), side: side) {
                RoundedRectangle(cornerRadius: side * 0.26, style: .continuous)
                    .fill(LinearGradient(colors: [.orange.mix(with: .black, by: 0.45), .orange.mix(with: .black, by: 0.7)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay { glyph(side).foregroundStyle(.orange.mix(with: .white, by: 0.35)) }
            }
        }
    }

    private func glyph(_ side: CGFloat) -> some View {
        Image(systemName: symbol).font(.system(size: side * 0.44, weight: .semibold))
    }

    private func style(_ name: String, side: CGFloat, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: 6) {
            icon().frame(width: side, height: side)
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
            Text(name).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.white.opacity(0.6))
        }
    }
}

/// A large symbol, smaller ones round it at even steps.
private struct Orbit: View {
    let center: ReleaseNotes.Highlight.Bubble
    let around: [ReleaseNotes.Highlight.Bubble]
    let size: CGSize

    var body: some View {
        let big = min(size.width, size.height) * 0.48
        let radius = big * 0.82
        let small = big * 0.46
        ZStack {
            Circle().strokeBorder(.white.opacity(0.1), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .frame(width: 2 * radius, height: 2 * radius)
            GlossyBubble(bubble: center, diameter: big)
            ForEach(around.indices, id: \.self) { index in
                let angle = Angle.degrees(-90 + 360 * Double(index) / Double(max(1, around.count)) + 30)
                GlossyBubble(bubble: around[index], diameter: small)
                    .offset(x: radius * cos(angle.radians), y: radius * sin(angle.radians))
            }
        }
    }
}

/// 0.9.3.1's tiles. Nothing in them is made up where something real exists: the island in
/// its real photographs (demo/track, Title and Details), apps by their own icons from this Mac, settings
/// with macOS's own controls and their real names, the backdrop macOS's own wallpaper, a title's colour
/// worked out from its cover by the same code the island uses. Each drawn on a fixed canvas, scaled
/// into its tile.
private struct TrackPictureView: View {
    let picture: ReleaseNotes.Highlight.TrackPicture

    /// A made-up song: its cover drawn here (as `DemoDirector.pictureTrack` draws the demo's), its title
    /// colour from `ArtworkDecoder`, as `MediaController` takes it.
    struct Song {
        let title: String
        let subtitle: String
        let cover: NSImage
        let color: Color

        init(_ title: String, _ subtitle: String, _ from: NSColor, _ to: NSColor) {
            self.title = title
            self.subtitle = subtitle
            let side = 128.0
            cover = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
                NSGradient(starting: from, ending: to)?.draw(in: rect, angle: -45)
                return true
            }
            let image = cover.cgImage(forProposedRect: nil, context: nil, hints: nil)
            color = image.flatMap { ArtworkDecoder.averageColorNow($0)?.accent }.map { Color($0) } ?? .pink
        }
    }

    private static let songs = [
        Song("Island Lights", "The Notches", .systemPink, .systemOrange),
        Song("Midnight Drive", "Ocean Avenue", .systemBlue, .systemTeal),
        Song("Purple Skies", "Violet Days", .systemPurple, .systemIndigo),
    ]
    private static let titlePhoto = photo("TrackTitle")
    private static let detailsPhoto = photo("TrackDetails")
    private static let musicIcon = appIcon("com.apple.Music")
    /// The browsers on this Mac, by their own icons; Safari is always there.
    private static let browsers = ["com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox",
                                   "company.thebrowser.Browser", "com.brave.Browser", "com.microsoft.edgemac"]
        .compactMap { appIcon($0) }.prefix(3)

    private static func photo(_ name: String) -> NSImage? {
        Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "SettingsPictures/WhatsNew")
            .flatMap(NSImage.init(contentsOf:))
    }

    private static func appIcon(_ bundleID: String) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    private var canvas: CGSize {
        switch picture {
        case .hero: CGSize(width: 380, height: 104)
        case .browser: CGSize(width: 232, height: 112)
        case .tint: CGSize(width: 224, height: 112)
        case .restore: CGSize(width: 204, height: 196)
        default: CGSize(width: 184, height: 196)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = max(0.01, min(1.6, proxy.size.width / canvas.width, proxy.size.height / canvas.height))
            content
                .foregroundStyle(.white)
                .frame(width: canvas.width, height: canvas.height)
                .scaleEffect(scale)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder private var content: some View {
        switch picture {
        case .looks:
            // The two looks, the new one marked: as macOS's Appearance picker, the chosen one ringed.
            VStack(spacing: 10) {
                choice(Text("Title only"), Self.titlePhoto, new: false)
                choice(Text("Details"), Self.detailsPhoto, new: true)
            }
        case .hero:
            // The island itself, lit by its cover's colours.
            ZStack {
                HStack(spacing: -60) {
                    glow(Color(nsColor: .systemPink))
                    glow(Color(nsColor: .systemOrange))
                }
                island(Self.detailsPhoto, width: 300)
            }
        case .coverColor:
            // Three covers, each title in the colour the island takes from it.
            VStack(spacing: 9) {
                ForEach(Self.songs, id: \.title) { song in
                    HStack(spacing: 10) {
                        Image(nsImage: song.cover)
                            .resizable()
                            .frame(width: 42, height: 42)
                            .clipShape(.rect(cornerRadius: 9, style: .continuous))
                            .shadow(color: song.color.opacity(0.75), radius: 14, y: 3)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: song.title)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(song.color)
                            Text(verbatim: song.subtitle)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(7)
                    .background(song.color.opacity(0.12), in: .rect(cornerRadius: 14, style: .continuous))
                    .shadow(color: song.color.opacity(0.25), radius: 12)
                }
            }
        case .once:
            // NotchIsland's title stays; Apple Music's own notification of the same song goes.
            VStack(alignment: .leading, spacing: 12) {
                labelled(Text(verbatim: "NotchIsland"), icon: AppMark.icon) {
                    island(Self.titlePhoto, width: 146)
                }
                labelled(Text(verbatim: "Apple Music"), icon: Self.musicIcon) {
                    notification
                        .opacity(0.4)
                        .overlay {
                            Capsule().fill(Color(nsColor: .systemRed)).frame(height: 2.5).padding(.horizontal, -4)
                                .rotationEffect(.degrees(-9))
                        }
                }
            }
        case .browser:
            VStack(spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(Self.browsers.indices, id: \.self) { index in
                        Image(nsImage: Self.browsers[index]).resizable().frame(width: 44, height: 44)
                            .shadow(color: Color(nsColor: .systemBlue).opacity(0.55), radius: 12, y: 3)
                    }
                }
                HStack(spacing: 8) {
                    Text("Browser videos too")
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .fixedSize()
                    Spacer(minLength: 2)
                    Toggle("Browser videos too", isOn: .constant(true))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                        // Drawn as in a window in front, not greyed as the island's panel never is key.
                        .environment(\.controlActiveState, .key)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(width: 214)
                .background(.white.opacity(0.1), in: .rect(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.1)) }
                .shadow(color: Color.accentColor.opacity(0.35), radius: 12)
            }
        case .tint:
            // macOS's own light wallpaper, and the island's black blur over it at before's and now's strength.
            ZStack {
                DesktopBackdrop(style: .systemLight, detail: .swatch)
                DesktopBackdrop(style: .systemLight, detail: .swatch)
                    .blur(radius: 9, opaque: true)
                    .overlay { panes { Color.black.opacity($0) } }
                    .mask { panes { _ in Color.black }.clipShape(.rect) }
                panes { opacity in
                    VStack(spacing: 0) {
                        Text(verbatim: "\(Int(opacity * 100))%").font(.system(size: 22, weight: .bold, design: .rounded))
                        Text(opacity < 0.5 ? "Before" : "Now").font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .shadow(color: .black.opacity(0.35), radius: 3)
                }
            }
            .clipShape(.rect(cornerRadius: 16, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.2)) }
            .shadow(color: Color(red: 1, green: 0.85, blue: 0.65).opacity(0.35), radius: 16, y: 3)
        case .restore:
            // Music's own checkbox: off only while New Track is on, then back as it was.
            VStack(spacing: 6) {
                musicSetting(Text("While New Track is on"), on: false)
                Image(systemName: "arrow.down")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.4))
                musicSetting(Text("When New Track is off"), on: true)
            }
        }
    }

    /// The new Details' and the old Title's two panes on the wallpaper, each given its tint.
    private func panes(@ViewBuilder _ pane: @escaping (Double) -> some View) -> some View {
        HStack(spacing: 8) {
            // Each pane fills its half, so the labels sit in the middle of theirs.
            pane(0.3).frame(maxWidth: .infinity, maxHeight: .infinity).clipShape(.rect(cornerRadius: 11, style: .continuous))
            pane(0.6).frame(maxWidth: .infinity, maxHeight: .infinity).clipShape(.rect(cornerRadius: 11, style: .continuous))
        }
        .padding(12)
    }

    private func glow(_ color: Color) -> some View {
        Ellipse()
            .fill(RadialGradient(colors: [color.opacity(0.5), color.opacity(0.1), .clear], center: .center,
                                 startRadius: 0, endRadius: 110))
            .frame(width: 220, height: 120)
            .blur(radius: 16)
    }

    /// A photograph of the island, in its shape: square at the top, round at the bottom.
    @ViewBuilder private func island(_ image: NSImage?, width: CGFloat) -> some View {
        if let image {
            let shape = UnevenRoundedRectangle(bottomLeadingRadius: width * 0.09, bottomTrailingRadius: width * 0.09,
                                               style: .continuous)
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: width)
                .clipShape(shape)
                .overlay { shape.strokeBorder(.white.opacity(0.12)) }
                .shadow(color: Color(nsColor: .systemPink).opacity(0.45), radius: width * 0.08, y: 3)
        } else {
            GlossyBubble(bubble: .init(symbol: "music.note.list", tint: .pink), diameter: 44)
        }
    }

    private func choice(_ name: Text, _ image: NSImage?, new: Bool) -> some View {
        VStack(spacing: 5) {
            island(image, width: 168)
                .padding(3)
                .overlay {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(new ? Color.accentColor : .clear, lineWidth: 2.5)
                        .shadow(color: new ? Color.accentColor.opacity(0.6) : .clear, radius: 10)
                }
            HStack(spacing: 6) {
                if new {
                    Text("New")
                        .font(.system(size: 9.5, weight: .bold))
                        .textCase(.uppercase)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor, in: .capsule)
                }
                name
                    .font(.system(size: 12, weight: new ? .semibold : .regular))
                    .foregroundStyle(.white.opacity(new ? 0.95 : 0.6))
            }
        }
    }

    /// An app's own icon and name over what it shows.
    private func labelled(_ name: Text, icon: NSImage?, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                if let icon { Image(nsImage: icon).resizable().frame(width: 16, height: 16) }
                name.font(.system(size: 10.5, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
            }
            content()
        }
    }

    /// Apple Music's own notification of the new song, as macOS shows it: on Liquid Glass, Music's icon.
    private var notification: some View {
        HStack(spacing: 9) {
            if let icon = Self.musicIcon { Image(nsImage: icon).resizable().frame(width: 30, height: 30) }
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "Island Lights").font(.system(size: 12, weight: .semibold))
                Text(verbatim: "The Notches").font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.65))
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(9)
        .frame(width: 176)
        .glassEffect(.regular, in: .rect(cornerRadius: 16, style: .continuous))
        .shadow(color: Color(nsColor: .systemPink).opacity(0.4), radius: 12)
    }

    /// Music ▸ Settings ▸ General ▸ When song changes, as it is in one state of New Track.
    private func musicSetting(_ when: Text, on: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                when
                if on { Image(systemName: "arrow.uturn.backward").fontWeight(.bold) }
            }
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.white.opacity(0.6))
            HStack(spacing: 8) {
                if let icon = Self.musicIcon {
                    Image(nsImage: icon).resizable().frame(width: 22, height: 22)
                        .shadow(color: Color(nsColor: .systemPink).opacity(0.6), radius: 8)
                }
                Toggle("When song changes", isOn: .constant(on))
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .fixedSize()
                    .environment(\.controlActiveState, .key)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(.white.opacity(on ? 0.12 : 0.06), in: .rect(cornerRadius: 12, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.1)) }
            .shadow(color: on ? Color.accentColor.opacity(0.4) : .clear, radius: 12)
        }
        .frame(width: 204)
    }
}

/// 0.9.4. The opening and the graph use the same spring, controlled by the local preview slider.
private struct IslandPictureView: View {
    let picture: ReleaseNotes.Highlight.IslandPicture
    @Binding var bounce: Double
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelHiding) private var panelHiding
    private var hidden: Bool { panelHiding?.isHidden == true }

    private static let shelf = Bundle.main.url(forResource: "ShelfPreview", withExtension: "png",
                                               subdirectory: "SettingsPictures/WhatsNew").flatMap(NSImage.init(contentsOf:))

    var body: some View {
        Group {
            switch picture {
            case .opening:
                opening.shadow(color: .indigo.opacity(0.6), radius: 13)
            case .bounce:
                bounceControl
            case .shelfPreview:
                if let image = Self.shelf {
                    ShelfDemo(image: image, animate: !reduceMotion && !hidden)
                }
            case .swipe:
                SwipeDemo(animate: !reduceMotion && !hidden)
            case .levelCard:
                if let image = IslandPhoto.activity(.volumeBanner, desktop: .system, style: .liquidGlass) {
                    Image(nsImage: image).resizable().scaledToFit()
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay(alignment: .bottomTrailing) {
                            GlossyBubble(bubble: .init(symbol: "timer", tint: .orange), diameter: 32)
                                .offset(x: 4, y: 7)
                        }
                        .padding(6)
                        .shadow(color: .purple.opacity(0.5), radius: 12)
                }
            case .animations:
                BannerDemo(animate: !reduceMotion && !hidden)
            case .buttons:
                HStack(spacing: 8) {
                    Button("Save") {}.buttonStyle(.glass)
                    MixButton(isOpen: false) {}
                    Button("Done", systemImage: "checkmark") {}
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                        .labelStyle(.iconOnly)
                        .tint(.blue)
                }
                .controlSize(.regular)
                .shadow(color: .blue.opacity(0.55), radius: 12)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.controlActiveState, .key)
        .allowsHitTesting(picture == .bounce)
        .accessibilityHidden(picture != .bounce)
    }

    private var opening: some View {
        GeometryReader { proxy in
            // Keep the entire notch in view, cropping spare desktop below the widgets.
            let frameWidth = min(proxy.size.width, proxy.size.height * 2.25)
            let width = min(frameWidth * 1.22, proxy.size.height * 2.45)
            let prefs = model.preferences
            Group {
                if reduceMotion || hidden {
                    if let image = IslandPhoto.content(desktop: .system, style: prefs.glassStyle, scale: prefs.scale) {
                        Image(nsImage: image).resizable().scaledToFit()
                    }
                } else {
                    GrowthPicture(duration: prefs.animationDuration, bounce: bounce)
                        .environment(\.settingsPictureScale, width / IslandPhoto.size.width)
                }
            }
            .frame(width: width, height: width * 9 / 16)
            .frame(width: frameWidth, height: min(width * 9 / 16, proxy.size.height), alignment: .top)
            .clipShape(.rect(cornerRadius: 14))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var bounceControl: some View {
        VStack(spacing: 10) {
            GeometryReader { proxy in
                let spring = Motion.notchOpenSpring(duration: Motion.defaultDuration, bounceLevel: bounce)
                let w = proxy.size.width, h = proxy.size.height
                Path { path in
                    path.move(to: CGPoint(x: 0, y: h * 0.18))
                    path.addLine(to: CGPoint(x: w, y: h * 0.18))
                }
                .stroke(.white.opacity(0.42), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                Path { path in
                    for i in 0...100 {
                        let t = Double(i) / 100
                        let progress = spring.value(target: 1.0, time: t * Motion.defaultDuration * 1.5)
                        let point = CGPoint(x: w * t, y: h * (0.96 - progress * 0.78))
                        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                .stroke(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .shadow(color: .cyan.opacity(0.65), radius: 6)
            }
            HStack {
                Text("Bounce")
                Spacer()
                Text(bounce, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            }
            .font(.system(size: 14, weight: .semibold))
            StepSlider($bounce, in: Motion.bounceLevelRange, step: 0.01) { Text("Preview bounce") }
                .tint(.islandAccent)
        }
        .padding(14)
        .background(.black.opacity(0.23), in: .rect(cornerRadius: 15))
        .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(.white.opacity(0.12)) }
    }
}

/// Cycle through real banner photographs without triggering live activities.
private struct BannerDemo: View {
    let animate: Bool
    private static let photos: [NSImage] = [
        Bundle.main.url(forResource: "Brightness", withExtension: "jpg", subdirectory: "SettingsPictures/WhatsNew")
            .flatMap(NSImage.init(contentsOf:)),
        IslandPhoto.activity(.volumeBanner, desktop: .system, style: .liquidGlass),
        IslandPhoto.activity(.airPods, desktop: .system, style: .liquidGlass),
        IslandPhoto.activity(.nowPlaying, desktop: .system, style: .liquidGlass),
        IslandPhoto.activity(.power, desktop: .system, style: .liquidGlass),
    ].compactMap { $0 }

    @State private var index = 0

    var body: some View {
        ZStack {
            if Self.photos.indices.contains(index) {
                Image(nsImage: Self.photos[index]).resizable().scaledToFit()
                    .id(index)
                    .transition(.scale(scale: 0.78, anchor: .top).combined(with: .opacity))
            }
        }
        .clipShape(.rect(cornerRadius: 12))
        .shadow(color: .cyan.opacity(0.5), radius: 10)
        .task(id: animate) {
            guard animate, Self.photos.count > 1 else { index = 0; return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(2.8))
                    withAnimation(.spring(duration: Motion.defaultDuration, bounce: Motion.standardOpenBounce)) {
                        index = (index + 1) % Self.photos.count
                    }
                } catch { return }
            }
        }
    }
}

/// Reveal the preview below the file strip in the release build's demo photograph.
private struct ShelfDemo: View {
    let image: NSImage
    let animate: Bool
    @State private var expanded = true

    var body: some View {
        GeometryReader { proxy in
            let height = min(proxy.size.height, proxy.size.width * image.size.height / image.size.width)
            let width = height * image.size.width / image.size.height
            Image(nsImage: image).resizable()
                .frame(width: width, height: height)
                .frame(height: expanded ? height : height * 0.32, alignment: .top)
                .clipShape(.rect(cornerRadius: 11))
                .overlay(alignment: .topLeading) {
                    Image(systemName: "cursorarrow").font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white).shadow(color: .black, radius: 2)
                        .offset(x: width * 0.11, y: height * 0.14)
                }
                .shadow(color: .teal.opacity(0.6), radius: 13)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .task(id: animate) {
            guard animate else { expanded = true; return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(expanded ? 4.5 : 0.9))
                    withAnimation(.spring(duration: 0.38, bounce: 0.12)) { expanded.toggle() }
                } catch { return }
            }
        }
    }
}

/// Show the gesture and its destination with the real page symbols and page-turn timing.
private struct SwipeDemo: View {
    let animate: Bool
    @State private var next = false

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 14) {
                page(.home, selected: !next)
                Image(systemName: "arrow.left.arrow.right").foregroundStyle(.secondary)
                page(.shelf, selected: next)
            }
            Image(systemName: "hand.draw.fill")
                .font(.system(size: 25))
                .offset(x: next ? -34 : 34)
                .shadow(color: .cyan.opacity(0.5), radius: 7)
        }
        .task(id: animate) {
            guard animate else { next = false; return }
            let curve = PageSlide.Swipe.curve
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(2.6))
                    withAnimation(.timingCurve(curve.0, curve.1, curve.2, curve.3, duration: PageSlide.Swipe.duration)) {
                        next.toggle()
                    }
                } catch { return }
            }
        }
    }

    private func page(_ page: ExpandedPage, selected: Bool) -> some View {
        Image(systemName: page.systemImage)
            .font(.system(size: 20, weight: .semibold))
            .frame(width: 54, height: 41)
            .background(selected ? Color.blue.gradient : Color.gray.opacity(0.22).gradient, in: .rect(cornerRadius: 13))
            .shadow(color: .blue.opacity(selected ? 0.6 : 0), radius: 10)
    }
}
