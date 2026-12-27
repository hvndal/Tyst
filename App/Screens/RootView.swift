import StoreKit
import SwiftUI
import TystDesign

struct RootView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        ZStack {
            if app.hasOnboarded {
                TabView(selection: $app.tab) {
                    Tab("Sounds", systemImage: "waveform", value: AppTab.sounds) { StudioView() }
                    Tab("Tools", systemImage: "slider.horizontal.3", value: AppTab.tools) { ToolsView() }
                    Tab("Settings", systemImage: "gearshape", value: AppTab.settings) { SettingsView() }
                }
            } else {
                MatchFlowView(mode: .full)
            }
            if app.showsReviewReminder {
                if ReviewReminder.usesCustomCard {
                    ReviewReminderCard().transition(Motion.fastCrossfade)
                } else {
                    SystemReviewRequest()
                }
            }
        }
        .animation(Motion.calmLayout, value: app.showsReviewReminder)
        .sheet(item: Binding(
            get: { app.sheet.flatMap { $0 == .night ? nil : $0 } },
            set: { app.sheet = $0 })
        ) { sheet in
            sheetContent(sheet)
                .presentationCornerRadius(Theme.Radius.sheet)
        }
        .fullScreenCover(isPresented: Binding(
            get: { app.sheet == .night },
            set: { if !$0 { app.sheet = nil } })
        ) { NightView() }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: AppSheet) -> some View {
        switch sheet {
        case .paywall(let id): PaywallView(soundID: id)
        case .cutout: CutoutView()
        case .quietReset: QuietResetView()
        case .match(let mode): MatchFlowView(mode: mode)
        case .night: EmptyView()
        }
    }
}

private struct SystemReviewRequest: View {
    @Environment(AppModel.self) private var app
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        Color.clear.allowsHitTesting(false).onAppear {
            app.reviewReminderShown()
            app.showsReviewReminder = false
            requestReview()
        }
    }
}
