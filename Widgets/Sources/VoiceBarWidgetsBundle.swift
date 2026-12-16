import ActivityKit
import SwiftUI
import WidgetKit

@main
struct VoiceBarWidgetsBundle: WidgetBundle {
    var body: some Widget {
        VoiceBarLiveActivity()
    }
}

struct VoiceBarLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VoiceBarActivityAttributes.self) { context in
            Text(context.state.phase)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.phase)
                }
            } compactLeading: {
                Image(systemName: "mic.fill")
            } compactTrailing: {
                Text(context.state.phase)
            } minimal: {
                Image(systemName: "mic.fill")
            }
        }
    }
}
