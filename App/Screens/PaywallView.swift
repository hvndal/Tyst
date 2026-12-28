import StoreKit
import SwiftUI
import TystCore
import TystDesign
import TystStore

/// Only ever shown after tapping something Pro. Plays a 20 second preview,
/// shaped to the listener's note, before asking.
struct PaywallView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let soundID: String

    private var sound: Sound { SoundCatalog.sound(soundID) }

    var body: some View {
        ZStack {
            ScreenBackground()
            ScrollView {
                VStack(spacing: Theme.Spacing.m) {
                    HStack {
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly).frame(width: Theme.Size.tap, height: Theme.Size.tap)
                    }
                    SoundArtwork(sound: sound)
                        .frame(height: Theme.Size.dial * 0.6)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
                    Text("Tyst Pro").font(Theme.Typography.hero)
                    previewLine
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        benefit("\(SoundCatalog.all.count - 3) more sounds and music", "music.note")
                        benefit("Mix up to three sounds", "square.stack.3d.up")
                        benefit("Your own music, gently carved", "folder")
                        benefit("Separate ears and a second note", "ear")
                        benefit("A one-page sheet for your audiologist", "doc.richtext")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                    purchaseButton
                    Text("One payment. Yours for good, shared with your family.")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Button("Restore Purchases") { Task { await app.store.restore() } }
                        .font(Theme.Typography.caption)
                        .frame(minHeight: Theme.Size.tap)
                }
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(Theme.Spacing.l)
            }
        }
        .task { await app.preview(sound) }
        .onDisappear { Task { await app.endPreview() } }
        .onChange(of: app.isPro) { _, unlocked in
            guard unlocked else { return }
            dismiss()
            Task { await app.select(sound) }
        }
    }

    @ViewBuilder private var previewLine: some View {
        if app.previewRemaining > 0 {
            Label("\(sound.localizedTitle), shaped to you · \(app.previewRemaining)s", systemImage: "waveform")
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Colors.accent)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(Motion.fadeIn, value: app.previewRemaining)
        } else {
            Button("Hear \(sound.localizedTitle) again") { Task { await app.preview(sound) } }
                .font(Theme.Typography.caption)
                .frame(minHeight: Theme.Size.tap)
        }
    }

    @ViewBuilder private var purchaseButton: some View {
        if let product = app.store.proProduct {
            Button {
                Task { await app.store.purchase(product) }
            } label: {
                // One label that morphs; the capsule keeps its full width.
                Text(buttonTitle(product))
                    .contentTransition(.numericText())
                    .animation(Motion.snappyControl, value: app.store.state)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(app.store.state == .working)
            if app.store.state == .failed {
                Text("The purchase did not go through. Try again.")
                    .font(Theme.Typography.caption).foregroundStyle(Theme.Colors.caution)
            }
        } else {
            Button("Unlock") {}
                .buttonStyle(PrimaryButtonStyle())
                .disabled(true)
                .skeleton()
                .accessibilityLabel("Store is loading")
                .task { await app.store.load() }
        }
    }

    private func buttonTitle(_ product: Product) -> LocalizedStringKey {
        switch app.store.state {
        case .working: "Preparing"
        case .unlocked: "Unlocked"
        case .pending: "Waiting for approval"
        case .idle, .failed: "Unlock for \(product.displayPrice)"
        }
    }

    private func benefit(_ text: LocalizedStringKey, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).font(Theme.Typography.body)
    }
}
