import Foundation
import Testing
@testable import TystCore

/// A simulated listener with a logistic psychometric curve.
private struct Listener {
    var threshold: Double
    var spread = 0.8
    var generator: SeededGenerator

    mutating func hears(_ level: Double) -> Bool {
        let p = 1 / (1 + exp(-(level - threshold) / spread))
        return Double.random(in: 0..<1, using: &generator) < p
    }
}

@Suite struct StaircaseTests {
    @Test("1,000 simulated runs land within 2 dB")
    func convergence() {
        var seeds = SeededGenerator(seed: 2026)
        var worst = 0.0
        var longest = 0
        for run in 0..<1000 {
            let truth = Double.random(in: -54 ... -18, using: &seeds)
            var listener = Listener(threshold: truth, generator: SeededGenerator(seed: UInt64(run + 1)))
            var staircase = Staircase()
            while !staircase.isFinished { staircase.record(heard: listener.hears(staircase.level)) }
            worst = max(worst, abs(staircase.estimate - truth))
            longest = max(longest, staircase.trials)
            #expect(staircase.level >= -60 && staircase.level <= -12)
        }
        #expect(worst <= 2, "worst error \(worst) dB, longest run \(longest) trials")
    }

    @Test("Starts at -60 dBFS and stops at the ceiling")
    func limits() {
        var staircase = Staircase()
        #expect(staircase.level == -60)
        while !staircase.isFinished { staircase.record(heard: false) }
        #expect(staircase.estimate == -12)
        var sharp = Staircase()
        while !sharp.isFinished { sharp.record(heard: true) }
        #expect(sharp.estimate == -60)
    }

    @Test("Silence cannot keep raising the level without a tap")
    func silentGate() {
        var check = HearingCheck()
        var generator = SeededGenerator(seed: 3)
        var presented = 0
        var highest = -60.0
        while let p = check.next(using: &generator) {
            presented += 1
            if !p.isCatch { highest = max(highest, p.level) }
            check.record(heard: false)
            #expect(presented < 20)
        }
        #expect(check.needsAttention)
        #expect(highest == -30)
        check.acknowledge()
        let resumed = check.next(using: &generator)
        #expect(resumed != nil)
    }

    @Test("A full session measures every note")
    func session() {
        var check = HearingCheck()
        var generator = SeededGenerator(seed: 5)
        var listener = Listener(threshold: -40, generator: SeededGenerator(seed: 9))
        while !check.isFinished {
            guard let p = check.next(using: &generator) else { check.acknowledge(); continue }
            check.record(heard: p.isCatch ? false : listener.hears(p.level))
        }
        #expect(check.thresholds.map(\.frequency) == [1000, 4000, 8000])
        #expect(check.thresholds.allSatisfy { abs($0.level + 40) <= 2 })
        #expect(check.falseAlarms == 0 && check.catchTrials > 0)
        #expect(check.progress == 1)
    }
}

@Suite struct MatchTests {
    @Test("Sixteen cards from 250 Hz to 12 kHz")
    func cards() {
        #expect(MatchCards.frequencies.count == 16)
        #expect(MatchCards.frequencies.first == 250 && MatchCards.frequencies.last == 12000)
        var generator = SeededGenerator(seed: 1)
        #expect(Set(MatchCards.shuffled(using: &generator)) == Set(MatchCards.frequencies))
    }

    @Test func nothingRatedGivesNoMatch() {
        #expect(LikenessSolver.solve([:]) == nil)
        #expect(LikenessSolver.solve([1000: .nope, 4000: .nope]) == nil)
    }

    @Test func singleSpotOnWins() {
        #expect(LikenessSolver.solve([4000: .spotOn, 1000: .close, 8000: .nope])?.frequency == 4000)
    }

    @Test func supportedNeighbourhoodBreaksATie() {
        let result = LikenessSolver.solve([1000: .spotOn, 6300: .spotOn, 8000: .close])
        #expect(result?.frequency == 6300)
        #expect(result?.secondFrequency == 1000)
    }

    @Test func perfectTieGoesHigher() {
        #expect(LikenessSolver.solve([500: .close, 8000: .close])?.frequency == 8000)
    }

    @Test func adjacentSpotOnsBlend() {
        let f = LikenessSolver.solve([3150: .spotOn, 4000: .spotOn])!.frequency
        #expect(f > 3150 && f < 4000)
    }

    @Test func octaveCandidatesStayInRange() {
        #expect(OctaveCheck.candidates(for: 4000) == [2000, 4000, 8000])
        #expect(OctaveCheck.candidates(for: 250) == [250, 500])
        #expect(OctaveCheck.candidates(for: 12000) == [6000, 12000])
        #expect(OctaveCheck.candidates(for: 8000) == [4000, 8000])
    }

