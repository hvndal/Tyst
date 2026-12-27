import Foundation

/// Gain curve for "Ear-Balanced": lifts the notes that needed more level,
/// gently, and only ever by cutting everything else (peak gain is 0 dB).
public enum EarBalance {
    public static let strength = 0.35
    public static let limit = 12.0

    public static func curve(for thresholds: [Threshold]) -> [(frequency: Double, gain: Double)] {
        let sorted = thresholds.sorted { $0.frequency < $1.frequency }
        guard sorted.count >= 2 else { return [] }
        let levels = sorted.map(\.level).sorted()
        let median = levels[levels.count / 2]
        let raw = sorted.map { min(max(($0.level - median) * strength, -limit / 2), limit / 2) }
        let peak = raw.max() ?? 0
        return zip(sorted, raw).map { ($0.frequency, $1 - peak) }
    }
}

/// Places an imported per-ear sensitivity chart onto this device's levels
/// using the few notes checked here.
public enum ImportedChart {
    public struct Point: Sendable, Equatable {
        public let frequency: Double
        public let left: Double?
        public let right: Double?
        public init(frequency: Double, left: Double?, right: Double?) {
            self.frequency = frequency
            self.left = left
            self.right = right
        }
    }

    public static func thresholds(points: [Point], measured: [Threshold], ear: Ear) -> [Threshold] {
        let values: [(Double, Double)] = points.compactMap { point in
            let value: Double? = switch ear {
            case .left: point.left
            case .right: point.right
            case .both: [point.left, point.right].compactMap { $0 }.min()
            }
            return value.map { (point.frequency, $0) }
        }
        guard !values.isEmpty else { return measured }
        let chart = values.map { Threshold(frequency: $0.0, level: $0.1) }
        let offsets = measured.compactMap { m in
            Levels.threshold(at: m.frequency, in: chart).map { m.level - $0 }
        }.sorted()
        let offset = offsets.isEmpty ? -55 : offsets[offsets.count / 2]
        return values.map { Threshold(frequency: $0.0, level: Levels.clampTone($0.1 + offset)) }
    }
}
