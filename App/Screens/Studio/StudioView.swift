import SwiftUI
import TystAudio
import TystCore
import TystDesign
import UniformTypeIdentifiers

struct StudioView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filter: Filter = .all
    @State private var importing = false
    @State private var hasAppeared = false
    @Namespace private var pill

    enum Filter: Hashable {
        case all, favourites
        case category(SoundCategory)
    }

    private var sounds: [Sound] {
        switch filter {
        case .all: SoundCatalog.all
        case .favourites: SoundCatalog.all.filter { app.favorites.contains($0.id) }
        case .category(let category): SoundCatalog.sounds(in: category)
        }
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.s), count: 3)

    var body: some View {
        ZStack {
            ScreenBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    header
                    hero.entrance(0, shown: hasAppeared)
                    PlayerCard().entrance(1, shown: hasAppeared)
                    library.entrance(2, shown: hasAppeared)
                    toggles.entrance(2, shown: hasAppeared)
                }
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.bottom, Theme.Spacing.xl)
            }
        }
        .onAppear { hasAppeared = true }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.mp3, .wav, .mpeg4Audio, UTType("org.xiph.flac") ?? .audio],
                      allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            Task {
                do {
                    try MusicFolder.add(urls)
                    await app.audio.setUserFiles(MusicFolder.files())
                    await app.select(SoundCatalog.sound("mymusic"))
                } catch {
                    app.message = String(localized: "Those files could not be added.")
                }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Tyst").font(Theme.Typography.hero).foregroundStyle(Theme.Colors.textPrimary)
                Label(app.route.name, systemImage: app.route.isHeadphones ? "headphones" : "iphone")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            Spacer()
            Button("Night Screen", systemImage: "moon.fill") { app.sheet = .night }
                .labelStyle(.iconOnly)
                .frame(width: Theme.Size.tap, height: Theme.Size.tap)
                .background(Theme.Colors.surface, in: Circle())
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .padding(.top, Theme.Spacing.s)
    }

    private var hero: some View {
        Button {
            app.sheet = app.profile?.hasMatch == true ? .cutout : .match(.full)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                LivingWaveView(notches: app.profile?.leftCenters.map(WaveScale.position) ?? [])
                    .frame(height: Theme.Size.wave * 0.7)
                Label(app.profile?.hasMatch == true ? "Hear the Cutout" : "Find your note",
                      systemImage: "scope")
                    .font(Theme.Typography.bodyStrong)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            .card()
        }
        .buttonStyle(.press)
    }

    private var library: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Sounds").font(Theme.Typography.title).foregroundStyle(Theme.Colors.textPrimary)
            ScrollView(.horizontal) {
                HStack(spacing: Theme.Spacing.xs) {
                    chip("All", .all)
                    chip("Favourites", .favourites)
                    ForEach(SoundCategory.allCases) { chip($0.titleKey, .category($0)) }
                }
            }
            .scrollIndicators(.hidden)
            if filter == .category(.yours) {
                Button("Add songs from Files", systemImage: "plus") {
                    if app.isPro { importing = true } else { app.sheet = .paywall("mymusic") }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            if filter == .favourites && sounds.isEmpty {
                Text("Press and hold a sound to add it here.")
                    .font(Theme.Typography.caption).foregroundStyle(Theme.Colors.textSecondary)
            }
            LazyVGrid(columns: columns, spacing: Theme.Spacing.m) {
                ForEach(sounds) { SoundTile(sound: $0) }
            }
        }
    }

    private func chip(_ title: LocalizedStringKey, _ value: Filter) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : Motion.snappyControl) { filter = value }
        } label: {
            Text(title)
                .font(Theme.Typography.bodyStrong)
                .foregroundStyle(filter == value ? Theme.Colors.onAccent : Theme.Colors.textSecondary)
                .padding(.horizontal, Theme.Spacing.m)
                .frame(minHeight: Theme.Size.tap)
                .background {
                    Capsule().fill(Theme.Colors.surface)
                    if filter == value {
                        Capsule().fill(Theme.Colors.accent).matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
        }
        .buttonStyle(.press)
        .accessibilityAddTraits(filter == value ? .isSelected : [])
    }

    private var toggles: some View {
        @Bindable var app = app
        return VStack(spacing: Theme.Spacing.m) {
            Toggle(isOn: $app.earBalanced) {
                label("Ear-Balanced", "Shapes sound to your beep check", "ear.badge.waveform")
            }
            .disabled(app.profile?.leftThresholds.isEmpty ?? true)
            Toggle(isOn: $app.playUnderOthers) {
                label("Play Under Other Apps", "A quiet bed while you work", "square.stack")
            }
        }
        .card()
    }

    private func label(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(title).font(Theme.Typography.bodyStrong).foregroundStyle(Theme.Colors.textPrimary)
                Text(detail).font(Theme.Typography.caption).foregroundStyle(Theme.Colors.textSecondary)
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.Colors.accent)
        }
    }
}

