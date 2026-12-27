import StoreKit
import SwiftUI
import TystDesign

/// Our own "enjoying it?" card, shown only after a good moment.
///
/// App Review Guideline 5.6.1 says custom review prompts are disallowed. The
/// card never collects stars and offers feedback to everyone, but if App Review
/// objects, set `usesCustomCard` to false to use only Apple's prompt.
enum ReviewReminder {
    static let usesCustomCard = true
}

struct ReviewReminderCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.Colors.scrim.ignoresSafeArea().onTapGesture { close() }
            VStack(spacing: Theme.Spacing.m) {
                Image(systemName: "heart.fill").font(Theme.Typography.hero).foregroundStyle(Theme.Colors.warm)
                    .symbolEffect(.breathe, options: .nonRepeating)
                Text("Enjoying Tyst?").font(Theme.Typography.title)
                Text("A quick rating helps other people with ringing ears find it.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                Button("Rate Tyst") {
                    app.reviewAccepted()
                    close()
                    requestReview()
                }
                .buttonStyle(PrimaryButtonStyle())
                Button("Send us a note") { openURL(AppInfo.feedbackURL); close() }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Maybe later") { close() }
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .frame(minHeight: Theme.Size.tap)
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .padding(Theme.Spacing.l)
            .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.sheet))
            .padding(Theme.Spacing.m)
        }
        .accessibilityAddTraits(.isModal)
        .onAppear { app.reviewReminderShown() }
    }

    private func close() { app.showsReviewReminder = false }
}
