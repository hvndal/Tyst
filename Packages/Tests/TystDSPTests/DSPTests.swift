import Foundation
import Testing
import TystDSP
import TystCore

private let rates = [44100.0, 48000.0]
private let centers = [500.0, 1000, 2000, 3150, 4000, 6300, 8000, 10000, 12000]

private func design(_ sampleRate: Double, _ center: Double, _ width: Double) -> [tyst_biquad] {
    var sections = [tyst_biquad](repeating: tyst_biquad(), count: Int(TYST_NOTCH_SECTIONS))
    let status = tyst_design_cheby2_bandstop(
        sampleRate, center * pow(2, -width / 2), center * pow(2, width / 2), 42, &sections)
    precondition(status == 0)
    return sections
}

private func logGrid(_ low: Double, _ high: Double, _ count: Int) -> [Double] {
    (0..<count).map { low * pow(high / low, Double($0) / Double(count - 1)) }
}

/// Renders a stereo sine through the whole master chain.
private func run(_ engine: OpaquePointer, frequency: Double, amplitude: Float,
                 sampleRate: Double, seconds: Double) -> [Float] {
    let total = Int(sampleRate * seconds)
    var output: [Float] = []
    output.reserveCapacity(total)
    var index = 0
    while index < total {
        let count = min(512, total - index)
        var left = (0..<count).map {
            amplitude * Float(sin(2 * Double.pi * frequency * Double(index + $0) / sampleRate))
        }
        var right = left
        tyst_engine_process(engine, &left, &right, UInt32(count))
        output += left
        index += count
    }
    return output
}

private func rms(_ x: ArraySlice<Float>) -> Double {
    (x.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(max(x.count, 1))).squareRoot()
}

@Suite struct NotchFilterTests {
    @Test("Stop band is at least 38 dB down", arguments: rates, [0.5, 1.0])
    func stopBand(sampleRate: Double, width: Double) {
        for center in centers {
            let sections = design(sampleRate, center, width)
            for f in logGrid(center * pow(2, -width / 2), center * pow(2, width / 2), 200) {
                let db = tyst_magnitude_db(sections, Int32(sections.count), sampleRate, f)
                #expect(db <= -38, "\(center) Hz width \(width): \(db) dB at \(f) Hz")
            }
        }
    }

    @Test("Pass band stays within 0.5 dB from 500 Hz to 12 kHz", arguments: rates, [0.5, 1.0])
    func passBand(sampleRate: Double, width: Double) {
        let transition = 1.55 * width  // octaves either side of the note
        for center in centers {
            let sections = design(sampleRate, center, width)
            for f in logGrid(500, 12000, 600) where abs(log2(f / center)) > transition {
                let db = tyst_magnitude_db(sections, Int32(sections.count), sampleRate, f)
                #expect(abs(db) < 0.5, "\(center) Hz width \(width): \(db) dB at \(f) Hz")
            }
        }
    }

    @Test("All poles are inside the unit circle", arguments: rates, [0.5, 1.0])
    func stability(sampleRate: Double, width: Double) {
        for center in [250.0] + centers {
            let sections = design(sampleRate, center, width)
            #expect(tyst_max_pole_radius(sections, Int32(sections.count)) < 1)
        }
    }

    @Test("A tone at the matched note is removed by the live chain", arguments: rates)
    func endToEnd(sampleRate: Double) {
        let engine = tyst_engine_create(sampleRate)!
        defer { tyst_engine_destroy(engine) }
        var config = tyst_notch_config()
        config.enabled = 1
        config.count_left = 1
        config.count_right = 1
        config.centers_left.0 = 4000
        config.centers_right.0 = 4000
        config.width_octaves = 0.5
        tyst_engine_set_notch(engine, &config)
        tyst_engine_fade(engine, 1, 0, 0.001)
        let cut = run(engine, frequency: 4000, amplitude: 0.3, sampleRate: sampleRate, seconds: 1.5)
        let tail = cut.suffix(Int(sampleRate / 2))
        #expect(20 * log10(rms(tail) / (0.3 / 2.0.squareRoot())) < -38)

        let kept = run(engine, frequency: 1000, amplitude: 0.3, sampleRate: sampleRate, seconds: 1.0)
        let keptTail = kept.suffix(Int(sampleRate / 2))
        #expect(abs(20 * log10(rms(keptTail) / (0.3 / 2.0.squareRoot()))) < 0.5)
    }

