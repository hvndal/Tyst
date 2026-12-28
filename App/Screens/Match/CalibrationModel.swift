import Foundation
import Observation
import TystAudio
import TystCore
import TystDesign
import TystHealth

enum CalibrationMode: Equatable, Sendable {
    case full          // onboarding and full re-match
    case loudness      // quick 30 second loudness re-check
    case ear(Ear)      // Pro: one ear on its own
    case secondNote    // Pro: add a second cut-out
}

enum PauseReason: Equatable { case volumeMoved, headphonesRemoved }

/// Drives the guided sound match. All test tones start quiet and only get
/// louder in response to something the listener did.
@MainActor @Observable
final class CalibrationModel {
    let mode: CalibrationMode
    private let app: AppModel
    private var audio: AudioEngineController { app.audio }

    private(set) var step: CalibrationState
    private(set) var paused: PauseReason?
    private var volumeGuard = VolumeGuard()
    private var generator = SystemRandomNumberGenerator()

    // hearing check
    private(set) var check = HearingCheck()
    private(set) var isListening = false
    private(set) var needsAttention = false
    private(set) var importMessage: String?
    private var tapped = false
    private var checkTask: Task<Void, Never>?

    private var profile: EarProfile

    // cards
    private(set) var cards: [Double] = []
    private(set) var ratings: [Double: Rating] = [:]
    private(set) var selectedCard: Double?
    private(set) var needsBreather = false
    private var tookBreather = false

    // dial
    private(set) var dialStart = 4000.0
    private(set) var dialPosition = 0.0
    private(set) var toneLevel = -40.0
    private(set) var isSustaining = false

    // double check
    private(set) var choices: [Double] = []
    private(set) var chosen: Double?
    private var octaveAgreed = true
    private var result: MatchResult?

    init(app: AppModel, mode: CalibrationMode) {
        self.app = app
        self.mode = mode
        profile = app.profile ?? EarProfile()
        switch mode {
        case .full: step = app.hasOnboarded ? .headphones : .welcome
        case .loudness: step = .dial
        case .ear, .secondNote: step = .cards
        }
        cards = MatchCards.shuffled(using: &generator)
        if mode == .loudness, let center = profile.primaryCenter {
            dialStart = center
            toneLevel = Levels.clampTone(profile.matchLevel - 12)
        }
    }

    var progress: Double { step.progress }

    var ear: Ear {
        if case .ear(let ear) = mode { return ear }
        return .both
    }

    // MARK: navigation

    func advance() {
        stopEverything()
        guard let next = step.next else { return }
        enter(next)
    }

    private func enter(_ next: CalibrationState) {
        step = next
        switch next {
        case .dial: prepareDial()
        case .doubleCheck:
            choices = OctaveCheck.shuffled(for: PitchDial.frequency(start: dialStart, position: dialPosition),
                                           using: &generator)
            chosen = nil
        default: break
        }
    }

    func back() {
        guard let previous = step.previous, previous != .welcome || !app.hasOnboarded else { return }
        stopEverything()
        enter(previous)
    }

    func stopEverything() {
        checkTask?.cancel()
        checkTask = nil
        isListening = false
        isSustaining = false
        Task { await audio.stopTone() }
    }

    // MARK: safety

    /// Called when the headphones step is done: matching is tied to this volume.
    func lockVolume() { volumeGuard.lock(at: app.volume) }

    func volumeChanged(_ value: Float) {
        if step.playsTestTones, step != .headphones, volumeGuard.hasDrifted(value) {
            pause(.volumeMoved)
        }
    }

    func headphonesRemoved() {
        if step.playsTestTones { pause(.headphonesRemoved) }
    }

    private func pause(_ reason: PauseReason) {
        paused = reason
        stopEverything()
    }

    var canResume: Bool {
        switch paused {
        case .volumeMoved: !volumeGuard.hasDrifted(app.volume)
        case .headphonesRemoved: app.route.isHeadphones
        case nil: true
        }
    }

    func resume() {
        guard canResume else { return }
        paused = nil
    }

    // MARK: tones

    func beep(_ frequency: Double, level: Double, ear: Ear? = nil, pulses: Int = 1, length: Double = 1000) {
        guard paused == nil else { return }
        let side = ear ?? self.ear
        Task {
            try? await audio.playTone(frequency: frequency, level: level, ear: side,
                                      pulses: pulses, onMilliseconds: length)
        }
    }

    // MARK: step 1, the quiet beep check

    func startCheck() {
        guard checkTask == nil else { return }
        isListening = true
        needsAttention = false
        check.acknowledge()
        checkTask = Task { [weak self] in await self?.runCheck() }
    }

    private func runCheck() async {
        while !Task.isCancelled, let presentation = check.next(using: &generator) {
            tapped = false
            // An irregular gap stops the rhythm from giving the answer away.
            try? await Task.sleep(for: .milliseconds(Int.random(in: 250...800)))
            if Task.isCancelled { return }
            tapped = false
            if !presentation.isCatch {
                beep(presentation.frequency, level: presentation.level, ear: .both, pulses: 3, length: 180)
            }
            for _ in 0..<13 where !tapped {
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
            }
            check.record(heard: tapped)
        }
        checkTask = nil
        isListening = false
        needsAttention = check.needsAttention
        if check.isFinished {
            profile.leftThresholds = check.thresholds
            profile.rightThresholds = check.thresholds
            advance()
        }
    }

