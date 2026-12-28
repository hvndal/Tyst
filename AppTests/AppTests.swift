import AVFoundation
import PDFKit
import Testing
import TystCore
import TystDSP
import UIKit
@testable import Tyst
@testable import TystAudio

@MainActor
@Suite struct BundleTests {
    @Test func fontsAreRegistered() {
        #expect(UIFont(name: "SourceSerif4-SemiBold", size: 12) != nil)
        #expect(UIFont(name: "SourceSerif4-Regular", size: 12) != nil)
    }

    @Test func instrumentBankIsBundledAndLoads() throws {
        let url = try #require(Bundle.main.url(forResource: "tyst", withExtension: "sf2"))
        let engine = AVAudioEngine()
        let sampler = AVAudioUnitSampler()
        engine.attach(sampler)
        engine.connect(sampler, to: engine.mainMixerNode, format: nil)
        for style in MusicStyle.allCases {
            try sampler.loadSoundBankInstrument(at: url, program: style.rawValue,
                                                bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB), bankLSB: 0)
        }
    }

    @Test("Every sound has artwork and a real symbol", arguments: SoundCatalog.all)
    func artwork(sound: Sound) {
        #expect(UIImage(named: "art-\(sound.id).jpg") != nil, "art-\(sound.id).jpg")
        #expect(UIImage(systemName: sound.symbol) != nil, "symbol \(sound.symbol)")
    }

    @Test func audiologistSheetIsOnePage() throws {
        var profile = EarProfile(confidence: 0.8)
        profile.setCenter(5000)
        profile.leftThresholds = [Threshold(frequency: 1000, level: -46), Threshold(frequency: 8000, level: -28)]
        profile.rightThresholds = profile.leftThresholds
        let url = try #require(AudiologistReport.render(profile))
        #expect(PDFDocument(url: url)?.pageCount == 1)
    }
}

@MainActor
@Suite struct LanguageTests {
    private func bundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"), "\(language).lproj")
        return try #require(Bundle(path: path))
    }

    @Test("Every sound has a name in every language",
          arguments: ["es", "es-419", "fr", "fr-CA", "de", "it", "nl", "sv", "pt-BR", "pt-PT", "ja", "ko"])
    func soundNames(language: String) throws {
        let strings = try bundle(language)
        for name in SoundCatalog.all.map(\.title) + SoundCategory.allCases.map(\.title) {
            #expect(strings.localizedString(forKey: name, value: "MISSING", table: nil) != "MISSING", "\(name)")
        }
    }

    @Test("Regional wording is kept apart", arguments: [
        ("es", "Campfire", "Hoguera"), ("es-419", "Campfire", "Fogata"),
        ("pt-BR", "Night Train", "Trem noturno"), ("pt-PT", "Night Train", "Comboio noturno"),
        ("fr", "Tumble Dryer", "Sèche-linge"), ("fr-CA", "Tumble Dryer", "Sécheuse"),
        ("en", "Favourites", "Favorites"), ("en-GB", "Cozy", "Cosy"),
        ("ja", "Custom Rain", "あなたの雨"), ("ko", "Custom Rain", "맞춤 빗소리"),
    ])
    func regions(language: String, key: String, expected: String) throws {
        #expect(try bundle(language).localizedString(forKey: key, value: "MISSING", table: nil) == expected)
    }

    @Test func widgetsCarryTheSameLanguages() throws {
        let plugins = try #require(Bundle.main.builtInPlugInsURL)
        let widgets = try #require(Bundle(url: plugins.appendingPathComponent("TystWidgetsExtension.appex")))
        #expect(widgets.path(forResource: "ja", ofType: "lproj") != nil)
        #expect(widgets.path(forResource: "pt-PT", ofType: "lproj") != nil)
    }
}

@Suite struct NotchUnitTests {
    /// Runs the Audio Unit inside an offline engine and checks the cut.
    @Test func unitCutsTheMatchedNote() throws {
        let rate = DSPHandle.sampleRate
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
        let handle = DSPHandle()
        NotchAU.register()
        let unit = AVAudioUnitEffect(audioComponentDescription: NotchAU.componentDescription)
        let notch = try #require(unit.auAudioUnit as? NotchAU)
        notch.connect(handle)

        var config = tyst_notch_config()
        config.enabled = 1
        config.width_octaves = 0.5
        config.count_left = 1
        config.count_right = 1
        config.centers_left.0 = 4000
        config.centers_right.0 = 4000
        tyst_engine_set_notch(handle.engine, &config)
        tyst_engine_fade(handle.engine, 1, 0, 0.001)

        let engine = AVAudioEngine()
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 1024)
        let source = makeSine(frequency: 4000, amplitude: 0.3, format: format)
        engine.attach(source)
        engine.attach(unit)
        engine.connect(source, to: unit, format: format)
        engine.connect(unit, to: engine.mainMixerNode, format: format)
        try engine.start()
        defer { engine.stop() }

        let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 1024)!
        var energy = 0.0, samples = 0, rendered = 0
        while rendered < Int(rate) {
            _ = try engine.renderOffline(1024, to: buffer)
            if rendered > Int(rate / 2), let data = buffer.floatChannelData?[0] {
                for i in 0..<Int(buffer.frameLength) { energy += Double(data[i] * data[i]) }
                samples += Int(buffer.frameLength)
            }
            rendered += Int(buffer.frameLength)
        }
        let level = 10 * log10(energy / Double(max(samples, 1)) + 1e-20)
        #expect(level < -48, "residual \(level) dB")
    }
}

private func makeSine(frequency: Double, amplitude: Float, format: AVAudioFormat) -> AVAudioSourceNode {
    var phase = 0.0
    let step = 2 * Double.pi * frequency / format.sampleRate
    return AVAudioSourceNode(format: format) { _, _, frameCount, bufferList -> OSStatus in
        let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
        for i in 0..<Int(frameCount) {
            let value = amplitude * Float(sin(phase))
            phase += step
            for buffer in buffers { buffer.mData?.assumingMemoryBound(to: Float.self)[i] = value }
        }
        return noErr
    }
}
