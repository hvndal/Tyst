import ActivityKit
import AppIntents
import SwiftUI
import TystDesign
import WidgetKit

@main
struct TystWidgetBundle: WidgetBundle {
    var body: some Widget {
        NowPlayingWidget()
        PlayControl()
        PlayingLiveActivity()
    }
}

struct NowPlayingEntry: TimelineEntry {
    let date: Date
    let state: NowPlaying
}

struct NowPlayingProvider: TimelineProvider {
    func placeholder(in context: Context) -> NowPlayingEntry { .init(date: .now, state: NowPlaying()) }
    func getSnapshot(in context: Context, completion: @escaping (NowPlayingEntry) -> Void) {
        completion(.init(date: .now, state: NowPlaying.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<NowPlayingEntry>) -> Void) {
        completion(Timeline(entries: [.init(date: .now, state: NowPlaying.load())], policy: .never))
    }
}

struct NowPlayingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TystNowPlaying", provider: NowPlayingProvider()) { entry in
            NowPlayingWidgetView(state: entry.state)
        }
        .configurationDisplayName("Play Tyst")
        .description("Start or stop your sound.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct NowPlayingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let state: NowPlaying

    var body: some View {
        let button = Button(intent: SetTystPlayingIntent(playing: !state.isPlaying)) {
            Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                .font(Theme.Typography.title)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityLabel(state.isPlaying ? "Stop Tyst" : "Play Tyst")

        if family == .accessoryCircular {
            button.buttonStyle(.plain)
                .containerBackground(.clear, for: .widget)
        } else {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Label(LocalizedStringKey(state.title), systemImage: state.symbol)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                button
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.Colors.onAccent)
                    .background(Theme.Colors.accent, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
            }
            .containerBackground(Theme.Colors.background, for: .widget)
        }
    }
}

struct PlayControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "TystPlayControl", provider: Provider()) { playing in
            ControlWidgetToggle("Play Tyst", isOn: playing, action: SetTystPlayingIntent()) { isOn in
                Label(isOn ? "Playing" : "Off", systemImage: isOn ? "waveform" : "play.fill")
            }
        }
        .displayName("Play Tyst")
        .description("Start or stop your sound.")
    }

    struct Provider: ControlValueProvider {
        var previewValue: Bool { false }
        func currentValue() async throws -> Bool { NowPlaying.load().isPlaying }
    }
}

struct PlayingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NowPlayingAttributes.self) { context in
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: context.state.symbol).font(Theme.Typography.title)
                    .foregroundStyle(Theme.Colors.accent)
                Text(LocalizedStringKey(context.state.title)).font(Theme.Typography.heading)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                stopButton
            }
            .padding(Theme.Spacing.m)
            .activityBackgroundTint(Theme.Colors.background)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: context.state.symbol) }
                DynamicIslandExpandedRegion(.center) { Text(LocalizedStringKey(context.state.title)) }
                DynamicIslandExpandedRegion(.trailing) { stopButton }
            } compactLeading: {
                Image(systemName: "waveform").foregroundStyle(Theme.Colors.accent)
            } compactTrailing: {
                Image(systemName: context.state.symbol)
            } minimal: {
                Image(systemName: "waveform").foregroundStyle(Theme.Colors.accent)
            }
        }
    }

    private var stopButton: some View {
        Button(intent: StopTystIntent()) {
            Image(systemName: "stop.fill").frame(width: Theme.Size.tap, height: Theme.Size.tap)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.Colors.textPrimary)
        .accessibilityLabel("Stop Tyst")
    }
}
