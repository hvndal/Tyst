import SwiftUI
import TystAudio
import TystCore
import TystDesign
import TystHealth

struct WelcomeStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: CalibrationModel
    @State private var breath = 0.0

    var body: some View {
        StepLayout(title: "Meet the note that matches your ringing.",
                   detail: "Then play calming music and nature sounds with that exact note gently carved out.") {
            LivingWaveShape(phase: breath, depth: 1, notches: [0.7])
                .stroke(Theme.Colors.accent, style: StrokeStyle(lineWidth: Theme.Size.waveLine, lineCap: .round))
                .frame(height: Theme.Size.wave)
                .accessibilityHidden(true)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(Motion.breathing) { breath = 0.25 }
                }
            GoodToKnowCard()
        } actions: {
            Button("Get started") { model.advance() }.buttonStyle(PrimaryButtonStyle())
        }
    }
}

struct GoodToKnowCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text("Good to know").font(Theme.Typography.heading).foregroundStyle(Theme.Colors.textPrimary)
            Text("Tyst is a wellness sound app, not medical care. See a doctor if your hearing drops suddenly, if the ringing is only on one side or beats like a pulse, or if you have dizziness or ear pain.")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

struct HeadphonesStep: View {
    @Environment(AppModel.self) private var app
    let model: CalibrationModel
    @State private var side: Ear?
    @State private var leftConfirmed = false
    @State private var rightConfirmed = false
    @State private var swapped = false
    @State private var spatial = false

    private var volumeReady: Bool { abs(app.volume - VolumeGuard.reference) <= 0.07 }
    private var ready: Bool { app.route.isHeadphones && volumeReady && leftConfirmed && rightConfirmed }

    var body: some View {
        StepLayout(title: "Put your headphones in",
                   detail: "Somewhere quiet is best. Set the volume to the halfway mark and leave it there.") {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Label {
                    if app.route.isHeadphones { Text(app.route.name) } else { Text("No headphones yet") }
                } icon: {
                    Image(systemName: app.route.isHeadphones ? "checkmark.circle.fill" : "headphones")
                }
                    .foregroundStyle(app.route.isHeadphones ? Theme.Colors.accent : Theme.Colors.textSecondary)
                VolumeSlider(tint: Theme.Colors.accent, mark: Theme.Colors.warm)
                if spatial {
                    Label("Turn off Spatialize Stereo in Control Center so left stays left.", systemImage: "info.circle")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.warm)
                }
            }
            .card()

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text("Quick ear check").font(Theme.Typography.heading)
                Text(side == nil ? "Play a tone, then tap the side you heard it on." : "Which side was that?")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Button("Play tone", systemImage: "speaker.wave.2") { play() }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(!app.route.isHeadphones)
                HStack(spacing: Theme.Spacing.s) {
                    answer("Left", .left, done: leftConfirmed)
                    answer("Right", .right, done: rightConfirmed)
                }
                if swapped {
                    Text("That sounded like the other side. Check your earbuds are in the right ears.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.caution)
                }
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .card()
        } actions: {
            Button("Continue") { model.lockVolume(); model.advance() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!ready)
                .opacity(ready ? 1 : 0.4)
        }
        .task {
            await app.refreshRoute()
            spatial = await app.audio.spatialStereoEnabled
        }
    }

    private func play() {
        swapped = false
        let next: Ear = leftConfirmed ? .right : .left
        side = next
        model.beep(1000, level: -35, ear: next, pulses: 2, length: 250)
    }

    private func answer(_ title: LocalizedStringKey, _ ear: Ear, done: Bool) -> some View {
        Button {
            guard let side else { return }
            if side == ear {
                if ear == .left { leftConfirmed = true } else { rightConfirmed = true }
                swapped = false
            } else {
                swapped = true
            }
            self.side = nil
        } label: {
            Label(title, systemImage: done ? "checkmark" : "ear")
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(SecondaryButtonStyle())
        .disabled(side == nil)
    }
}

struct HearingCheckStep: View {
    let model: CalibrationModel
    @State private var answers = 0

    var body: some View {
        StepLayout(title: "Tap when you hear the beep",
                   detail: "The beeps are very soft. Some will be too quiet to hear, and that is expected.") {
            VStack(spacing: Theme.Spacing.l) {
                ProgressView(value: model.check.progress).tint(Theme.Colors.accent)
                    .animation(Motion.calmLayout, value: model.check.progress)
                    .accessibilityLabel("Beep check progress")
                Button {
                    answers += 1
                    model.heardBeep()
                } label: {
                    Text("I hear it")
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.Colors.onAccent)
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.bigButton)
                        .background(Theme.Colors.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.sheet))
                }
                .buttonStyle(.press)
                .haptic(.answer, trigger: answers)
                .disabled(!model.isListening)
                .opacity(model.isListening ? 1 : 0.35)