struct PlayerCard: View {
    @Environment(AppModel.self) private var app

    private var status: LocalizedStringKey {
        if app.isPreparingMusic { return "Shaping your sound" }
        return app.isPlaying ? "Playing" : app.sound.category.titleKey
    }

    var body: some View {
        @Bindable var app = app
        VStack(spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.m) {
                SoundArtwork(sound: app.sound)
                    .frame(width: Theme.Size.play, height: Theme.Size.play)
                    .overlay {
                        if app.isPreparingMusic {
                            ZStack {
                                Theme.Colors.surfaceRaised
                                MarkLoader().padding(Theme.Spacing.xs)
                            }
                            .transition(Motion.fastCrossfade)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .animation(Motion.fadeIn, value: app.isPreparingMusic)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(app.sound.localizedTitle).font(Theme.Typography.title).lineLimit(2)
                    Text(status)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    Task { await app.togglePlay() }
                } label: {
                    Image(systemName: app.isPlaying ? "pause.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                        .font(Theme.Typography.title)
                        .foregroundStyle(Theme.Colors.onAccent)
                        .frame(width: Theme.Size.play, height: Theme.Size.play)
                        .background(Theme.Colors.accent, in: Circle())
                }
                .buttonStyle(.press)
                .accessibilityLabel(app.isPlaying ? "Pause" : "Play")
            }
            VStack(spacing: Theme.Spacing.xxs) {
                Slider(value: $app.balance) { Text("Balance") }
                HStack {
                    Text("Quiet Background")
                    Spacer()
                    Text("Blends Right In")
                }
                .font(Theme.Typography.micro)
                .foregroundStyle(Theme.Colors.textTertiary)
                .accessibilityHidden(true)
            }
            ForEach(app.layers) { layer in
                let sound = SoundCatalog.sound(layer.id)
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: sound.symbol).frame(width: Theme.Spacing.l)
                    Text(sound.localizedTitle).font(Theme.Typography.caption).frame(width: 110, alignment: .leading)
                    Slider(value: Binding(get: { Double(layer.level) },
                                          set: { app.setLayerLevel(layer.id, Float($0)) }), in: 0.1...1) {
                        Text("\(sound.localizedTitle) level")
                    }
                    Button("Remove \(sound.localizedTitle)", systemImage: "xmark.circle.fill") { app.toggleLayer(sound) }
                        .labelStyle(.iconOnly)
                        .frame(width: Theme.Size.tap, height: Theme.Size.tap)
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
            if let message = app.message {
                Text(message).font(Theme.Typography.caption).foregroundStyle(Theme.Colors.caution)
            }
        }
        .foregroundStyle(Theme.Colors.textPrimary)
        .card()
        .animation(Motion.calmLayout, value: app.layers)
    }
}

struct SoundTile: View {
    @Environment(AppModel.self) private var app
    let sound: Sound

    private var selected: Bool { app.soundID == sound.id }
    private var mixed: Bool { app.layers.contains { $0.id == sound.id } }

    var body: some View {
        Button {
            Task { await app.select(sound) }
        } label: {
            VStack(spacing: Theme.Spacing.xs) {
                SoundArtwork(sound: sound)
                    .frame(height: Theme.Size.thumbnail)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(selected ? Theme.Colors.accent : Theme.Colors.stroke,
                                      lineWidth: selected ? Theme.Size.waveLine : Theme.Size.hairline))
                    .overlay(alignment: .topTrailing) { badge }
                Text(sound.localizedTitle)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(selected ? Theme.Colors.accent : Theme.Colors.textPrimary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.center)
            }
        }
        .buttonStyle(.press)
        .contextMenu {
            Button(app.favorites.contains(sound.id) ? "Remove from Favourites" : "Add to Favourites",
                   systemImage: "heart") { app.toggleFavorite(sound.id) }
            if case .scape = sound.source, sound.id != app.soundID {
                Button(mixed ? "Remove from mix" : "Add to mix", systemImage: "plus.circle") { app.toggleLayer(sound) }
            }
        }
        .accessibilityLabel(sound.localizedTitle + (app.isLocked(sound) ? ", Pro" : ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var badge: some View {
        let symbol = app.isLocked(sound) ? "lock.fill" : mixed ? "plus" : app.favorites.contains(sound.id) ? "heart.fill" : nil
        if let symbol {
            Image(systemName: symbol)
                .font(Theme.Typography.micro)
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(Theme.Spacing.xs)
                .background(Theme.Colors.scrim, in: Circle())
                .padding(Theme.Spacing.xxs)
        }
    }
}
