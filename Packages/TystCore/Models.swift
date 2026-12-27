import Foundation

public enum Ear: String, Codable, Sendable, CaseIterable {
    case left, right, both
}

/// What the ringing is most like (onboarding step 2).
public enum RingingType: String, Codable, Sendable, CaseIterable {
    case tone, hiss, buzz

    /// A sound match is most useful for a single clear note.
    public var recommendsEarBalanced: Bool { self != .tone }
}

/// How close a match card sounded (step 3).
public enum Rating: Int, Codable, Sendable, CaseIterable {
    case nope = 0, close = 1, spotOn = 2
}

public enum NotchWidth: Double, Codable, Sendable, CaseIterable {
    case half = 0.5, one = 1.0
}

/// One frequency/level pair from the quiet-sound check (level in dB full scale).
public struct Threshold: Codable, Sendable, Equatable {
    public var frequency: Double
    public var level: Double
    public init(frequency: Double, level: Double) {
        self.frequency = frequency
        self.level = level
    }
}

/// Everything learned about the listener. Stored only on this device.
public struct EarProfile: Codable, Sendable, Equatable {
    public var ringingType: RingingType
    public var leftThresholds: [Threshold]
    public var rightThresholds: [Threshold]
    public var leftCenters: [Double]
    public var rightCenters: [Double]
    public var width: NotchWidth
    /// Level at which the matched note blends with the ringing.
    public var matchLevel: Double
    public var confidence: Double
    public var created: Date

    public init(
        ringingType: RingingType = .tone,
        leftThresholds: [Threshold] = [],
        rightThresholds: [Threshold] = [],
        leftCenters: [Double] = [],
        rightCenters: [Double] = [],
        width: NotchWidth = .half,
        matchLevel: Double = -35,
        confidence: Double = 0,
        created: Date = Date()
    ) {
        self.ringingType = ringingType
        self.leftThresholds = leftThresholds
        self.rightThresholds = rightThresholds
        self.leftCenters = leftCenters
        self.rightCenters = rightCenters
        self.width = width
        self.matchLevel = matchLevel
        self.confidence = confidence
        self.created = created
    }

    public var hasMatch: Bool { !leftCenters.isEmpty || !rightCenters.isEmpty }
    /// The note shown in the Living Wave.
    public var primaryCenter: Double? { leftCenters.first ?? rightCenters.first }

    /// Uses one match for both ears.
    public mutating func setCenter(_ frequency: Double) {
        leftCenters = [frequency]
        rightCenters = [frequency]
    }

    public mutating func setCenters(_ centers: [Double], ear: Ear) {
        let trimmed = Array(centers.prefix(2))
        if ear != .right { leftCenters = trimmed }
        if ear != .left { rightCenters = trimmed }
    }
}

public enum CalibrationState: Int, Sendable, CaseIterable {
    case welcome, headphones, hearingCheck, soundStyle, cards, dial, doubleCheck, reveal

    public var next: CalibrationState? { CalibrationState(rawValue: rawValue + 1) }
    public var previous: CalibrationState? { CalibrationState(rawValue: rawValue - 1) }
    /// Position of the progress bar, 0...1.
    public var progress: Double { Double(rawValue) / Double(CalibrationState.allCases.count - 1) }
    /// Steps that play test tones and therefore pause on volume or route changes.
    public var playsTestTones: Bool {
        switch self {
        case .headphones, .hearingCheck, .cards, .dial, .doubleCheck: true
        case .welcome, .soundStyle, .reveal: false
        }
    }
}