                if let message = model.importMessage {
                    Text(message).font(Theme.Typography.caption).foregroundStyle(Theme.Colors.warm)
                }
            }
        } actions: {
            if model.needsAttention {
                Text("Still there? Tap to keep going.").foregroundStyle(Theme.Colors.textSecondary)
                Button("Keep going") { model.startCheck() }.buttonStyle(PrimaryButtonStyle())
            } else if !model.isListening {
                Button("Start the beep check") { model.startCheck() }.buttonStyle(PrimaryButtonStyle())
                if HearingChartReader.isAvailable {
                    Button("Sync with AirPods", systemImage: "airpods") { Task { await model.importChart() } }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }
}

struct SoundStyleStep: View {
    @Environment(AppModel.self) private var app
    let model: CalibrationModel
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: RingingType?
    @Namespace private var ring

    private let styles: [(RingingType, LocalizedStringKey, String)] = [
        (.tone, "Clear Whistle or Ring", "tuningfork"),
        (.hiss, "Soft Hiss or Static", "aqi.medium"),
        (.buzz, "Buzz or Crickets", "ant"),
    ]

    var body: some View {
        StepLayout(title: "What is yours most like?", detail: "Tap each one to hear an example.") {
            VStack(spacing: Theme.Spacing.s) {
                ForEach(styles, id: \.0) { style, name, symbol in
                    Button {
                        selection = style
                        play(style)
                    } label: {
                        HStack(spacing: Theme.Spacing.m) {
                            Image(systemName: symbol).frame(width: Theme.Size.tap)
                                .foregroundStyle(Theme.Colors.accent)
                            Text(name).font(Theme.Typography.heading)
                            Spacer()
                            Image(systemName: "speaker.wave.2").foregroundStyle(Theme.Colors.textTertiary)
                        }
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .card()
                        .overlay {
                            if selection == style {
                                RoundedRectangle(cornerRadius: Theme.Radius.card)
                                    .strokeBorder(Theme.Colors.accent, lineWidth: Theme.Size.waveLine)
                                    .matchedGeometryEffect(id: "ring", in: ring)
                            }
                        }
                    }
                    .buttonStyle(.press)
                    .accessibilityAddTraits(selection == style ? .isSelected : [])
                }
                if let selection, selection.recommendsEarBalanced {
                    Text("For hiss or buzz we suggest Ear-Balanced soundscapes, shaped to your beep check. A Sound Match is still yours to try.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.warm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .animation(reduceMotion ? nil : Motion.snappyControl, value: selection)
        } actions: {
            if let selection, selection.recommendsEarBalanced {
                Button("Use Ear-Balanced sounds") {
                    model.choose(selection)
                    model.skipToSoundscapes()
                    Task { await app.setPlaying(true) }
                    finish()
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Try Sound Match anyway") { proceed() }.buttonStyle(SecondaryButtonStyle())
            } else {
                Button("Continue") { proceed() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(selection == nil)
                    .opacity(selection == nil ? 0.4 : 1)
            }
        }
        .onDisappear { Task { await app.setPlaying(false) } }
    }

    private func play(_ style: RingingType) {
        Task {
            switch style {
            case .tone:
                await app.setPlaying(false)
                model.beep(6000, level: -36, pulses: 1, length: 1500)
            case .hiss:
                await app.audio.stopTone()
                try? await app.audio.play(SoundCatalog.sound("white"))
            case .buzz:
                await app.audio.stopTone()
                try? await app.audio.play(SoundCatalog.sound("crickets"))
            }
        }
    }

    private func proceed() {
        guard let selection else { return }
        model.choose(selection)
        Task { await app.setPlaying(false) }
        model.advance()
    }
}

struct CardsStep: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: CalibrationModel
    @Namespace private var ring
    private let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.s), count: 4)

    var body: some View {
        StepLayout(title: "Which sound is closest?",
                   detail: "Tap a card to hear it, then say how close it is to your ringing.") {
            if model.needsBreather {
                VStack(spacing: Theme.Spacing.m) {
                    Image(systemName: "leaf").font(Theme.Typography.hero).foregroundStyle(Theme.Colors.accent)
                    Text("Halfway. Take a breath and give your ears a moment.")
                        .font(Theme.Typography.quote)
                        .multilineTextAlignment(.center)
                    Button("Carry on") { model.endBreather() }.buttonStyle(SecondaryButtonStyle())
                }
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity)
                .card()
            } else {
                LazyVGrid(columns: columns, spacing: Theme.Spacing.s) {
                    ForEach(Array(model.cards.enumerated()), id: \.element) { index, frequency in
                        card(index: index, frequency: frequency)
                    }
                }
                if model.nothingMatched {
                    Text("Nothing sounded close. Listen once more, or pick the nearest.")
                        .font(Theme.Typography.caption).foregroundStyle(Theme.Colors.warm)
                    Button("Start the cards again") { model.restartCards() }.buttonStyle(SecondaryButtonStyle())
                }
            }
        } actions: {
            if model.canFinishCards {
                Button("Continue") { model.finishCards() }.buttonStyle(PrimaryButtonStyle())
            }
            HStack(spacing: Theme.Spacing.s) {
                rateButton("Nope", .nope)
                rateButton("rating.close", .close)
                rateButton("Spot On", .spotOn)
            }
            .haptic(.cardRate, trigger: model.ratings)
        }
    }

    private func card(index: Int, frequency: Double) -> some View {
        let rating = model.ratings[frequency]
        let selected = model.selectedCard == frequency
        return Button {
            model.tapCard(frequency)
        } label: {
            Image(systemName: symbol(for: rating))
                .font(Theme.Typography.title)
                .foregroundStyle(rating == .spotOn ? Theme.Colors.warm
                                 : rating == .close ? Theme.Colors.accent : Theme.Colors.textTertiary)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(selected ? Theme.Colors.surfaceRaised : Theme.Colors.surface,
                            in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.Colors.stroke, lineWidth: Theme.Size.hairline))
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: Theme.Radius.control)
                            .strokeBorder(Theme.Colors.accent, lineWidth: Theme.Size.waveLine)
                            .matchedGeometryEffect(id: "ring", in: ring)
                    }
                }
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.press)
        .animation(reduceMotion ? nil : Motion.snappyControl, value: model.selectedCard)
        .accessibilityLabel("Sound card \(index + 1)")
        .accessibilityValue(rating.map(name) ?? "Not rated")
    }

    private func symbol(for rating: Rating?) -> String {
        switch rating {
        case nil: "speaker.wave.2"
        case .nope: "minus"
        case .close: "circle.lefthalf.filled"
        case .spotOn: "circle.fill"
        }
    }

    private func name(_ rating: Rating) -> LocalizedStringKey {
        switch rating {
        case .nope: "Nope"
        case .close: "rating.close"
        case .spotOn: "Spot On"
        }
    }

    private func rateButton(_ title: LocalizedStringKey, _ rating: Rating) -> some View {
        Button(title) { model.rate(rating) }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.selectedCard == nil || model.needsBreather)
    }
}

