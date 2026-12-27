import StoreKit
import SwiftUI
import TystAudio
import TystCore
import TystDesign
import TystStore

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var report: ReportFile?

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            List {
                Section("Listening") {
                    NavigationLink("Headphone setup") { HeadphoneSettingsView() }
                    Picker("Night Screen fade-out", selection: $app.nightFadeMinutes) {
                        ForEach([15, 30, 60], id: \.self) { Text("\($0) minutes").tag($0) }
                    }
                }
                Section("Your sound match") {
                    Button {
                        if !app.isPro { app.sheet = .paywall("piano") } else { makeReport() }
                    } label: {
                        Label("For Your Audiologist", systemImage: app.isPro ? "doc.richtext" : "lock.fill")
                    }
                    .disabled(app.isPro && app.profile == nil)
                    if app.profile != nil {
                        Button("Forget my sound match", role: .destructive) { app.forgetProfile() }
                    }
                }
                Section("Help") {
                    NavigationLink("Help and Good to know") { HelpView() }
                    Button("Rate Tyst on the App Store") {
                        app.reviewAccepted()
                        openURL(AppInfo.writeReviewURL)
                    }
                    Button("Send feedback") { openURL(AppInfo.feedbackURL) }
                }
                Section("Purchases") {
                    if app.isPro {
                        Label("Tyst Pro unlocked", systemImage: "checkmark.seal.fill")
                    }
                    Button("Restore Purchases") { Task { await app.store.restore() } }
                    ForEach(app.store.tips) { tip in
                        Button("Leave a tip · \(tip.displayPrice)") { Task { await app.store.purchase(tip) } }
                    }
                }
                Section {
                    Text("Everything stays on this iPhone. No accounts, no tracking, no ads.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ScreenBackground())
            .navigationTitle("Settings")
        }
        .sheet(item: $report) { ReportPreview(file: $0) }
    }

    private func makeReport() {
        guard let profile = app.profile else { return }
        report = AudiologistReport.render(profile).map(ReportFile.init)
    }
}

struct HeadphoneSettingsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        List {
            Section("Connected") {
                Label(app.route.name, systemImage: app.route.isHeadphones ? "headphones" : "iphone")
            }
            Section("Volume") {
                VolumeSlider(tint: Theme.Colors.accent, mark: Theme.Colors.warm)
                Text("Your match was made at the halfway mark.")
                    .font(Theme.Typography.caption).foregroundStyle(Theme.Colors.textSecondary)
            }
            Section("Tips") {
                Text("Turn off Spatialize Stereo so left stays left.")
                Text("If you change headphones, run Loudness Re-Check in Tools.")
            }
        }
        .navigationTitle("Headphones")
        .task { await app.refreshRoute() }
    }
}
