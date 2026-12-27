import AppIntents

struct PlayTystIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play Tyst"
    static let description = IntentDescription("Plays your last sound.")

    func perform() async throws -> some IntentResult {
        await PlaybackBridge.setPlaying?(true)
        return .result()
    }
}

struct StopTystIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Stop Tyst"
    static let description = IntentDescription("Fades your sound out.")

    func perform() async throws -> some IntentResult {
        await PlaybackBridge.setPlaying?(false)
        return .result()
    }
}

/// Used by the Control Center toggle and the widget button.
struct SetTystPlayingIntent: SetValueIntent, AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Set Tyst Playback"
    static let isDiscoverable = false

    @Parameter(title: "Playing") var value: Bool

    init() {}
    init(playing: Bool) { value = playing }

    func perform() async throws -> some IntentResult {
        await PlaybackBridge.setPlaying?(value)
        return .result()
    }
}
