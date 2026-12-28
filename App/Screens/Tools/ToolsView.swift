import SwiftUI
import TystCore
import TystDesign

struct ToolsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ZStack {
            ScreenBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Tools").font(Theme.Typography.hero).foregroundStyle(Theme.Colors.textPrimary)
                        .padding(.top, Theme.Spacing.s)
                    row("Hear the Cutout", "See and hear the gap at your note", "scope") { app.sheet = .cutout }
                    row("60-Second Quiet Reset", "A soft wash, then stillness", "wind") { app.sheet = .quietReset }
                    Text("Refine your match").font(Theme.Typography.title)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .padding(.top, Theme.Spacing.m)
                    row("Re-Match", "Start the guided match again", "arrow.clockwise") { app.sheet = .match(.full) }
                    if app.profile?.hasMatch == true {
                        row("Loudness Re-Check", "About 30 seconds", "speaker.wave.2") { app.sheet = .match(.loudness) }
                        pro("Left Ear Only", "Tune one side on its own", "l.circle", .ear(.left))
                        pro("Right Ear Only", "Tune one side on its own", "r.circle", .ear(.right))
                        pro("I Hear a Second Note", "Carve out two notes", "plus.circle", .secondNote)
                    }
                }
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.bottom, Theme.Spacing.xl)
            }
        }
    }

    private func pro(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ symbol: String, _ mode: CalibrationMode) -> some View {
        row(title, detail, symbol, locked: !app.isPro) {
            app.sheet = app.isPro ? .match(mode) : .paywall("piano")
        }
    }

    private func row(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ symbol: String, locked: Bool = false,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: symbol).font(Theme.Typography.title)
                    .foregroundStyle(Theme.Colors.accent)
                    .frame(width: Theme.Size.tap)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(title).font(Theme.Typography.heading).foregroundStyle(Theme.Colors.textPrimary)
                    Text(detail).font(Theme.Typography.caption).foregroundStyle(Theme.Colors.textSecondary)
                }
                Spacer()
                Image(systemName: locked ? "lock.fill" : "chevron.right")
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            .card()
        }
        .buttonStyle(.press)
    }
}
