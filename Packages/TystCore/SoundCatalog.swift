import Foundation
import TystDSP

/// One ingredient of a live-synthesised soundscape.
public struct Layer: Sendable, Equatable {
    public var kind: Int32 = 0
    public var color: Int32 = 1
    public var gain: Float = 0.3
    public var lowpass: Float = 0
    public var highpass: Float = 0
    public var modRate: Float = 0
    public var modDepth: Float = 0
    public var density: Float = 0
    public var low: Float = 0
    public var high: Float = 0
    public var decay: Float = 0
    public var pulse: Float = 0
    public var bend: Float = 1

    public var cValue: tyst_layer {
        tyst_layer(kind: kind, color: color, gain: gain, lowpass_hz: lowpass, highpass_hz: highpass,
                   mod_rate_hz: modRate, mod_depth: modDepth, density: density, freq_lo: low,
                   freq_hi: high, decay_ms: decay, pulse_hz: pulse, bend: bend)
    }
}

private enum NoiseColor { static let white: Int32 = 0, pink: Int32 = 1, brown: Int32 = 2 }

private func noise(_ color: Int32, _ gain: Float, lp: Float = 0, hp: Float = 0,
                   rate: Float = 0, depth: Float = 0) -> Layer {
    Layer(kind: 0, color: color, gain: gain, lowpass: lp, highpass: hp, modRate: rate, modDepth: depth)
}
private func swell(_ color: Int32, _ gain: Float, lp: Float, hp: Float = 0,
                   rate: Float, depth: Float) -> Layer {
    Layer(kind: 4, color: color, gain: gain, lowpass: lp, highpass: hp, modRate: rate, modDepth: depth)
}
/// Tonal droplets.
private func drops(_ gain: Float, _ density: Float, _ low: Float, _ high: Float, _ decay: Float) -> Layer {
    Layer(kind: 1, color: 1, gain: gain, density: density, low: low, high: high, decay: decay)
}
/// Noisy crackles.
private func crackle(_ gain: Float, _ density: Float, _ low: Float, _ high: Float, _ decay: Float) -> Layer {
    Layer(kind: 1, color: 0, gain: gain, density: density, low: low, high: high, decay: decay)
}
private func calls(_ gain: Float, _ density: Float, _ low: Float, _ high: Float, length: Float,
                   pulse: Float = 0, bend: Float = 1) -> Layer {
    Layer(kind: 2, color: 1, gain: gain, density: density, low: low, high: high,
          decay: length, pulse: pulse, bend: bend)
}
private func bells(_ gain: Float, _ density: Float, _ low: Float, _ high: Float, length: Float) -> Layer {
    Layer(kind: 2, color: 2, gain: gain, density: density, low: low, high: high, decay: length)
}
private func hum(_ gain: Float, _ frequency: Float, rate: Float = 0, depth: Float = 0) -> Layer {
    Layer(kind: 3, gain: gain, modRate: rate, modDepth: depth, low: frequency)
}

public enum SoundCategory: String, Sendable, CaseIterable, Identifiable {
    case rain, water, air, wild, cozy, travel, noise, music, yours
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .rain: "Rain"
        case .water: "Water"
        case .air: "Wind"
        case .wild: "Wildlife"
        case .cozy: "Cozy"
        case .travel: "Travel"
        case .noise: "Calm Noise"
        case .music: "Music"
        case .yours: "Yours"
        }
    }
}

public struct Sound: Sendable, Identifiable, Equatable {
    public enum Source: Sendable, Equatable {
        case scape([Layer])
        case music(MusicStyle)
        case userFile
    }

    public let id: String
    public let title: String
    public let category: SoundCategory
    /// SF Symbol used on the card and wherever artwork is missing.
    public let symbol: String
    public let isFree: Bool
    public let source: Source
    /// Loudness match between recipes.
    public let trim: Float
}

public enum SoundCatalog {
    public static let defaultID = "rain"

