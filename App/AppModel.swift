import ActivityKit
import Foundation
import Observation
import SwiftUI
import TystAudio
import TystCore
import TystHealth
import TystStore
import WidgetKit

enum AppTab: Hashable { case sounds, tools, settings }

enum AppSheet: Identifiable, Equatable {
    case paywall(String)
    case cutout
    case quietReset
    case night
    case match(CalibrationMode)

    var id: String {
        switch self {
        case .paywall(let sound): "paywall-\(sound)"
        case .cutout: "cutout"
        case .quietReset: "quietReset"
        case .night: "night"
        case .match: "match"
        }
    }
}

@MainActor @Observable
final class AppModel {
    let audio = AudioEngineController()
    let store = ProStore()
    private let profileStore = ProfileStore(directory: URL.applicationSupportDirectory)
    private let defaults = UserDefaults.standard

    var tab = AppTab.sounds
    var sheet: AppSheet?
    var showsReviewReminder = false

    private(set) var profile: EarProfile?
    var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: "hasOnboarded") } }
    var soundID: String { didSet { defaults.set(soundID, forKey: "soundID") } }
    var balance: Double { didSet { defaults.set(balance, forKey: "balance"); applyLevel() } }
    var earBalanced: Bool { didSet { defaults.set(earBalanced, forKey: "earBalanced"); applyProfile() } }
    var playUnderOthers: Bool { didSet { defaults.set(playUnderOthers, forKey: "playUnderOthers"); applyMixing() } }
    var favorites: Set<String> { didSet { defaults.set(Array(favorites), forKey: "favorites") } }
    var nightFadeMinutes: Int { didSet { defaults.set(nightFadeMinutes, forKey: "nightFadeMinutes") } }
    private(set) var layers: [MixLayer] = []

    private(set) var isPlaying = false
    private(set) var isPreparingMusic = false
    private(set) var spectrum: [Float] = []
    private(set) var probeFrequency: Double?
    private(set) var route = OutputRoute(name: "iPhone", isHeadphones: false, isAirPods: false)
    private(set) var volume: Float = VolumeGuard.reference
    /// Counts headphone removals so calibration screens can react.
    private(set) var disconnects = 0
    private(set) var previewRemaining = 0
    var message: String?

    private var started = false
    private var previewTask: Task<Void, Never>?
    private var listeningTask: Task<Void, Never>?
    private var activity: Activity<NowPlayingAttributes>?

    init() {
        let defaults = UserDefaults.standard
        hasOnboarded = defaults.bool(forKey: "hasOnboarded")
        soundID = defaults.string(forKey: "soundID") ?? SoundCatalog.defaultID
        balance = defaults.object(forKey: "balance") as? Double ?? 0.7
        earBalanced = defaults.bool(forKey: "earBalanced")
        playUnderOthers = defaults.bool(forKey: "playUnderOthers")
        favorites = Set(defaults.stringArray(forKey: "favorites") ?? [])
        nightFadeMinutes = defaults.object(forKey: "nightFadeMinutes") as? Int ?? 30
        profile = profileStore.load()
        #if DEBUG
        DemoMode.apply(to: self)
        #endif
    }

    var sound: Sound { SoundCatalog.sound(soundID) }
    var isPro: Bool { store.isPro }
    func isLocked(_ sound: Sound) -> Bool { !sound.isFree && !isPro }
    var matchLevel: Double { profile?.matchLevel ?? -35 }

    // MARK: lifecycle

    func start() async {
        guard !started else { return }
        started = true
        store.start()
        let events = audio.events
        Task { [weak self] in
            for await event in events { self?.handle(event) }
        }
        await audio.setUserFiles(MusicFolder.files())
        await refreshRoute()
        volume = await audio.outputVolume
    }

    func refreshRoute() async { route = await audio.outputRoute() }

    private func handle(_ event: AudioEvent) {
        switch event {
        case .headphonesRemoved:
            disconnects += 1
            pauseImmediately()
            Task { await refreshRoute() }
        case .routeChanged:
            Task { await refreshRoute() }
        case .interruptionBegan:
            pauseImmediately()
        case .interruptionEnded(let shouldResume):
            if shouldResume, sheet == nil || sheet == .night { Task { await setPlaying(true) } }
        case .mediaReset:
            pauseImmediately()
        case .volume(let value):
            volume = value
        case .spectrum(let bins):
            spectrum = bins
        case .musicPreparing(let preparing):
            isPreparingMusic = preparing
        case .probe(let frequency):
            probeFrequency = frequency
        case .sleepFadeFinished:
            playingChanged(false)
        }
    }

    // MARK: playback

    func togglePlay() async { await setPlaying(!isPlaying) }

    func setPlaying(_ playing: Bool) async {
        cancelPreview()
        if playing {
            if isLocked(sound) { soundID = SoundCatalog.defaultID }
            await startSound(sound)
        } else {
            await audio.stop()
            playingChanged(false)
        }
    }

    func select(_ sound: Sound) async {
        if isLocked(sound) {
            sheet = .paywall(sound.id)
            return
        }
        cancelPreview()
        soundID = sound.id
        layers.removeAll { $0.id == sound.id }
        await startSound(sound)
    }

    private func startSound(_ sound: Sound) async {
        do {
            try await audio.setMixWithOthers(playUnderOthers)
            await audio.apply(profile: profile, earBalanced: earBalanced)
            await audio.setLevel(balance: balance, matchLevel: matchLevel)
            try await audio.play(sound, layers: layers)
            message = nil
            playingChanged(true)
        } catch AudioError.noFiles {
            message = "Add a song in Sounds to play My Music."
        } catch {
            message = "Sound could not start. Try again."
        }
    }

    func pauseImmediately() {
        previewTask?.cancel()
        previewRemaining = 0
        Task { await audio.halt() }
        playingChanged(false)
    }

    private func playingChanged(_ playing: Bool) {
        isPlaying = playing
        NowPlaying(isPlaying: playing, title: sound.title, symbol: sound.symbol).save()
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
        updateActivity()
        listeningTask?.cancel()
        if playing {
            // Ten unbroken minutes of listening counts as a good moment.
            listeningTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(600))
                guard !Task.isCancelled else { return }
                self?.recordGoodMoment()
            }
        }
    }

    private func updateActivity() {
        let content = ActivityContent(
            state: NowPlayingAttributes.ContentState(title: sound.title, symbol: sound.symbol), staleDate: nil)
        if isPlaying {
            if let activity {
                Task { await activity.update(content) }
            } else if ActivityAuthorizationInfo().areActivitiesEnabled {
                activity = try? Activity.request(attributes: NowPlayingAttributes(), content: content)
            }
        } else if let activity {
            self.activity = nil
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private func applyLevel() {
        Task { await audio.setLevel(balance: balance, matchLevel: matchLevel) }
    }

    func applyProfile() {
        Task { await audio.apply(profile: profile, earBalanced: earBalanced) }
    }

    private func applyMixing() {
        Task { try? await audio.setMixWithOthers(playUnderOthers) }
    }

    // MARK: mix

    func toggleLayer(_ sound: Sound) {
        if isLocked(sound) { sheet = .paywall(sound.id); return }
        if let index = layers.firstIndex(where: { $0.id == sound.id }) {
            layers.remove(at: index)
        } else if case .scape = sound.source, sound.id != soundID {
            if layers.count == 2 { layers.removeFirst() }
            layers.append(MixLayer(id: sound.id))
        }
        Task { await audio.setLayers(layers) }
    }

    func setLayerLevel(_ id: String, _ level: Float) {
        guard let index = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[index].level = level
        Task { await audio.setLayers(layers) }
    }

    func toggleFavorite(_ id: String) {
        if favorites.remove(id) == nil { favorites.insert(id) }
    }

    // MARK: paywall preview

    /// Twenty seconds of a Pro sound, shaped to the listener's own note.
    func preview(_ sound: Sound) async {
        previewTask?.cancel()
        let resume = isPlaying ? self.sound : nil
        var target = sound
        if case .userFile = sound.source { target = SoundCatalog.sound("piano") }
        await startSound(target)
        previewRemaining = 20
        previewTask = Task { [weak self] in
            while let self, self.previewRemaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                self.previewRemaining -= 1
            }
            guard let self else { return }
            if let resume, !self.isPro { await self.startSound(resume) } else { await self.setPlaying(false) }
        }
    }

    func endPreview() async {
        guard previewRemaining > 0 else { return }
        previewTask?.cancel()
        previewRemaining = 0
        await audio.stop()
        playingChanged(false)
    }

    private func cancelPreview() {
        previewTask?.cancel()
        previewRemaining = 0
    }

    // MARK: profile

    func save(_ profile: EarProfile) {
        self.profile = profile
        do { try profileStore.save(profile) } catch { message = "Your sound match could not be saved." }
        applyProfile()
    }

    func forgetProfile() {
        profileStore.erase()
        profile = nil
        applyProfile()
    }

    #if DEBUG
    func useDemoProfile(_ profile: EarProfile) { self.profile = profile }
    #endif

    // MARK: review reminder

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var reviewState: ReviewState {
        get {
            defaults.data(forKey: "review").flatMap { try? JSONDecoder().decode(ReviewState.self, from: $0) }
                ?? ReviewState()
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "review") }
    }

    /// Called after a finished reset or a long listen. Never during onboarding,
    /// calibration or on a paywall.
    func recordGoodMoment() {
        var state = reviewState
        let due = state.recordGoodMoment(version: version)
        reviewState = state
        if due, hasOnboarded, sheet == nil || sheet == .quietReset {
            showsReviewReminder = true
        }
    }

    func reviewReminderShown() {
        var state = reviewState
        state.markAsked(version: version)
        reviewState = state
    }

    func reviewAccepted() {
        var state = reviewState
        state.hasReviewed = true
        reviewState = state
    }

    // MARK: deep links (used by App Store events and product pages)

    func open(_ url: URL) {
        guard url.scheme == "tyst", hasOnboarded else { return }
        switch url.host() {
        case "match": sheet = .match(.full)
        case "cutout": sheet = .cutout
        case "reset": sheet = .quietReset
        case "night": sheet = .night
        case "play":
            Task { await select(SoundCatalog.sound(url.lastPathComponent)) }
        default: tab = .sounds
        }
    }
}
