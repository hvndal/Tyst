import Foundation

/// State the widgets need. The ear profile is never placed here.
struct NowPlaying: Codable, Sendable, Equatable {
    var isPlaying = false
    var title = "Custom Rain"
    var symbol = "cloud.rain"

    static let appGroup = "group.com.hvndal.tyst"
    private static let key = "nowPlaying"

    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func load() -> NowPlaying {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(NowPlaying.self, from: data)
        else { return NowPlaying() }
        return value
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { Self.defaults.set(data, forKey: Self.key) }
    }
}

/// The app installs the handler at launch. Audio intents run in the app's
/// process, so widgets, controls and Siri reach the same engine.
@MainActor
enum PlaybackBridge {
    static var handler: (@MainActor @Sendable (Bool) async -> Void)?

    static func setPlaying(_ playing: Bool) async {
        await handler?(playing)
    }
}
