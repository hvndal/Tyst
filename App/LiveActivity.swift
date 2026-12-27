import ActivityKit

/// `Activity` values are looked up where they are used, so they never cross
/// between actors.
enum LiveActivity {
    static func show(title: String, symbol: String) async {
        let content = ActivityContent(
            state: NowPlayingAttributes.ContentState(title: title, symbol: symbol), staleDate: nil)
        if let activity = Activity<NowPlayingAttributes>.activities.first {
            await activity.update(content)
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            _ = try? Activity.request(attributes: NowPlayingAttributes(), content: content)
        }
    }

    static func end() async {
        for activity in Activity<NowPlayingAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
