import Foundation

/// Pauses the sound match if the volume moves away from where it started.
public struct VolumeGuard: Sendable, Equatable {
    public static let tolerance: Float = 0.03
    /// The mark shown on the volume slider.
    public static let reference: Float = 0.5
    public private(set) var anchor: Float?

    public init() {}

    public mutating func lock(at volume: Float) { anchor = volume }
    public mutating func release() { anchor = nil }

    public func hasDrifted(_ volume: Float) -> Bool {
        guard let anchor else { return false }
        return abs(volume - anchor) > Self.tolerance
    }
}

/// When to ask for a review. Asked only after a good moment, at most once per
/// app version, and never again once someone has tapped through to rate.
public struct ReviewState: Codable, Sendable, Equatable {
    public var goodMoments = 0
    public var hasReviewed = false
    public var askedVersions: [String] = []
    public init() {}

    public static let milestones: Set<Int> = [3, 8, 20]

    /// Records a finished session or reset. True when a reminder is due.
    public mutating func recordGoodMoment(version: String) -> Bool {
        goodMoments += 1
        guard !hasReviewed, !askedVersions.contains(version) else { return false }
        return Self.milestones.contains(goodMoments) || goodMoments > 20
    }

    public mutating func markAsked(version: String) {
        if !askedVersions.contains(version) { askedVersions.append(version) }
    }
}
