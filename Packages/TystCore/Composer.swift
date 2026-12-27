import Foundation

/// SplitMix64: the same seed always gives the same music.
public struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

public enum MusicStyle: UInt8, Sendable, CaseIterable {
    /// Raw value is the preset number inside the bundled sound bank.
    case piano = 0, pads = 1, bells = 2, musicBox = 3, harp = 4
}

public struct NoteEvent: Sendable, Equatable {
    public let beat: Double
    public let length: Double
    public let midi: UInt8
    public let velocity: UInt8
}

/// Slow Markov chord progression with a sparse melody. No percussion.
public struct Composer: Sendable {
    public static let beatsPerBar = 4.0
    public let style: MusicStyle
    public let tempo: Double
    private var generator: SeededGenerator
    private var degree = 0
    private let key: Int

    /// Semitone of each chord root above the key, and whether it is minor.
    private static let chords: [(root: Int, minor: Bool)] = [
        (0, false), (2, true), (4, true), (5, false), (7, false), (9, true),
    ]
    /// Chance of moving from a chord (row) to another (column), in percent.
    private static let transitions: [[Int]] = [
        [0, 10, 15, 35, 15, 25],
        [20, 0, 10, 20, 40, 10],
        [10, 10, 0, 40, 0, 40],
        [35, 15, 10, 0, 20, 20],
        [45, 5, 10, 10, 0, 30],
        [15, 25, 15, 35, 10, 0],
    ]
    private static let pentatonic = [0, 2, 4, 7, 9]

    public init(seed: UInt64, style: MusicStyle) {
        self.style = style
        var generator = SeededGenerator(seed: seed)
        tempo = Double(Int.random(in: 52...66, using: &generator))
        key = Int.random(in: -4...4, using: &generator)
        self.generator = generator
    }

    private mutating func advanceChord() {
        var roll = Int.random(in: 0..<100, using: &generator)
        for (next, weight) in Self.transitions[degree].enumerated() {
            roll -= weight
            if roll < 0 { degree = next; return }
        }
        degree = 0
    }

    public mutating func nextBar() -> [NoteEvent] {
        let chord = Self.chords[degree]
        let root = 48 + key + chord.root
        let third = chord.minor ? 3 : 4
        var events: [NoteEvent] = []

        func add(_ beat: Double, _ length: Double, _ midi: Int, _ velocity: ClosedRange<Int>) {
            let v = Int.random(in: velocity, using: &generator)
            events.append(NoteEvent(beat: beat, length: length,
                                    midi: UInt8(min(max(midi, 24), 96)), velocity: UInt8(v)))
        }

        switch style {
        case .pads:
            for interval in [0, 7, 12, 12 + third] { add(0, 4, root + interval, 42...54) }
        case .piano:
            add(0, 4, root - 12, 40...50)
            add(0.5, 3.5, root + 7, 34...44)
            add(1.5, 2.5, root + 12 + third, 34...44)
        case .harp:
            let arpeggio = [0, 7, 12, 12 + third, 19, 24]
            for (i, interval) in arpeggio.enumerated() {
                add(Double(i) * 0.5, 2.0, root + interval, 34...48)
            }
        case .bells, .musicBox:
            add(0, 4, root, 28...38)
        }

        let lift = style == .musicBox ? 36 : (style == .bells ? 24 : 24)
        let density = style == .pads ? 15 : (style == .harp ? 20 : 45)
        for beat in 0..<4 where Int.random(in: 0..<100, using: &generator) < density {
            let note = Self.pentatonic.randomElement(using: &generator)!
            add(Double(beat), Double(Int.random(in: 1...2, using: &generator)), 48 + key + note + lift, 30...52)
        }

        advanceChord()
        return events.sorted { $0.beat < $1.beat }
    }
}
