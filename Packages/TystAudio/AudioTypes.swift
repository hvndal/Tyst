import Foundation
import TystCore

public enum AudioEvent: Sendable, Equatable {
    case headphonesRemoved
    case routeChanged
    case interruptionBegan
    case interruptionEnded(shouldResume: Bool)
    case mediaReset
    case volume(Float)
    case spectrum([Float])
    case musicPreparing(Bool)
    /// Probe position while "Test the Cutout" glides; nil when finished.
    case probe(Double?)
    case sleepFadeFinished
}

public struct OutputRoute: Sendable, Equatable {
    public let name: String
    public let isHeadphones: Bool
    public let isAirPods: Bool
    public init(name: String, isHeadphones: Bool, isAirPods: Bool) {
        self.name = name
        self.isHeadphones = isHeadphones
        self.isAirPods = isAirPods
    }
}

/// A sound stacked on top of the main one.
public struct MixLayer: Sendable, Equatable, Identifiable {
    public var id: String
    public var level: Float
    public init(id: String, level: Float = 0.6) {
        self.id = id
        self.level = level
    }
}