    @Test("Each ear can have its own two notes")
    func perEarDualNotch() {
        let engine = tyst_engine_create(48000)!
        defer { tyst_engine_destroy(engine) }
        var config = tyst_notch_config()
        config.enabled = 1
        config.width_octaves = 0.5
        config.count_left = 2
        config.centers_left = (2000, 8000)
        config.count_right = 1
        config.centers_right = (4000, 0)
        tyst_engine_set_notch(engine, &config)
        tyst_engine_fade(engine, 1, 0, 0.001)
        for (frequency, leftCut) in [(2000.0, true), (8000.0, true), (4000.0, false)] {
            var left: [Float] = [], right: [Float] = []
            for block in 0..<200 {
                var l = (0..<480).map { 0.3 * Float(sin(2 * Double.pi * frequency * Double(block * 480 + $0) / 48000)) }
                var r = l
                tyst_engine_process(engine, &l, &r, 480)
                if block >= 150 { left += l; right += r }
            }
            let l = rms(left[...]), r = rms(right[...])
            #expect(leftCut ? l < 0.01 && r > 0.15 : r < 0.01 && l > 0.15, "\(frequency): \(l) \(r)")
        }
    }
}

@Suite struct SafetyTests {
    private let toneCeiling = Float(pow(10.0, -12.0 / 20))
    private let masterCeiling = Float(pow(10.0, -1.0 / 20))

    @Test("Limiter holds -1 dBFS on +12 dB overdrive", arguments: rates)
    func limiter(sampleRate: Double) {
        let limiter = tyst_limiter_create(sampleRate, -1)!
        defer { tyst_limiter_destroy(limiter) }
        var generator = SeededGenerator(seed: 7)
        var peak: Float = 0
        for block in 0..<400 {
            var left = (0..<256).map { i -> Float in
                if (block * 256 + i) % 3001 == 0 { return 8 }
                return 4 * Float(sin(Double(block * 256 + i) * 0.13))
            }
            var right = (0..<256).map { _ in Float.random(in: -4...4, using: &generator) }
            tyst_limiter_process(limiter, &left, &right, 256)
            peak = max(peak, left.map(abs).max()!, right.map(abs).max()!)
        }
        #expect(peak <= masterCeiling + 1e-6)
        #expect(peak > 0.7, "limiter should not crush the signal")
    }

    @Test("Test tones never exceed -12 dBFS and start without a click")
    func toneCeilingAndRamp() {
        let engine = tyst_engine_create(48000)!
        defer { tyst_engine_destroy(engine) }
        var tone = tyst_tone(frequency: 1000, level_db: 12, gain_left: 1, gain_right: 1,
                             on_ms: 250, off_ms: 100, pulses: 3)
        tyst_engine_play_tone(engine, &tone)
        let out = run(engine, frequency: 0, amplitude: 0, sampleRate: 48000, seconds: 1.3)
        let peak = out.map(abs).max()!
        #expect(peak <= toneCeiling + 1e-5)
        #expect(peak > toneCeiling * 0.95)
        // A click would be a jump far steeper than a ramped 1 kHz sine.
        let steepest = zip(out, out.dropFirst()).map { abs($1 - $0) }.max()!
        #expect(steepest < toneCeiling * Float(2 * Double.pi * 1000 / 48000) * 1.1)
        #expect(abs(out.last!) < 1e-6, "three pulses then silence")
    }

    @Test("Ramps are 20 ms long")
    func rampLength() {
        let engine = tyst_engine_create(48000)!
        defer { tyst_engine_destroy(engine) }
        var tone = tyst_tone(frequency: 6000, level_db: -20, gain_left: 1, gain_right: 0,
                             on_ms: 0, off_ms: 0, pulses: 0)
        tyst_engine_play_tone(engine, &tone)
        let out = run(engine, frequency: 0, amplitude: 0, sampleRate: 48000, seconds: 0.2)
        let latency = 191  // limiter look-ahead
        let early = out[latency..<(latency + 240)].map(abs).max()!   // first 5 ms
        let late = out[(latency + 1200)..<(latency + 1680)].map(abs).max()!
        #expect(early < late * 0.2)
    }

