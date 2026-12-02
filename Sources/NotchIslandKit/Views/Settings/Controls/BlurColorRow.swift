import SwiftUI

/// Beside Background blur (General, and a widget's Background): the colour over the blurred island
/// (`Preferences.islandBlurColor`, asked for Dec 2) — its swatch and code, back to automatic (the
/// tuned black), and the mixer, which opens under it.
struct BlurColorRow: View {
    /// For a narrow panel: the mixer's compact layout.
    var compact = false

    @Environment(AppModel.self) private var model
    @State private var isMixing = false

    var body: some View {
        let picked = model.preferences.islandBlurColor
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Circle()
                    .fill(picked?.color ?? .black)
                    .overlay { Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1) }
                    .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Blur colour").font(.callout)
                    Text(picked?.hex ?? "Automatic — black")
                        .font(.caption)
                        .foregroundStyle(SettingsPalette.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if picked != nil {
                    Button("Automatic") {
                        withAnimation(Motion.content) { model.preferences.islandBlurColor = nil }
                    }
                    .controlSize(.small)
                }
                Button {
                    withAnimation(Motion.content) { isMixing.toggle() }
                } label: {
                    Label(isMixing ? "Done" : "Mix", systemImage: isMixing ? "checkmark" : "paintpalette.fill")
                }
                .controlSize(.small)
            }
            .help("The colour laid over what is blurred behind the island. Automatic: a little black, like Control Center.")
            if isMixing {
                ColorMixer(rgb: Binding(get: { model.preferences.islandBlurColor ?? IslandTheme.RGB(red: 0, green: 0, blue: 0) },
                                        set: { model.preferences.islandBlurColor = $0 }), compact: compact)
                    .padding(compact ? 12 : 18)
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(0.04), in: .rect(cornerRadius: 16, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1) }
                    .transition(.scale(scale: 0.9, anchor: .top).combined(with: .opacity))
            }
        }
    }
}