    public static func sound(_ id: String) -> Sound { all.first { $0.id == id } ?? all[0] }
    public static func sounds(in category: SoundCategory) -> [Sound] { all.filter { $0.category == category } }

    private static func scape(_ id: String, _ title: String, _ category: SoundCategory, _ symbol: String,
                              free: Bool = false, trim: Float = 1, _ layers: [Layer]) -> Sound {
        Sound(id: id, title: title, category: category, symbol: symbol, isFree: free,
              source: .scape(layers), trim: trim)
    }

    private static func music(_ id: String, _ title: String, _ symbol: String, _ style: MusicStyle) -> Sound {
        Sound(id: id, title: title, category: .music, symbol: symbol, isFree: false,
              source: .music(style), trim: 1)
    }

    public static let all: [Sound] = [
        // Rain
        scape("rain", "Custom Rain", .rain, "cloud.rain", free: true, trim: 1.02, [
            noise(NoiseColor.pink, 0.55, lp: 7000, hp: 400), noise(NoiseColor.brown, 0.18, lp: 500),
            drops(0.10, 60, 2000, 7000, 6)]),
        scape("softrain", "Soft Drizzle", .rain, "cloud.drizzle", trim: 2.69, [
            noise(NoiseColor.pink, 0.4, lp: 4500, hp: 600), drops(0.14, 18, 1500, 5000, 10)]),
        scape("downpour", "Downpour", .rain, "cloud.heavyrain", trim: 0.54, [
            noise(NoiseColor.white, 0.3, lp: 9000, hp: 200), noise(NoiseColor.brown, 0.45, lp: 800),
            drops(0.08, 140, 1500, 8000, 5)]),
        scape("tent", "Rain on a Tent", .rain, "tent", trim: 0.96, [
            noise(NoiseColor.pink, 0.22, lp: 2500), noise(NoiseColor.brown, 0.22, lp: 600),
            drops(0.30, 35, 300, 1200, 18)]),
        scape("window", "Rain on Glass", .rain, "window.vertical.closed", trim: 1.62, [
            noise(NoiseColor.pink, 0.22, lp: 3000, hp: 500), drops(0.20, 14, 1800, 4200, 25),
            noise(NoiseColor.brown, 0.15, lp: 300)]),
        scape("thunder", "Far Thunder", .rain, "cloud.bolt.rain", trim: 0.44, [
            noise(NoiseColor.pink, 0.3, lp: 5000, hp: 400), drops(0.08, 45, 2000, 6000, 6),
            swell(NoiseColor.brown, 0.9, lp: 220, rate: 0.05, depth: 1.0)]),
        // Water
        scape("stream", "Forest Stream", .water, "water.waves", trim: 1.98, [
            noise(NoiseColor.white, 0.18, lp: 3500, hp: 800, rate: 3, depth: 0.5),
            drops(0.09, 90, 500, 2200, 14), noise(NoiseColor.brown, 0.12, lp: 600)]),
        scape("river", "Slow River", .water, "water.waves.and.arrow.down", trim: 1.50, [
            noise(NoiseColor.pink, 0.55, lp: 2200, hp: 150, rate: 1.2, depth: 0.3), drops(0.08, 40, 300, 1200, 20)]),
        scape("waterfall", "Waterfall", .water, "drop.degreesign", trim: 0.41, [
            noise(NoiseColor.white, 0.28, lp: 5000, hp: 100), noise(NoiseColor.brown, 0.6, lp: 900)]),
        scape("ocean", "Ocean Waves", .water, "water.waves", trim: 0.84, [
            swell(NoiseColor.pink, 0.9, lp: 3000, hp: 80, rate: 0.1, depth: 0.92), noise(NoiseColor.brown, 0.22, lp: 300)]),
        scape("shore", "Calm Shore", .water, "beach.umbrella", trim: 1.26, [
            swell(NoiseColor.pink, 0.55, lp: 2000, hp: 200, rate: 0.14, depth: 0.8),
            crackle(0.08, 6, 1000, 3000, 4), noise(NoiseColor.brown, 0.18, lp: 350)]),
        scape("cave", "Dripping Cave", .water, "drop", trim: 0.86, [
            noise(NoiseColor.brown, 0.3, lp: 300), drops(0.3, 1.5, 700, 2600, 120)]),
        scape("underwater", "Under Water", .water, "fish", trim: 0.27, [
            noise(NoiseColor.brown, 0.9, lp: 350, rate: 0.2, depth: 0.4), drops(0.1, 1.2, 300, 900, 60)]),
        // Wind
        scape("breeze", "Gentle Wind", .air, "wind", trim: 0.72, [
            noise(NoiseColor.pink, 0.6, lp: 900, rate: 0.25, depth: 0.8)]),
        scape("mountain", "Mountain Wind", .air, "mountain.2", trim: 0.31, [
            noise(NoiseColor.brown, 0.8, lp: 1500, rate: 0.4, depth: 0.9),
            noise(NoiseColor.pink, 0.16, lp: 2600, hp: 1200, rate: 0.7, depth: 1.0)]),
        scape("leaves", "Rustling Leaves", .air, "leaf", trim: 1.23, [
            noise(NoiseColor.pink, 0.3, lp: 4000, hp: 700, rate: 0.35, depth: 0.85),
            noise(NoiseColor.brown, 0.2, lp: 500), calls(0.08, 0.15, 2500, 4200, length: 140, bend: 1.3)]),
        scape("blizzard", "Snow Storm", .air, "wind.snow", trim: 0.50, [
            noise(NoiseColor.white, 0.18, lp: 1800, hp: 600, rate: 0.8, depth: 0.9),
            swell(NoiseColor.brown, 0.7, lp: 700, rate: 0.2, depth: 0.7)]),
        // Wildlife
        scape("rainforest", "Rainforest", .wild, "tree", trim: 1.32, [
            noise(NoiseColor.pink, 0.26, lp: 5000, hp: 500), drops(0.1, 20, 1200, 4000, 12),
            calls(0.12, 1.2, 1800, 4500, length: 160, bend: 1.3),
            calls(0.04, 2.5, 5200, 6400, length: 500, pulse: 40),
            noise(NoiseColor.brown, 0.18, lp: 400)]),
        scape("crickets", "Night Crickets", .wild, "moon.stars", trim: 1.27, [
            noise(NoiseColor.brown, 0.2, lp: 400), calls(0.12, 3.5, 4200, 4900, length: 350, pulse: 28)]),
        scape("frogs", "Frog Pond", .wild, "lizard", trim: 1.56, [
            noise(NoiseColor.brown, 0.16, lp: 500), calls(0.3, 1.6, 180, 420, length: 220, pulse: 38, bend: 0.92),
            calls(0.05, 2.0, 4000, 4600, length: 300, pulse: 26)]),
        scape("birds", "Morning Birds", .wild, "bird", trim: 1.38, [
            noise(NoiseColor.pink, 0.14, lp: 3000, hp: 500, rate: 0.3, depth: 0.6),
            noise(NoiseColor.brown, 0.18, lp: 400),
            calls(0.16, 1.1, 2200, 5200, length: 140, bend: 1.35),
            calls(0.12, 0.5, 1500, 2800, length: 260, pulse: 14, bend: 0.8)]),
        // Cozy
        scape("campfire", "Campfire", .cozy, "flame", trim: 0.49, [
            noise(NoiseColor.brown, 0.5, lp: 500, rate: 2, depth: 0.4),
            crackle(0.5, 9, 1500, 6000, 3), crackle(0.4, 1.5, 500, 1500, 9)]),
        scape("fireplace", "Fireplace", .cozy, "fireplace", trim: 0.52, [
            noise(NoiseColor.brown, 0.5, lp: 350), noise(NoiseColor.pink, 0.09, lp: 2000, hp: 300, rate: 3, depth: 0.7),
            crackle(0.35, 5, 1000, 4000, 4)]),
        scape("purr", "Cat Purr", .cozy, "cat", trim: 0.74, [
            calls(0.3, 0.6, 90, 110, length: 1800, pulse: 25), noise(NoiseColor.brown, 0.35, lp: 260)]),
        scape("fan", "Desk Fan", .cozy, "fan.desk", trim: 0.97, [
            noise(NoiseColor.pink, 0.45, lp: 1800), hum(0.05, 110)]),
        scape("aircon", "Air Conditioner", .cozy, "air.conditioner.horizontal", trim: 0.34, [
            noise(NoiseColor.brown, 0.75, lp: 900), noise(NoiseColor.white, 0.04, lp: 5000, hp: 2000), hum(0.035, 60)]),
        scape("dryer", "Tumble Dryer", .cozy, "washer", trim: 0.40, [
            hum(0.07, 52), noise(NoiseColor.brown, 0.6, lp: 600, rate: 1.6, depth: 0.5), drops(0.15, 2.4, 200, 500, 30)]),
        scape("chimes", "Wind Chimes", .cozy, "bell", trim: 2.60, [
            noise(NoiseColor.pink, 0.14, lp: 1500, rate: 0.3, depth: 0.8), bells(0.16, 0.7, 800, 2400, length: 2800)]),
        scape("bowls", "Singing Bowls", .cozy, "circle.circle", trim: 1.93, [
            bells(0.3, 0.18, 180, 520, length: 9000), noise(NoiseColor.brown, 0.12, lp: 300)]),
        // Travel
        scape("plane", "Airplane Cabin", .travel, "airplane", trim: 0.32, [
            noise(NoiseColor.brown, 0.8, lp: 700), noise(NoiseColor.pink, 0.15, lp: 3000, hp: 300), hum(0.05, 95)]),
        scape("train", "Night Train", .travel, "tram", trim: 0.42, [
            noise(NoiseColor.brown, 0.6, lp: 500), crackle(0.3, 2.6, 200, 800, 20), hum(0.03, 70),
            noise(NoiseColor.pink, 0.1, lp: 1500, hp: 200, rate: 0.4, depth: 0.5)]),
        scape("car", "Long Drive", .travel, "car", trim: 0.28, [
            noise(NoiseColor.brown, 0.85, lp: 420, rate: 0.3, depth: 0.2), noise(NoiseColor.pink, 0.1, lp: 2500, hp: 500)]),
        scape("space", "Deep Space", .travel, "sparkles", trim: 0.65, [
            hum(0.09, 55, rate: 0.1, depth: 0.4), noise(NoiseColor.brown, 0.4, lp: 200),
            noise(NoiseColor.pink, 0.07, lp: 1200, rate: 0.08, depth: 0.8)]),
        // Calm noise
        scape("pink", "Pink Calm", .noise, "circle.hexagongrid", free: true, trim: 0.52, [noise(NoiseColor.pink, 0.7)]),
        scape("brown", "Brown Calm", .noise, "circle.grid.3x3.fill", free: true, trim: 0.27, [noise(NoiseColor.brown, 0.9, lp: 2000)]),
        scape("white", "Soft White", .noise, "circle.grid.2x2", trim: 2.49, [noise(NoiseColor.white, 0.25, lp: 10000)]),
        scape("green", "Green Calm", .noise, "leaf.circle", trim: 5.91, [noise(NoiseColor.white, 0.45, lp: 1200, hp: 250)]),
        scape("deep", "Deep Rumble", .noise, "waveform.path", trim: 0.27, [noise(NoiseColor.brown, 1.0, lp: 180)]),
        // Music
        music("piano", "Custom Piano", "pianokeys", .piano),
        music("pads", "Warm Pads", "waveform", .pads),
        music("bellmusic", "Soft Bells", "bell.badge", .bells),
        music("musicbox", "Music Box", "music.note.list", .musicBox),
        music("harp", "Quiet Harp", "guitars", .harp),
        // Yours
        Sound(id: "mymusic", title: "My Music", category: .yours, symbol: "folder", isFree: false,
              source: .userFile, trim: 1),
    ]
}