    @Test("Fades are sample accurate and a delayed fade waits")
    func fades() {
        let engine = tyst_engine_create(48000)!
        defer { tyst_engine_destroy(engine) }
        var zeroL = [Float](repeating: 0, count: 480), zeroR = zeroL
        func advance(_ seconds: Double) {
            for _ in 0..<Int((seconds * 100).rounded()) { tyst_engine_process(engine, &zeroL, &zeroR, 480) }
        }
        tyst_engine_fade(engine, 1, 0, 1.5)
        advance(0.75)
        #expect(abs(tyst_engine_envelope(engine) - 0.5) < 0.01)
        advance(0.75)
        #expect(tyst_engine_envelope(engine) == 1)
        tyst_engine_fade(engine, 0, 2.0, 1.0)
        advance(2.0)
        #expect(tyst_engine_envelope(engine) == 1)
        advance(1.0)
        #expect(tyst_engine_envelope(engine) == 0)
    }

    @Test("Headphone removal silences everything within 5 ms")
    func kill() {
        let engine = tyst_engine_create(48000)!
        defer { tyst_engine_destroy(engine) }
        tyst_engine_fade(engine, 1, 0, 0.001)
        var tone = tyst_tone(frequency: 1000, level_db: -20, gain_left: 1, gain_right: 1,
                             on_ms: 0, off_ms: 0, pulses: 0)
        tyst_engine_play_tone(engine, &tone)
        _ = run(engine, frequency: 440, amplitude: 0.3, sampleRate: 48000, seconds: 0.3)
        tyst_engine_kill(engine)
        let after = run(engine, frequency: 440, amplitude: 0.3, sampleRate: 48000, seconds: 0.05)
        #expect(after.dropFirst(241).allSatisfy { $0 == 0 })
    }
}

@Suite struct SynthesisTests {
    static let scapes: [Sound] = SoundCatalog.all.filter { if case .scape = $0.source { true } else { false } }

    @Test("Every soundscape is audible and stays under -6 dBFS", arguments: scapes)
    func catalogue(sound: Sound) {
        guard case .scape(let layers) = sound.source else { return }
        #expect(layers.count <= Int(TYST_MAX_LAYERS))
        let scape = tyst_scape_create(48000)!
        defer { tyst_scape_destroy(scape) }
        let recipe = layers.map(\.cValue)
        tyst_scape_set_slot(scape, 0, recipe, Int32(recipe.count), sound.trim, 11)
        var left = [Float](repeating: 0, count: 4800), right = left
        var peak: Float = 0, energy = 0.0, samples = 0
        for block in 0..<200 {   // 20 s
            tyst_scape_render(scape, &left, &right, 4800)
            peak = max(peak, left.map(abs).max()!, right.map(abs).max()!)
            if block >= 10 {
                energy += left.reduce(0) { $0 + Double($1) * Double($1) }
                samples += left.count
            }
        }
        let level = 10 * log10(energy / Double(samples) + 1e-20)
        #expect(peak <= Float(pow(10.0, -6.0 / 20)) + 1e-6)
        #expect(level > -26 && level < -14, "\(sound.id): \(level) dB RMS")
    }

    @Test("The equaliser follows the requested curve")
    func equaliser() {
        let frequencies: [Float] = [500, 1000, 2000, 4000, 8000]
        let gains: [Float] = [-6, -6, -4, 0, -2]
        var taps = [Float](repeating: 0, count: Int(TYST_EQ_TAPS))
        tyst_design_fir(48000, frequencies, gains, 5, &taps, Int32(TYST_EQ_TAPS))
        for (f, g) in zip(frequencies, gains) where f >= 2000 {
            #expect(abs(tyst_fir_magnitude_db(taps, Int32(TYST_EQ_TAPS), 48000, Double(f)) - Double(g)) < 1.5)
        }
    }
}
