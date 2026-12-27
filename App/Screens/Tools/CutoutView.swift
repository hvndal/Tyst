import SwiftUI
import TystCore
import TystDesign

struct CutoutView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    private var notches: [Double] { app.profile?.leftCenters.map(WaveScale.position) ?? [] }

    var body: some View {
        ZStack {
            ScreenBackground()
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                HStack {
                    Text("Hear the Cutout").font(Theme.Typography.hero)
                    Spacer()
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly).frame(width: Theme.Size.tap, height: Theme.Size.tap)
                }
                Text("This is your sound, live. The gap is your note. Send a soft tone across it and listen for it to stand out.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                LivingWaveView(notches: notches, levels: app.isPlaying ? app.spectrum : [],
                               probe: app.probeFrequency.map(WaveScale.position))
                    .frame(height: Theme.Size.dial)
                    .card()
                Spacer()
                if notches.isEmpty {
                    Button("Find your note first") { app.sheet = .match(.full) }.buttonStyle(PrimaryButtonStyle())
                } else {
                    Button("Test the Cutout", systemImage: "scope") {
                        Task { await app.audio.testCutout(level: app.matchLevel) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(app.probeFrequency != nil)
                }
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .padding(Theme.Spacing.l)
        }
        .task {
            if !app.isPlaying { await app.setPlaying(true) }
            await app.audio.setSpectrumEnabled(true)
        }
        .onDisappear { Task { await app.audio.setSpectrumEnabled(false) } }
    }
}