    @Test func dial() {
        #expect(PitchDial.frequency(start: 4000, position: 0) == 4000)
        #expect(PitchDial.frequency(start: 4000, position: -1) == 2000)
        #expect(PitchDial.frequency(start: 8000, position: 1) == 12000)
        #expect(abs(PitchDial.position(start: 4000, frequency: 2000) + 1) < 1e-9)
        #expect(PitchDial.detent(PitchDial.step(0, by: 3)) == 3)
        #expect(PitchDial.step(1, by: 5) == 1)
    }

    @Test func confidence() {
        let good = MatchConfidence.score(winnerRating: .spotOn, strength: 1, octaveAgreed: true,
                                         dialOctaves: 0, falseAlarms: 0)
        let poor = MatchConfidence.score(winnerRating: .close, strength: 0.2, octaveAgreed: false,
                                         dialOctaves: 0.8, falseAlarms: 3)
        #expect(good == 1)
        #expect(poor >= 0 && poor < 0.2)
    }
}

@Suite struct LoudnessTests {
    @Test func cardsSitAboveTheQuietPointButNeverLoud() {
        let thresholds = [Threshold(frequency: 1000, level: -50), Threshold(frequency: 8000, level: -14)]
        #expect(Levels.cardLevel(at: 1000, thresholds: thresholds) == -35)
        #expect(Levels.cardLevel(at: 8000, thresholds: thresholds) == -12)
        #expect(Levels.cardLevel(at: 2000, thresholds: []) == -30)
    }

    @Test func balanceRisesSmoothly() {
        let values = stride(from: 0.0, through: 1.0, by: 0.1).map { Levels.programGain(balance: $0, matchLevel: -35) }
        #expect(zip(values, values.dropFirst()).allSatisfy(<))
        #expect(abs(Levels.decibels(values.last!) + 15) < 0.01)
    }

    @Test func earBalanceNeverBoosts() {
        let curve = EarBalance.curve(for: [
            Threshold(frequency: 500, level: -50), Threshold(frequency: 4000, level: -30),
            Threshold(frequency: 8000, level: -20),
        ])
        #expect(curve.map(\.gain).max() == 0)
        #expect(curve.allSatisfy { $0.gain >= -12 })
    }

    @Test func importedChartIsAnchoredToThisDevice() {
        let points = [ImportedChart.Point(frequency: 1000, left: 10, right: 20),
                      ImportedChart.Point(frequency: 8000, left: 40, right: 60)]
        let result = ImportedChart.thresholds(points: points,
                                              measured: [Threshold(frequency: 1000, level: -45)], ear: .left)
        #expect(result.map(\.level) == [-45, -15])
    }
}

@Suite struct ComposerTests {
    @Test("Same seed, same music", arguments: MusicStyle.allCases)
    func deterministic(style: MusicStyle) {
        var a = Composer(seed: 42, style: style), b = Composer(seed: 42, style: style)
        #expect((50...70).contains(a.tempo))
        for _ in 0..<64 {
            let bar = a.nextBar()
            #expect(bar == b.nextBar())
            #expect(!bar.isEmpty)
            #expect(bar.allSatisfy { $0.beat >= 0 && $0.beat < 4 && $0.length > 0 && (24...96).contains($0.midi) })
        }
    }
}

@Suite struct GuardTests {
    @Test func volumeDrift() {
        var guardian = VolumeGuard()
        #expect(!guardian.hasDrifted(1))
        guardian.lock(at: 0.5)
        #expect(!guardian.hasDrifted(0.52))
        #expect(guardian.hasDrifted(0.5625))
    }

    @Test func reviewMilestones() {
        var state = ReviewState()
        let first = (0..<3).map { _ in state.recordGoodMoment(version: "1.0") }
        #expect(first == [false, false, true])
        state.markAsked(version: "1.0")
        let sameVersion = (0..<30).map { _ in state.recordGoodMoment(version: "1.0") }
        #expect(!sameVersion.contains(true))
        let nextVersion = state.recordGoodMoment(version: "1.1")
        #expect(nextVersion)
        state.hasReviewed = true
        let afterReview = state.recordGoodMoment(version: "1.2")
        #expect(!afterReview)
    }

    @Test func profileRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = ProfileStore(directory: directory)
        #expect(store.load() == nil)
        var profile = EarProfile()
        profile.setCenter(5000)
        profile.setCenters([3000, 7000, 9000], ear: .left)
        try store.save(profile)
        #expect(store.load()?.leftCenters == [3000, 7000])
        #expect(store.load()?.rightCenters == [5000])
        store.erase()
        #expect(store.load() == nil)
    }

    @Test func catalogueRules() {
        let ids = SoundCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(SoundCatalog.all.filter(\.isFree).map(\.id) == ["rain", "pink", "brown"])
        #expect(SoundCatalog.all.count >= 40)
    }
}
