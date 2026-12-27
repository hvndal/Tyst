import Foundation

/// One-up one-down adaptive search for the quietest audible level.
/// Steps shrink 10 -> 4 -> 2 dB as the answers start to alternate.
public struct Staircase: Sendable, Equatable {
    public private(set) var level = Levels.toneFloor
    public private(set) var reversals: [Double] = []
    public private(set) var trials = 0
    private var lastHeard: Bool?
    private var answers: [Answer] = []
    private var ceilingMisses = 0
    private var floorHits = 0

    private struct Answer: Equatable, Sendable { let level: Double; let heard: Bool }
    private static let coarseReversals = 3
    private static let fineReversals = 5
    private static let minimumTrials = 22
    private static let trialLimit = 40

    public init() {}

    public var step: Double {
        switch reversals.count {
        case 0: 10
        case 1, 2: 4
        default: 2
        }
    }

    public var isFinished: Bool {
        (reversals.count >= Self.coarseReversals + Self.fineReversals && trials >= Self.minimumTrials)
            || trials >= Self.trialLimit
            || ceilingMisses >= 2
            || floorHits >= 3
    }

    /// Most likely quiet point given every answer so far: a logistic listening
    /// curve fitted by maximum likelihood on a quarter-decibel grid.
    public var estimate: Double {
        if floorHits >= 3 { return Levels.toneFloor }
        if ceilingMisses >= 2 { return Levels.toneCeiling }
        guard answers.contains(where: \.heard), answers.contains(where: { !$0.heard }) else { return level }
        var best = level, bestScore = -Double.infinity, ties = 0.0
        for candidate in stride(from: Levels.toneFloor, through: Levels.toneCeiling, by: 0.25) {
            var score = 0.0
            for answer in answers {
                let p = 0.001 + 0.998 / (1 + exp(-(answer.level - candidate)))
                score += log(answer.heard ? p : 1 - p)
            }
            if score > bestScore + 1e-9 {
                best = candidate; bestScore = score; ties = 0
            } else if score > bestScore - 1e-9 {
                ties += 1
            }
        }
        return best + ties * 0.125   // centre of a flat maximum
    }

    public mutating func record(heard: Bool) {
        guard !isFinished else { return }
        trials += 1
        answers.append(Answer(level: level, heard: heard))
        if let lastHeard, lastHeard != heard { reversals.append(level) }
        lastHeard = heard
        if heard {
            if level <= Levels.toneFloor { floorHits += 1 }
            level = max(level - step, Levels.toneFloor)
        } else {
            if level >= Levels.toneCeiling { ceilingMisses += 1 }
            level = min(level + step, Levels.toneCeiling)
        }
    }
}

/// The "tap when you hear the beep" session across several notes.
public struct HearingCheck: Sendable {
    public struct Presentation: Sendable, Equatable {
        public let frequency: Double
        public let level: Double
        /// A silent presentation: a tap now is a false alarm.
        public let isCatch: Bool
    }

    public static let defaultFrequencies: [Double] = [1000, 4000, 8000]
    /// Consecutive unanswered beeps before the level may not rise further without a tap.
    public static let silentLimit = 4

    public let frequencies: [Double]
    public private(set) var index = 0
    public private(set) var staircase = Staircase()
    public private(set) var thresholds: [Threshold] = []
    public private(set) var falseAlarms = 0
    public private(set) var catchTrials = 0
    public private(set) var silentStreak = 0
    public private(set) var current: Presentation?
    private var sinceCatch = 0

    public init(frequencies: [Double] = HearingCheck.defaultFrequencies) {
        self.frequencies = frequencies
    }

    public var isFinished: Bool { index >= frequencies.count }
    public var needsAttention: Bool { silentStreak >= Self.silentLimit }

    public var progress: Double {
        guard !frequencies.isEmpty else { return 1 }
        let within = min(Double(staircase.trials) / 24, 0.95)
        return min((Double(index) + (isFinished ? 0 : within)) / Double(frequencies.count), 1)
    }

    /// Returns nil when finished or when a tap is needed before going on.
    public mutating func next<G: RandomNumberGenerator>(using generator: inout G) -> Presentation? {
        guard !isFinished, !needsAttention else { return nil }
        let isCatch = sinceCatch >= 4 && Int.random(in: 0..<5, using: &generator) == 0
        sinceCatch = isCatch ? 0 : sinceCatch + 1
        let presentation = Presentation(frequency: frequencies[index], level: staircase.level, isCatch: isCatch)
        current = presentation
        return presentation
    }

    public mutating func record(heard: Bool) {
        guard let presentation = current else { return }
        current = nil
        if presentation.isCatch {
            catchTrials += 1
            if heard { falseAlarms += 1 }
            return
        }
        silentStreak = heard ? 0 : silentStreak + 1
        staircase.record(heard: heard)
        if staircase.isFinished {
            thresholds.append(Threshold(frequency: presentation.frequency, level: staircase.estimate))
            thresholds.sort { $0.frequency < $1.frequency }
            index += 1
            staircase = Staircase()
        }
    }

    /// The listener confirmed they are still there.
    public mutating func acknowledge() { silentStreak = 0 }
}