struct DialStep: View {
    let model: CalibrationModel

    private var title: LocalizedStringKey { model.mode == .loudness ? "Match the loudness" : "Slide until it blends" }
    private var detail: LocalizedStringKey {
        model.mode == .loudness
            ? "Play your note, then nudge it until it is as loud as your ringing."
            : "Play the note, then turn the dial until it melts into your ringing."
    }

    var body: some View {
        StepLayout(title: title, detail: detail) {
            VStack(spacing: Theme.Spacing.l) {
                if model.mode != .loudness {
                    BlendDial(position: model.dialPosition, isPlaying: model.isSustaining,
                              turn: model.turn, toggle: model.toggleTone)
                    HStack(spacing: Theme.Spacing.s) {
                        Button("Lower", systemImage: "chevron.left") { model.nudge(-1) }
                            .buttonStyle(SecondaryButtonStyle())
                        Button("Higher", systemImage: "chevron.right") { model.nudge(1) }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                } else {
                    Button(model.isSustaining ? "Stop the note" : "Play the note",
                           systemImage: model.isSustaining ? "pause.fill" : "play.fill") { model.toggleTone() }
                        .buttonStyle(SecondaryButtonStyle())
                }
                HStack(spacing: Theme.Spacing.s) {
                    Button("Softer", systemImage: "speaker.minus") { model.adjustLoudness(-2) }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Louder", systemImage: "speaker.plus") { model.adjustLoudness(2) }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        } actions: {
            Button(model.mode == .loudness ? "Save" : "That's it") { model.confirmDial() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }
}

/// A single large control labelled only Lower and Higher.
struct BlendDial: View {
    let position: Double
    let isPlaying: Bool
    let turn: @MainActor (Double) -> Void
    let toggle: @MainActor () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragStart: (angle: Double, position: Double)?
    @State private var passedStart = 0

    private let sweep = 270.0

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: sweep / 360)
                .stroke(Theme.Colors.surfaceRaised, style: StrokeStyle(lineWidth: Theme.Spacing.m, lineCap: .round))
                .rotationEffect(.degrees(135))
            ForEach(-24...24, id: \.self) { tick in
                if tick % 4 == 0 {
                    Capsule().fill(Theme.Colors.textTertiary)
                        .frame(width: Theme.Size.waveLine, height: tick == 0 ? Theme.Spacing.m : Theme.Spacing.xs)
                        .offset(y: -Theme.Size.dial / 2 + Theme.Spacing.l)
                        .rotationEffect(.degrees(Double(tick) / 24 * sweep / 2))
                }
            }
            Circle().fill(Theme.Colors.accent)
                .frame(width: Theme.Spacing.l, height: Theme.Spacing.l)
                .offset(y: -Theme.Size.dial / 2)
                .rotationEffect(.degrees(position * sweep / 2))
                .animation(Motion.respecting(reduceMotion, Motion.snappyControl), value: position)
            Button(action: toggle) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(Theme.Typography.hero)
                    .foregroundStyle(Theme.Colors.onAccent)
                    .frame(width: Theme.Size.play, height: Theme.Size.play)
                    .contentTransition(.symbolEffect(.replace))
                    .background(Theme.Colors.accent, in: Circle())
            }
            .buttonStyle(.press)
            .accessibilityLabel(isPlaying ? "Stop the note" : "Play the note")
            HStack {
                Text("Lower")
                Spacer()
                Text("Higher")
            }
            .font(Theme.Typography.caption)
            .foregroundStyle(Theme.Colors.textSecondary)
            .frame(width: Theme.Size.dial * 0.85)
            .offset(y: Theme.Size.dial / 2 - Theme.Spacing.m)
        }
        .frame(width: Theme.Size.dial, height: Theme.Size.dial)
        .padding(Theme.Spacing.m)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    let center = Theme.Size.dial / 2 + Theme.Spacing.m
                    let angle = atan2(Double(value.location.x - center), Double(center - value.location.y)) * 180 / .pi
                    guard let start = dragStart else {
                        dragStart = (angle, position)
                        return
                    }
                    var delta = angle - start.angle
                    if delta > 180 { delta -= 360 }
                    if delta < -180 { delta += 360 }
                    turn(start.position + delta / (sweep / 2))
                    dragStart = (angle, min(max(start.position + delta / (sweep / 2), -1), 1))
                }
                .onEnded { _ in dragStart = nil }
        )
        .haptic(.dialTick, trigger: PitchDial.detent(position))
        .haptic(.anchorSnap, trigger: passedStart)
        .onChange(of: PitchDial.detent(position)) { old, new in
            if (old < 0 && new >= 0) || (old > 0 && new <= 0) { passedStart += 1 }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Blend dial, lower to higher")
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1.0 : -1.0
            turn(PitchDial.step(position, by: Int(step)))
        }
    }
}