    func heardBeep() { tapped = true }

    /// Uses the newest chart in Apple Health, anchored by a check of the
    /// lowest and highest notes on this device.
    func importChart() async {
        importMessage = nil
        do {
            let points = try await HearingChartReader().latest()
            guard !points.isEmpty else {
                importMessage = String(localized: "No chart found in Apple Health. Try the beep check instead.")
                return
            }
            imported = points
            check = HearingCheck(frequencies: [1000, 8000])
            startCheck()
        } catch {
            importMessage = String(localized: "Apple Health could not be read. Try the beep check instead.")
        }
    }

    private var imported: [ImportedChart.Point] = []

    private func applyImport() {
        guard !imported.isEmpty else { return }
        profile.leftThresholds = ImportedChart.thresholds(points: imported, measured: check.thresholds, ear: .left)
        profile.rightThresholds = ImportedChart.thresholds(points: imported, measured: check.thresholds, ear: .right)
    }

    // MARK: step 2, sound style

    func choose(_ type: RingingType) {
        applyImport()
        imported = []
        profile.ringingType = type
    }

    /// Non-tonal listeners may start with Ear-Balanced sounds instead.
    func skipToSoundscapes() {
        applyImport()
        stopEverything()
        profile.leftCenters = []
        profile.rightCenters = []
        app.earBalanced = true
        app.save(profile)
    }

    // MARK: step 3, cards

    private var thresholds: [Threshold] {
        ear == .right ? profile.rightThresholds : profile.leftThresholds
    }

    func tapCard(_ frequency: Double) {
        selectedCard = frequency
        beep(frequency, level: Levels.cardLevel(at: frequency, thresholds: thresholds))
    }

    func rate(_ rating: Rating) {
        guard let selectedCard else { return }
        ratings[selectedCard] = rating
        self.selectedCard = cards.first { ratings[$0] == nil }
        if ratings.count == cards.count / 2, !tookBreather {
            needsBreather = true
            tookBreather = true
            stopEverything()
        }
    }

    func endBreather() { needsBreather = false }

    var canFinishCards: Bool {
        ratings.count == cards.count && ratings.values.contains { $0 != .nope }
    }
    var nothingMatched: Bool {
        ratings.count == cards.count && !ratings.values.contains { $0 != .nope }
    }

    func restartCards() {
        ratings = [:]
        selectedCard = nil
        cards = MatchCards.shuffled(using: &generator)
    }

    func finishCards() {
        result = LikenessSolver.solve(ratings)
        guard let result else { return }
        dialStart = result.frequency
        dialPosition = 0
        advance()
    }

    // MARK: step 4, dial

    private func prepareDial() {
        dialPosition = 0
        if mode != .loudness {
            toneLevel = Levels.cardLevel(at: dialStart, thresholds: thresholds) - 3
        }
    }

    var dialFrequency: Double { PitchDial.frequency(start: dialStart, position: dialPosition) }

    func toggleTone() {
        isSustaining.toggle()
        if isSustaining { sustain() } else { Task { await audio.stopTone() } }
    }

    private func sustain() {
        guard paused == nil else { return }
        let frequency = dialFrequency, level = toneLevel, side = ear
        Task { try? await audio.playTone(frequency: frequency, level: level, ear: side, pulses: 0) }
    }

    func turn(to position: Double) {
        dialPosition = min(max(position, -1), 1)
        if isSustaining { sustain() }
    }

    func nudge(_ steps: Int) { turn(to: PitchDial.step(dialPosition, by: steps)) }

    func adjustLoudness(_ decibels: Double) {
        toneLevel = Levels.clampTone(toneLevel + decibels)
        if isSustaining { sustain() }
    }

    func confirmDial() {
        profile.matchLevel = toneLevel
        if mode == .loudness {
            stopEverything()
            app.save(profile)
            step = .reveal
            return
        }
        advance()
    }

    // MARK: quick double-check

    func audition(_ frequency: Double) {
        chosen = frequency
        beep(frequency, level: toneLevel)
    }

    func confirmChoice() {
        guard let chosen else { return }
        let dialled = dialFrequency
        octaveAgreed = abs(log2(chosen / dialled)) < 0.1
        let confidence = MatchConfidence.score(
            winnerRating: ratings.values.contains(.spotOn) ? .spotOn : .close,
            strength: result?.strength ?? 0,
            octaveAgreed: octaveAgreed,
            dialOctaves: dialPosition,
            falseAlarms: check.falseAlarms)

        switch mode {
        case .secondNote:
            if let first = profile.leftCenters.first {
                profile.setCenters([first, chosen], ear: .left)
            }
            if let first = profile.rightCenters.first {
                profile.setCenters([first, chosen], ear: .right)
            }
        case .ear(let ear):
            profile.setCenters([chosen], ear: ear)
        case .full, .loudness:
            profile.setCenter(chosen)
        }
        profile.confidence = confidence
        profile.created = Date()
        app.save(profile)
        advance()
    }

    var matchedPosition: [Double] {
        (profile.leftCenters + profile.rightCenters).map(WaveScale.position)
    }

    var lowConfidence: Bool { profile.confidence < 0.5 }
}
