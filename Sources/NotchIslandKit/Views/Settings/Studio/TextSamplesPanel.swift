import SwiftUI

/// Customize's band under the editor, while a text is picked: how it reads. A text that changes — a song's
/// title, a copied line — is shown short, as it is now and long, each in its room as the widget would set it,
/// so its size and its lines are set for all of them and not only for the one there now. Any other is shown
/// larger, as it is.
struct TextSamplesPanel: View {
    let widget: IslandWidget
    let editing: ElementEditing
    let id: ElementID

    @Environment(AppModel.self) private var model

    private struct Sample: Identifiable {
        var id: Int
        var title: LocalizedStringKey?
        var text: String
        /// Where the widget puts it, reading that: a song's title and artist share their room by how long they are.
        var part: PlacedPart
        var fitted: FittedText
    }

    var body: some View {
        let edited = editing.edited(widget, in: model)
        if let part = edited.parts[id], let text = edited.text(id), let now = edited.fitted(id) {
            Group {
                if let (short, long) = Self.samples(of: id) {
                    let samples = [sample(0, "Short", short, edited, part), Sample(id: 1, title: "Now", text: text, part: part, fitted: now),
                                   sample(2, "Long", long, edited, part)]
                    // All as much larger. Wide rooms one under the other, narrow ones side by side: as large as there is place for.
                    let room = samples.reduce(CGSize.zero) { CGSize(width: max($0.width, $1.part.frame.width), height: max($0.height, $1.part.frame.height)) }
                    if room.width > room.height * 2.4 { rows(samples, room) } else { columns(samples, room) }
                } else {
                    single(part, edited.frames[id] ?? .zero, now)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// A short and a long text such as `id` comes to read; nil: it reads much the same always.
    nonisolated static func samples(of id: ElementID) -> (short: String, long: String)? {
        switch id {
        case .trackInfo: ("Halo", "Every Little Thing She Does Is Magic")
        case .artist: ("Sia", "Florence + the Machine & Calvin Harris")
        default: id.clipRow == nil ? nil : ("OK", "Meeting notes: the new draft is in the shared folder")
        }
    }

    /// `text` as the widget would show it: for a song, beside a title or an artist as short or as long.
    private func sample(_ index: Int, _ title: LocalizedStringKey, _ text: String, _ edited: EditedParts, _ part: PlacedPart) -> Sample {
        var part = part, text = text
        if edited.room.song != nil, let song = Self.samples(of: .trackInfo), let artist = Self.samples(of: .artist) {
            let (name, by) = index == 0 ? (song.short, artist.short) : (song.long, artist.long)
            let room = SongTexts.fit(name, artist: by, of: edited.widget, in: edited.room, keepsParts: true)
            part = WidgetPlacement.parts(of: edited.widget, in: room).first { $0.id == id } ?? part
            text = (id == .trackInfo ? room.song?.title : room.song?.artist) ?? text
        }
        return Sample(id: index, title: title, text: text, part: part, fitted: WidgetText.fitted(part, text: text))
    }

    // MARK: Laid out

    private func rows(_ samples: [Sample], _ room: CGSize) -> some View {
        VStack(spacing: 6) {
            ForEach(samples) { sample in
                HStack(spacing: 12) {
                    name(sample).frame(width: 36, alignment: .leading)
                    picture(sample, room)
                    size(sample).frame(width: 104, alignment: .trailing)
                }
            }
        }
    }

    private func columns(_ samples: [Sample], _ room: CGSize) -> some View {
        HStack(spacing: 14) {
            ForEach(samples) { sample in
                VStack(spacing: 6) {
                    picture(sample, room)
                    HStack(spacing: 6) {
                        name(sample)
                        size(sample)
                    }
                }
            }
        }
    }

    /// The part as the widget draws it: its colours, its units.
    private func single(_ part: PlacedPart, _ frame: CGRect, _ fitted: FittedText) -> some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                PartPicture(widget: widget, id: id, target: frame, zoom: Self.zoom(frame.size, in: proxy.size, margin: 24), size: proxy.size)
            }
            .background(Color.white.opacity(0.03), in: .rect(cornerRadius: 12, style: .continuous))
            .clipShape(.rect(cornerRadius: 12, style: .continuous))
            size(Sample(id: 0, text: "", part: part, fitted: fitted))
        }
    }

    // MARK: One sample

    private func name(_ sample: Sample) -> some View {
        Text(sample.title ?? "").font(.caption.weight(.semibold)).foregroundStyle(SettingsPalette.secondary)
    }

    /// Its letters' size, its lines, and whether it ends in "…" there.
    private func size(_ sample: Sample) -> some View {
        let lines = sample.fitted.lines.count, points = InspectorSlider.pointsText(Double(sample.fitted.points))
        let words = [points, lines == 1 ? String(localized: "1 line") : String(localized: "\(lines) lines")] + (sample.fitted.isCut ? [String(localized: "cut")] : [])
        return Text(words.joined(separator: " · "))
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(SettingsPalette.secondary)
            .lineLimit(1)
    }

    /// `text` set in the part's room, enlarged and sharp (`SharpZoom`), the room behind it: `own`, the largest of the
    /// samples'.
    private func picture(_ sample: Sample, _ own: CGSize) -> some View {
        GeometryReader { proxy in
            // With the background it has, which reaches past its letters' room.
            let part = sample.part, insets = part.style.background?.insets, around = insets ?? CGSize(width: 4, height: 4)
            let room = CGSize(width: own.width + 2 * around.width, height: own.height + 2 * around.height)
            let zoom = Self.zoom(room, in: proxy.size, margin: 0)
            WidgetText(part: part, text: sample.text)
                .frame(width: room.width, height: room.height)
                .background {
                    if insets == nil {
                        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.white.opacity(0.06))
                    }
                }
                .scaleEffect(zoom)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .drawingGroup()
        }
        .accessibilityElement(children: .combine)
    }

    private static func zoom(_ size: CGSize, in room: CGSize, margin: CGFloat) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 1 }
        return max(min((room.width - 2 * margin) / size.width, (room.height - 2 * margin) / size.height, 5), 0.1)
    }
}
