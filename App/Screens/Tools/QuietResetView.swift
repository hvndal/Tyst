import SwiftUI
import TystCore
import TystDesign

struct QuietResetView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    private enum Phase { case ready, running, done }
    @State private var phase = Phase.ready
    @State private var remaining = 60
    @State private var task: Task<Void, Never>?

    var body: some View {
        ZStack {
            ScreenBackground()
            VStack(spacing: Theme.Spacing.l) {
                HStack {
                    Spacer()
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly).frame(width: Theme.Size.tap, height: Theme.Size.tap)
                }
                Spacer()
                Text(title).font(Theme.Typography.hero).multilineTextAlignment(.center)
                Text(detail)
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                if phase == .running {
                    Text("\(remaining)").font(Theme.Typography.numeral)
                        .contentTransition(.numericText(countsDown: true))
                        .animation(Motion.fadeIn, value: remaining)
                        .accessibilityLabel("\(remaining) seconds left")
                }
                Spacer()
                switch phase {
                case .ready:
                    Button("Begin") { begin() }.buttonStyle(PrimaryButtonStyle())
                case .running:
                    Button("Stop") { stop(); dismiss() }.buttonStyle(SecondaryButtonStyle())
                case .done:
                    Button("Play \(app.sound.localizedTitle)") {
                        dismiss()
                        Task { await app.setPlaying(true) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button("Stay in the quiet") { dismiss() }.buttonStyle(SecondaryButtonStyle())
                }
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .padding(Theme.Spacing.l)
            .animation(Motion.calmLayout, value: phase)
        }
        .onDisappear { if phase == .running { stop() } }
        .onChange(of: app.disconnects) { stop(); phase = .ready }
    }

    private var title: LocalizedStringKey {
        switch phase {
        case .ready: "60-Second Quiet Reset"
        case .running: "Just listen"
        case .done: "Notice the quiet"
        }
    }

    private var detail: LocalizedStringKey {
        switch phase {
        case .ready: "A minute of soft sound, set from your match, that then fades away. Some people notice things feel quieter for a little while."
        case .running: "Let your shoulders drop. The sound will fade on its own."
        case .done: "Stay still for a moment before you carry on."
        }
    }

    private func begin() {
        phase = .running
        remaining = 60
        task = Task {
            await app.setPlaying(false)
            try? await Task.sleep(for: .seconds(1))
            do {
                try await app.audio.playQuietReset(matchLevel: app.matchLevel)
            } catch {
                app.message = String(localized: "Sound could not start. Try again.")
                phase = .ready
                return
            }
            while remaining > 0, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                remaining -= 1
            }
            phase = .done
            app.recordGoodMoment()
            app.applyProfile()
        }
    }

    private func stop() {
        task?.cancel()
        Task {
            await app.audio.stop()
            app.applyProfile()
        }
    }
}