struct DoubleCheckStep: View {
    private static var ordinals: [LocalizedStringKey] { ["First", "Second", "Third"] }
    let model: CalibrationModel

    var body: some View {
        StepLayout(title: "Quick Double-Check",
                   detail: "Some notes sound alike. Listen to each and keep the closest.") {
            HStack(spacing: Theme.Spacing.s) {
                ForEach(Array(model.choices.enumerated()), id: \.element) { index, frequency in
                    Button {
                        model.audition(frequency)
                    } label: {
                        VStack(spacing: Theme.Spacing.s) {
                            Image(systemName: model.chosen == frequency ? "checkmark.circle.fill" : "speaker.wave.2")
                                .font(Theme.Typography.title)
                            Text(Self.ordinals[min(index, 2)]).font(Theme.Typography.caption)
                        }
                        .foregroundStyle(model.chosen == frequency ? Theme.Colors.accent : Theme.Colors.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: Theme.Size.thumbnail)
                        .card(selected: model.chosen == frequency)
                        .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.press)
                    .animation(Motion.snappyControl, value: model.chosen)
                }
            }
        } actions: {
            Button("This one") { model.confirmChoice() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.chosen == nil)
                .opacity(model.chosen == nil ? 0.4 : 1)
        }
    }
}

struct RevealStep: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var carved = false
    let model: CalibrationModel
    let finish: () -> Void
    @State private var depth = 0.0

    var body: some View {
        StepLayout(title: "That's your note.",
                   detail: "It is now carved out of everything you play. This is Custom Rain.") {
            LivingWaveShape(depth: depth, notches: model.matchedPosition)
                .stroke(Theme.Colors.accent, style: StrokeStyle(lineWidth: Theme.Size.waveLine, lineCap: .round))
                .frame(height: Theme.Size.wave * 1.4)
                .accessibilityLabel("Your sound line with a dip at your note")
            if model.lowConfidence {
                Text("This one was a little uncertain. You can refine it any time in Tools.")
                    .font(Theme.Typography.caption).foregroundStyle(Theme.Colors.warm)
            }
        } actions: {
            Button("Start listening") { finish() }.buttonStyle(PrimaryButtonStyle())
        }
        .haptic(.lockIn, trigger: carved)
        .task {
            if reduceMotion {
                depth = 1
                carved = true
            } else {
                withAnimation(Motion.livingNotch) { depth = 1 } completion: { carved = true }
            }
            app.soundID = SoundCatalog.defaultID
            await app.setPlaying(true)
        }
    }
}
