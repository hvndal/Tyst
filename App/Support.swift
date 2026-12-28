import Foundation
import SwiftUI
import TystCore

enum AppInfo {
    /// Replace with the numeric id from App Store Connect before release.
    static let appStoreID = "0000000000"
    static let supportEmail = "support@example.com"
    static var writeReviewURL: URL { URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")! }
    static var feedbackURL: URL { URL(string: "mailto:\(supportEmail)?subject=Tyst%20feedback")! }
}

extension Sound {
    /// Catalogue titles double as the keys of the string table.
    var localizedTitle: String { String(localized: String.LocalizationValue(title)) }
}

extension SoundCategory {
    var titleKey: LocalizedStringKey { LocalizedStringKey(title) }
}

/// Songs you add are copied into the app so they stay available offline.
enum MusicFolder {
    static var url: URL { URL.applicationSupportDirectory.appendingPathComponent("MyMusic", isDirectory: true) }

    static func files() -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        return all.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func add(_ sources: [URL]) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for source in sources {
            let scoped = source.startAccessingSecurityScopedResource()
            defer { if scoped { source.stopAccessingSecurityScopedResource() } }
            let destination = url.appendingPathComponent(source.lastPathComponent)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: source, to: destination)
        }
    }
}

#if DEBUG
/// Launch arguments used by the screenshot job: -tystDemo <screen>
enum DemoMode {
    static var screen: String? { UserDefaults.standard.string(forKey: "tystDemo") }

    @MainActor static func apply(to model: AppModel) {
        guard let screen else { return }
        var profile = EarProfile(confidence: 0.9)
        profile.setCenter(5000)
        profile.leftThresholds = [Threshold(frequency: 1000, level: -46), Threshold(frequency: 8000, level: -28)]
        profile.rightThresholds = profile.leftThresholds
        model.useDemoProfile(profile)
        model.hasOnboarded = screen != "welcome"
        model.favorites = ["ocean", "campfire"]
        switch screen {
        case "tools": model.tab = .tools
        case "settings": model.tab = .settings
        case "cutout": model.sheet = .cutout
        case "reset": model.sheet = .quietReset
        case "night": model.sheet = .night
        case "paywall": model.sheet = .paywall("piano")
        case "cards": model.sheet = .match(.secondNote)
        case "review": model.showsReviewReminder = true
        default: break
        }
    }
}
#endif
