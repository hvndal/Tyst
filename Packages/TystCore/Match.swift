import Foundation

/// Step 3: sixteen unnumbered cards from 250 Hz to 12 kHz, third-octave spaced
/// where ringing is most common and a little wider below 800 Hz.
public enum MatchCards {
    public static let frequencies: [Double] = [
        250, 400, 500, 800, 1000, 1250, 1600, 2000,
        2500, 3150, 4000, 5000, 6300, 8000, 10000, 12000,
    ]

    public static func shuffled<G: RandomNumberGenerator>(using generator: inout G) -> [Double] {
        frequencies.shuffled(using: &generator)
    }
}

public struct MatchResult: Sendable, Equatable {
    public let frequency: Double
    /// A clearly separate second note, offered as an optional Pro refinement.
    public let secondFrequency: Double?
    public let strength: Double
}

public enum LikenessSolver {
    /// Picks the peak of the ratings. Ties go to the stronger rating, then the
    /// stronger neighbourhood, then the higher note. Nil when nothing was close.
    public static func solve(_ ratings: [Double: Rating]) -> MatchResult? {
        let rated = ratings.filter { $0.value != .nope }
        guard !rated.isEmpty else { return nil }

        func support(_ frequency: Double) -> Double {
            var total = Double(ratings[frequency]?.rawValue ?? 0)
            for (other, rating) in ratings where other != frequency {
                let distance = abs(log2(other / frequency))
                if distance <= 0.7 { total += 0.35 * Double(rating.rawValue) * (1 - distance) }
            }
            return total
        }

        func better(_ a: Double, _ b: Double) -> Bool {
            let ra = ratings[a]!.rawValue, rb = ratings[b]!.rawValue
            if ra != rb { return ra > rb }
            let sa = support(a), sb = support(b)
            if abs(sa - sb) > 1e-9 { return sa > sb }
            return a > b
        }

        let ordered = rated.keys.sorted(by: better)
        let winner = ordered[0]

        // Blend adjacent cards that were rated as highly as the winner.
        var weighted = 0.0, weight = 0.0
        for (frequency, rating) in rated where abs(log2(frequency / winner)) <= 0.45 && rating == ratings[winner] {
            let w = Double(rating.rawValue * rating.rawValue)
            weighted += w * log2(frequency)
            weight += w
        }
        let frequency = weight > 0 ? pow(2, weighted / weight) : winner

        let second = ordered.first { abs(log2($0 / winner)) >= 1 && support($0) >= 1.5 }
        let total = ratings.values.reduce(0) { $0 + $1.rawValue }
        let strength = total > 0 ? min(support(winner) / Double(total), 1) : 0
        return MatchResult(frequency: frequency, secondFrequency: second, strength: strength)
    }
}

/// "Quick Double-Check": the match against one octave below and above.
public enum OctaveCheck {
    public static let range = 250.0...12000.0

    public static func candidates(for frequency: Double) -> [Double] {
        [frequency / 2, frequency, frequency * 2].filter { range.contains($0) }
    }

    public static func shuffled<G: RandomNumberGenerator>(for frequency: Double, using generator: inout G) -> [Double] {
        candidates(for: frequency).shuffled(using: &generator)
    }
}

/// Step 4: dial position (-1 lower ... 1 higher) spans one octave each way.
public enum PitchDial {
    public static let stepsPerOctave = 24.0

    public static func frequency(start: Double, position: Double) -> Double {
        let p = min(max(position, -1), 1)
        return min(max(start * pow(2, p), OctaveCheck.range.lowerBound), OctaveCheck.range.upperBound)
    }

    public static func position(start: Double, frequency: Double) -> Double {
        min(max(log2(frequency / start), -1), 1)
    }

    /// Nearest detent, so each step is felt once.
    public static func detent(_ position: Double) -> Int {
        Int((position * stepsPerOctave).rounded())
    }

    public static func step(_ position: Double, by steps: Int) -> Double {
        min(max(Double(detent(position) + steps) / stepsPerOctave, -1), 1)
    }
}

public enum MatchConfidence {
    public static func score(
        winnerRating: Rating,
        strength: Double,
        octaveAgreed: Bool,
        dialOctaves: Double,
        falseAlarms: Int
    ) -> Double {
        var score = winnerRating == .spotOn ? 0.6 : 0.4
        score += 0.15 * min(max(strength, 0), 1)
        score += octaveAgreed ? 0.25 : -0.15
        if abs(dialOctaves) > 1.0 / 3 { score -= 0.1 }
        score -= 0.1 * Double(falseAlarms)
        return min(max(score, 0), 1)
    }
}
