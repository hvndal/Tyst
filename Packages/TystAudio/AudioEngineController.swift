#if os(iOS)
@preconcurrency import AVFoundation
import TystCore
import TystDSP

public actor AudioEngineController {
    private let engine = AVAudioEngine()
    private let handle = DSPHandle()
    private let sampler = AVAudioUnitSampler()
    private let reverb = AVAudioUnitReverb()
    private let filePlayer = AVAudioPlayerNode()
    private let programMix = AVAudioMixerNode()
    private var observer: SessionObserver?
    private var built = false
    private var mixWithOthers = false

    public nonisolated let events: AsyncStream<AudioEvent>
    private let continuation: AsyncStream<AudioEvent>.Continuation

    private var composerTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var probeTask: Task<Void, Never>?
    private var stopTask: Task<Void, Never>?
    private var soundBankPreset: UInt8?
    private var userFiles: [URL] = []
    private var fileIndex = 0
    private var fileGeneration = 0

    public private(set) var isPlaying = false
    private var current: Sound?

    public init() {
        (events, continuation) = AsyncStream.makeStream(of: AudioEvent.self, bufferingPolicy: .bufferingNewest(32))
    }

    // MARK: graph

    private func build() throws {
        guard !built else { return }
        NotchAU.register()
        let format = AVAudioFormat(standardFormatWithSampleRate: DSPHandle.sampleRate, channels: 2)!
        let unit = AVAudioUnitEffect(audioComponentDescription: NotchAU.componentDescription)
        guard let notch = unit.auAudioUnit as? NotchAU else { throw AudioError.unitUnavailable }
        notch.connect(handle)
        let scapeNode = makeScapeNode(handle, format: format)
        for node in [scapeNode, sampler, reverb, filePlayer, programMix, unit] as [AVAudioNode] {
            engine.attach(node)
        }
        reverb.loadFactoryPreset(.largeHall2)
        reverb.wetDryMix = 38
        engine.connect(scapeNode, to: programMix, format: format)
        engine.connect(sampler, to: reverb, format: format)
        engine.connect(reverb, to: programMix, format: format)
        engine.connect(filePlayer, to: programMix, format: format)
        engine.connect(programMix, to: unit, format: format)
        engine.connect(unit, to: engine.mainMixerNode, format: format)
        let continuation = continuation
        observer = SessionObserver(handle: handle) { continuation.yield($0) }
        built = true
    }

    private func activate() throws {
        try build()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: mixWithOthers ? [.mixWithOthers] : [])
        try session.setPreferredSampleRate(DSPHandle.sampleRate)
        try session.setActive(true)
        handle.revive()
        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
    }

    public func setMixWithOthers(_ value: Bool) throws {
        mixWithOthers = value
        if engine.isRunning { try activate() }
    }

    public func outputRoute() -> OutputRoute {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let headphoneTypes: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .usbAudio]
        let port = outputs.first
        let name = port?.portName ?? "iPhone"
        return OutputRoute(name: name,
                           isHeadphones: port.map { headphoneTypes.contains($0.portType) } ?? false,
                           isAirPods: name.localizedCaseInsensitiveContains("airpods"))
    }

    public var spatialStereoEnabled: Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.isSpatialAudioEnabled }
    }

    public var outputVolume: Float { AVAudioSession.sharedInstance().outputVolume }

    // MARK: profile

    public func apply(profile: EarProfile?, notchEnabled: Bool = true, earBalanced: Bool) {
        var config = tyst_notch_config()
        if let profile, notchEnabled, profile.hasMatch {
            config.enabled = 1
            config.width_octaves = Float(profile.width.rawValue)
            let left = profile.leftCenters.map(Float.init), right = profile.rightCenters.map(Float.init)
            config.count_left = Int32(min(left.count, 2))
            config.count_right = Int32(min(right.count, 2))
            if left.count > 0 { config.centers_left.0 = left[0] }
            if left.count > 1 { config.centers_left.1 = left[1] }
            if right.count > 0 { config.centers_right.0 = right[0] }
            if right.count > 1 { config.centers_right.1 = right[1] }
        }
        tyst_engine_set_notch(handle.engine, &config)

        guard let profile, earBalanced, let left = taps(for: profile.leftThresholds),
              let right = taps(for: profile.rightThresholds.isEmpty ? profile.leftThresholds : profile.rightThresholds)
        else {
            tyst_engine_set_eq(handle.engine, nil, nil, 0)
            return
        }
        tyst_engine_set_eq(handle.engine, left, right, 1)
    }

    private func taps(for thresholds: [Threshold]) -> [Float]? {
        let curve = EarBalance.curve(for: thresholds)
        guard !curve.isEmpty else { return nil }
        var taps = [Float](repeating: 0, count: Int(TYST_EQ_TAPS))
        let frequencies = curve.map { Float($0.frequency) }, gains = curve.map { Float($0.gain) }
        tyst_design_fir(DSPHandle.sampleRate, frequencies, gains, Int32(curve.count), &taps, Int32(TYST_EQ_TAPS))
        return taps
    }

    public func setLevel(balance: Double, matchLevel: Double) {
        tyst_engine_set_program_gain(handle.engine, Float(Levels.programGain(balance: balance, matchLevel: matchLevel)))
    }

    // MARK: playback

    /// Starts or switches sound. Every start fades in over 1.5 seconds.
    public func play(_ sound: Sound, layers: [MixLayer] = []) async throws {
        stopTask?.cancel()
        try activate()
        let wasPlaying = isPlaying
        isPlaying = true
        current = sound
        composerTask?.cancel()
        composerTask = nil
        stopFiles()
        sampler.reset()
        tyst_engine_set_fill_gain(handle.engine, 0)
        setLayers(layers)
        if !wasPlaying { tyst_engine_fade(handle.engine, 1, 0, Levels.fadeIn) }

        switch sound.source {
        case .scape:
            handle.setSlot(0, sound: sound)
        case .music(let style):
            startMusic(style)
        case .userFile:
            handle.setSlot(0, sound: nil)
            try playUserFiles()
        }
    }

    /// Up to two extra sounds on top of the main one.
    public func setLayers(_ layers: [MixLayer]) {
        for slot in 1...2 {
            let layer = layers.indices.contains(slot - 1) ? layers[slot - 1] : nil
            handle.setSlot(slot, sound: layer.map { SoundCatalog.sound($0.id) }, gain: layer?.level ?? 0)
        }
    }

    /// Fades out over 0.8 seconds, then lets the hardware rest.
    public func stop() {
        guard isPlaying else { return }
        isPlaying = false
        sleepTask?.cancel()
        probeTask?.cancel()
        tyst_engine_set_probe(handle.engine, 1000, -200)
        tyst_engine_fade(handle.engine, 0, 0, Levels.fadeOut)
        stopTask = Task {
            try? await Task.sleep(for: .seconds(Levels.fadeOut + 0.2))
            guard !Task.isCancelled else { return }
            self.shutDown()
        }
    }

    private func shutDown() {
        composerTask?.cancel()
        composerTask = nil
        stopFiles()
        sampler.reset()
        for slot in 0...2 { handle.setSlot(slot, sound: nil) }
        engine.pause()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Headphones pulled or a call arrived: silent now, no fade.
    public func halt() {
        handle.kill()
        isPlaying = false
        sleepTask?.cancel()
        probeTask?.cancel()
        composerTask?.cancel()
        composerTask = nil
        tyst_engine_stop_tone(handle.engine)
        tyst_engine_set_probe(handle.engine, 1000, -200)
        stopFiles()
        engine.pause()
    }

    // MARK: sleep fade

    /// Fades to silence on the render thread so nothing wakes the listener.
    public func scheduleSleepFade(minutes: Int?) {
        sleepTask?.cancel()
        guard isPlaying else { return }
        guard let minutes else {
            tyst_engine_fade(handle.engine, 1, 0, Levels.fadeIn)
            return
        }
        let fade = 120.0
        let total = Double(minutes) * 60
        tyst_engine_fade(handle.engine, 0, total - fade, fade)
        sleepTask = Task {
            try? await Task.sleep(for: .seconds(total + 5))
            guard !Task.isCancelled else { return }
            self.isPlaying = false
            self.shutDown()
            self.continuation.yield(.sleepFadeFinished)
        }
    }

    // MARK: quiet reset

    /// A 60 second calibrated wash that then fades away completely.
    public func playQuietReset(matchLevel: Double, seconds: Double = 60) throws {
        try activate()
        stopTask?.cancel()
        sleepTask?.cancel()
        composerTask?.cancel()
        composerTask = nil
        stopFiles()
        isPlaying = true
        current = nil
        var off = tyst_notch_config()
        tyst_engine_set_notch(handle.engine, &off)
        setLayers([])
        handle.setSlot(0, sound: SoundCatalog.sound("pink"))
        setLevel(balance: 1, matchLevel: min(matchLevel + 4, -18))
        tyst_engine_fade(handle.engine, 1, 0, Levels.fadeIn)
        sleepTask = Task {
            try? await Task.sleep(for: .seconds(seconds - 6))
            guard !Task.isCancelled else { return }
            self.fadeForReset()
        }
    }

    private func fadeForReset() {
        tyst_engine_fade(handle.engine, 0, 0, 6)
        sleepTask = Task {
            try? await Task.sleep(for: .seconds(6.3))
            guard !Task.isCancelled else { return }
            self.isPlaying = false
            self.shutDown()
        }
    }

    // MARK: calibration tones

    public func playTone(frequency: Double, level: Double, ear: Ear = .both,
                         pulses: Int = 0, onMilliseconds: Double = 220, offMilliseconds: Double = 120) throws {
        stopTask?.cancel()
        try activate()
        var tone = tyst_tone(frequency: Float(frequency), level_db: Float(Levels.clampTone(level)),
                             gain_left: ear == .right ? 0 : 1, gain_right: ear == .left ? 0 : 1,
                             on_ms: Float(onMilliseconds), off_ms: Float(offMilliseconds), pulses: Int32(pulses))
        tyst_engine_play_tone(handle.engine, &tone)
    }

    public func stopTone() { tyst_engine_stop_tone(handle.engine) }

    // MARK: hear the cutout

    /// Glides a soft probe up the wave. Where the sound is cut away, it stands out.
    public func testCutout(level: Double) {
        probeTask?.cancel()
        probeTask = Task {
            let duration = 7.0, steps = 420
            for step in 0...steps {
                if Task.isCancelled { break }
                let position = Double(step) / Double(steps)
                let frequency = 300 * pow(12000.0 / 300, position)
                self.probe(frequency, level: Levels.clampTone(level - 6))
                try? await Task.sleep(for: .seconds(duration / Double(steps)))
            }
            self.probe(nil, level: -200)
        }
    }

    private func probe(_ frequency: Double?, level: Double) {
        tyst_engine_set_probe(handle.engine, Float(frequency ?? 1000), Float(frequency == nil ? -200 : level))
        continuation.yield(.probe(frequency))
    }

    public func setSpectrumEnabled(_ enabled: Bool) {
        guard built else { return }
        engine.mainMixerNode.removeTap(onBus: 0)
        guard enabled else { return }
        let continuation = continuation
        installSpectrumTap(on: engine.mainMixerNode) { continuation.yield(.spectrum($0)) }
    }

    // MARK: generative music

    private func startMusic(_ style: MusicStyle) {
        // Soft noise plays at once while the instrument loads.
        handle.setSlot(0, sound: SoundCatalog.sound("pink"), gain: 0.35)
        continuation.yield(.musicPreparing(true))
        composerTask = Task {
            await Task.yield()
            let loaded = self.loadInstrument(style)
            self.continuation.yield(.musicPreparing(false))
            guard loaded, !Task.isCancelled else { return }
            self.handle.setSlot(0, sound: nil)
            tyst_engine_set_fill_gain(self.handle.engine, Float(Levels.linear(Levels.fillLevel)))
            var composer = Composer(seed: UInt64.random(in: 1...UInt64.max), style: style)
            let beat = 60.0 / composer.tempo
            while !Task.isCancelled {
                await self.perform(composer.nextBar(), beat: beat)
            }
        }
    }

    private func loadInstrument(_ style: MusicStyle) -> Bool {
        if soundBankPreset == style.rawValue { return true }
        guard let url = Bundle.main.url(forResource: "tyst", withExtension: "sf2") else { return false }
        do {
            try sampler.loadSoundBankInstrument(at: url, program: style.rawValue,
                                                bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB), bankLSB: 0)
            soundBankPreset = style.rawValue
            return true
        } catch {
            return false
        }
    }

    private func perform(_ bar: [NoteEvent], beat: Double) async {
        var time = 0.0
        for event in bar {
            let wait = (event.beat - time) * beat
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if Task.isCancelled { return }
            time = event.beat
            sampler.startNote(event.midi, withVelocity: event.velocity, onChannel: 0)
            release(event.midi, after: event.length * beat * 0.98)
        }
        let rest = (Composer.beatsPerBar - time) * beat
        if rest > 0 { try? await Task.sleep(for: .seconds(rest)) }
    }

    private func release(_ note: UInt8, after seconds: Double) {
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            self.sampler.stopNote(note, onChannel: 0)
        }
    }

    // MARK: your own music

    public func setUserFiles(_ urls: [URL]) {
        userFiles = urls
        fileIndex = 0
    }

    private func playUserFiles() throws {
        guard !userFiles.isEmpty else { throw AudioError.noFiles }
        fileGeneration += 1
        let generation = fileGeneration
        let url = userFiles[fileIndex % userFiles.count]
        let file = try AVAudioFile(forReading: url)
        engine.disconnectNodeOutput(filePlayer)
        engine.connect(filePlayer, to: programMix, format: file.processingFormat)
        scheduleFile(file, on: filePlayer) { [weak self] in
            Task { await self?.advanceFile(generation) }
        }
        filePlayer.play()
    }

    private func advanceFile(_ generation: Int) {
        guard isPlaying, generation == fileGeneration else { return }
        fileIndex += 1
        try? playUserFiles()
    }

    private func stopFiles() {
        fileGeneration += 1
        if built { filePlayer.stop() }
    }
}

private func scheduleFile(_ file: AVAudioFile, on player: AVAudioPlayerNode, done: @escaping @Sendable () -> Void) {
    player.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { _ in done() }
}

public enum AudioError: Error {
    case unitUnavailable
    case noFiles
}
#endif
