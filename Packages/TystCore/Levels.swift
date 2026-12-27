import Foundation

/// All loudness rules in one place (decibels relative to full scale).
public enum Levels {
    public static let toneFloor = -60.0
    public static let toneCeiling = -12.0
    public static let sourceCeiling = -6.0
    public static let masterCeiling = -1.0
    public static let fadeIn = 1.5
    public static let fadeOut = 0.8
    /// Spectral fill under the generated music.
    public static let fillLevel = -30.0

    public static func linear(_ decibels: Double) -> Double { pow(10, decibels / 20) }
    public static func decibels(_ linear: Double) -> Double { 20 * log10(max(linear, 1e-12)) }

    public static func clampTone(_ level: Double) -> Double {
        min(max(level, toneFloor), toneCeiling)
    }

    /// Threshold at any frequency, interpolated on a log axis.
    public static func threshold(at frequency: Double, in thresholds: [Threshold]) -> Double? {
        let sorted = thresholds.sorted { $0.frequency < $1.frequency }
        guard let first = sorted.first, let last = sorted.last else { return nil }
        if frequency <= first.frequency { return first.level }
        if frequency >= last.frequency { return last.level }
        for (low, high) in zip(sorted, sorted.dropFirst()) where frequency <= high.frequency {
            let t = log2(frequency / low.frequency) / log2(high.frequency / low.frequency)
            return low.level + t * (high.level - low.level)
        }
        return last.level
    }

    /// Level for a match card: comfortably above the quiet point, never loud.
    public static func cardLevel(at frequency: Double, thresholds: [Threshold]) -> Double {
        let floor = threshold(at: frequency, in: thresholds) ?? -45
        return clampTone(floor + 15)
    }

    /// Typical loudness of a soundscape at unity gain.
    static let programReference = -20.0

    /// "Balance" slider: 0 is a quiet background, 1 blends with the ringing.
    public static func programGain(balance: Double, matchLevel: Double) -> Double {
        let position = min(max(balance, 0), 1)
        let anchor = min(max(matchLevel - programReference, -30), 6)
        return linear(anchor - 18 * (1 - position))
    }
}
