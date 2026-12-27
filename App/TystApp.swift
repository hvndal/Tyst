import AppIntents
import SwiftUI
import TystDesign

@main
struct TystApp: App {
    @State private var model: AppModel

    init() {
        let model = AppModel()
        _model = State(initialValue: model)
        // Widgets, Control Center and Siri may start the app just to play.
        PlaybackBridge.setPlaying = { playing in await model.setPlaying(playing) }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Theme.Colors.accent)
                .task { await model.start() }
                .onOpenURL { model.open($0) }
        }
    }
}

struct TystShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PlayTystIntent(), phrases: ["Play \(.applicationName)"],
                    shortTitle: "Play Tyst", systemImageName: "play.fill")
        AppShortcut(intent: StopTystIntent(), phrases: ["Stop \(.applicationName)"],
                    shortTitle: "Stop Tyst", systemImageName: "stop.fill")
    }
}
