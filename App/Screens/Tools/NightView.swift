import SwiftUI
import TystDesign

/// Pure black, dim warm text, nothing that lights a room.
struct NightView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var fades = false

    var body: some View {
        @Bindable var app = app
        ZStack {
            Theme.Colors.nightBackground.ignoresSafeArea()
            VStack(spacing: Theme.Spacing.l) {
                Spacer()
                TimelineView(.everyMinute) { context in
                    Text(context.date, style: .time).font(Theme.Typography.numeral)
                        .contentTransition(.numericText())
                }
                Text(app.sound.localizedTitle).font(Theme.Typography.heading)
                Button {
                    Task { await app.togglePlay() }
                } label: {
                    Image(systemName: app.isPlaying ? "pause.fill" : "play.fill")
                        .font(Theme.Typography.hero)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: Theme.Size.play * 1.3, height: Theme.Size.play * 1.3)
                        .overlay(Circle().strokeBorder(Theme.Colors.nightTextDim, lineWidth: Theme.Size.waveLine))
                }
                .accessibilityLabel(app.isPlaying ? "Pause" : "Play")
                Spacer()
                Toggle("Gentle fade-out", isOn: $fades).tint(Theme.Colors.nightTextDim)
                if fades {
                    Picker("Fade out after", selection: $app.nightFadeMinutes) {
                        ForEach([15, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Button("Done") { dismiss() }
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.button)
            }
            .foregroundStyle(Theme.Colors.nightText)
            .padding(Theme.Spacing.xl)
        }
        .environment(\.hapticsEnabled, false)
        .animation(Motion.fadeIn, value: fades)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: fades) { schedule() }
        .onChange(of: app.nightFadeMinutes) { schedule() }
        .onChange(of: app.isPlaying) { _, playing in if playing { schedule() } }
    }

    private func schedule() {
        let minutes = fades ? app.nightFadeMinutes : nil
        Task { await app.audio.scheduleSleepFade(minutes: minutes) }
    }
}
