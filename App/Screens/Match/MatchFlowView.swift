import SwiftUI
import TystAudio
import TystCore
import TystDesign

struct MatchFlowView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let mode: CalibrationMode
    var onFinish: () -> Void = {}
    @State private var model: CalibrationModel?

    var body: some View {
        ZStack {
            ScreenBackground()
            if let model { content(model) }
        }
        .onAppear { if model == nil { model = CalibrationModel(app: app, mode: mode) } }
        .onDisappear { model?.stopEverything() }
        .onChange(of: app.volume) { _, value in model?.volumeChanged(value) }
        .onChange(of: app.disconnects) { model?.headphonesRemoved() }
        .interactiveDismissDisabled()
    }

    private func content(_ model: CalibrationModel) -> some View {
        VStack(spacing: 0) {
            header(model)
            Group {
                switch model.step {
                case .welcome: WelcomeStep(model: model)
                case .headphones: HeadphonesStep(model: model)
                case .hearingCheck: HearingCheckStep(model: model)
                case .soundStyle: SoundStyleStep(model: model, finish: finish)
                case .cards: CardsStep(model: model)
                case .dial: DialStep(model: model)
                case .doubleCheck: DoubleCheckStep(model: model)
                case .reveal: RevealStep(model: model, finish: finish)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(model.step)
            .transition(Motion.fastCrossfade)
        }
        .animation(Motion.calmLayout, value: model.step)
        .overlay {
            if model.paused != nil { PausedOverlay(model: model).transition(Motion.fastCrossfade) }
        }
        .animation(Motion.fadeIn, value: model.paused)
    }

    private func header(_ model: CalibrationModel) -> some View {
        HStack(spacing: Theme.Spacing.m) {
            if app.hasOnboarded {
                Button("Close", systemImage: "xmark") { model.stopEverything(); dismiss() }
                    .labelStyle(.iconOnly)
                    .frame(width: Theme.Size.tap, height: Theme.Size.tap)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            if model.step != .welcome {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.Colors.surfaceRaised)
                        Capsule().fill(Theme.Colors.accent).frame(width: proxy.size.width * model.progress)
                    }
                }
                .frame(height: Theme.Spacing.xxs)
                .animation(Motion.calmLayout, value: model.progress)
                .accessibilityElement()
                .accessibilityLabel("Sound match progress")
                .accessibilityValue("\(Int(model.progress * 100)) percent")
            }
        }
        .frame(height: Theme.Size.tap)
        .padding(.horizontal, Theme.Spacing.l)
    }

    private func finish() {
        model?.stopEverything()
        app.hasOnboarded = true
        onFinish()
        dismiss()
    }
}

/// Title, plain-English explanation, content and the buttons pinned below.
struct StepLayout<Content: View, Actions: View>: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    @State private var hasAppeared = false

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    Text(title)
                        .font(Theme.Typography.hero)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .entrance(0, shown: hasAppeared)
                    if let detail {
                        Text(detail)
                            .font(Theme.Typography.body)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .entrance(1, shown: hasAppeared)
                    }
                    // Content stays in this stack; the wrapper only staggers it.
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) { content }
                        .entrance(2, shown: hasAppeared)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, Theme.Spacing.m)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: Theme.Spacing.s) { actions }
                .entrance(3, shown: hasAppeared)
        }
        .onAppear { hasAppeared = true }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.bottom, Theme.Spacing.m)
    }
}

struct PausedOverlay: View {
    @Environment(AppModel.self) private var app
    let model: CalibrationModel
    @State private var arrived = 0

    var body: some View {
        ZStack {
            Theme.Colors.scrim.ignoresSafeArea()
            VStack(spacing: Theme.Spacing.m) {
                Image(systemName: model.paused == .volumeMoved ? "speaker.wave.2" : "headphones")
                    .font(Theme.Typography.hero)
                    .foregroundStyle(Theme.Colors.caution)
                    .symbolEffect(.pulse, options: .nonRepeating)
                Text(model.paused == .volumeMoved ? "The volume moved" : "Headphones came out")
                    .font(Theme.Typography.title)
                Text(model.paused == .volumeMoved
                     ? "Slide it back to the halfway mark to carry on."
                     : "Put them back in to carry on. Nothing will play from the speaker.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                if model.paused == .volumeMoved {
                    VolumeSlider(tint: Theme.Colors.accent, mark: Theme.Colors.warm)
                }
                Button("Carry on") { model.resume() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!model.canResume)
                    .opacity(model.canResume ? 1 : 0.4)
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .padding(Theme.Spacing.l)
            .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.sheet))
            .padding(Theme.Spacing.l)
            .shake(trigger: model.paused == .volumeMoved ? arrived : 0)
        }
        .onAppear { arrived += 1 }
        .haptic(model.paused == .headphonesRemoved ? .unplugged : .volumeWarning, trigger: arrived)
        .accessibilityAddTraits(.isModal)
    }
}
