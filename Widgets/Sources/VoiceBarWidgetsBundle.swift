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
            HStack(spacing: 12) {
                PhaseIcon(phase: context.state.phase, isStale: context.isStale)
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.isStale ? "Sesja wygasła" : context.state.phase.title)
                        .font(.headline)
                    if !context.isStale {
                        PhaseDetail(state: context.state)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.6))
            .widgetURL(openAppURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PhaseIcon(phase: context.state.phase, isStale: context.isStale)
                        .font(.title2)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.isStale ? "Sesja wygasła" : context.state.phase.title)
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !context.isStale {
                        PhaseDetail(state: context.state)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                PhaseIcon(phase: context.state.phase, isStale: context.isStale)
            } compactTrailing: {
                if !context.isStale {
                    CompactTimer(state: context.state)
                }
            } minimal: {
                PhaseIcon(phase: context.state.phase, isStale: context.isStale)
            }
            .widgetURL(openAppURL)
        }
    }

    private var openAppURL: URL? {
        guard let scheme = Bundle.main.object(forInfoDictionaryKey: "VBURLScheme") as? String,
              !scheme.isEmpty else { return nil }
        return URL(string: "\(scheme)://open")
    }
}

private struct PhaseIcon: View {
    let phase: VoiceBarActivityAttributes.Phase
    let isStale: Bool

    var body: some View {
        Image(systemName: isStale ? "mic.slash" : phase.symbol)
            .foregroundStyle(isStale ? .gray : phase == .recording ? .red : phase == .error ? .orange : .accentColor)
    }
}

private struct PhaseDetail: View {
    let state: VoiceBarActivityAttributes.ContentState

    var body: some View {
        switch state.phase {
        case .recording:
            if let start = state.recordingStartedAt {
                Text(timerInterval: start...Date.distantFuture, countsDown: false)
            }
        case .transcribing:
            Text("Zamieniam mowę na tekst…")
        case .ready, .error:
            if let deadline = state.idleDeadline, deadline > .now {
                HStack(spacing: 4) {
                    Text("Sesja wygaśnie za")
                    Text(timerInterval: Date.now...deadline, countsDown: true)
                        .monospacedDigit()
                }
            }
        }
    }
}

private struct CompactTimer: View {
    let state: VoiceBarActivityAttributes.ContentState

    var body: some View {
        switch state.phase {
        case .recording:
            if let start = state.recordingStartedAt {
                Text(timerInterval: start...Date.distantFuture, countsDown: false)
                    .monospacedDigit()
                    .frame(maxWidth: 44)
            }
        case .ready:
            if let deadline = state.idleDeadline, deadline > .now {
                Text(timerInterval: Date.now...deadline, countsDown: true)
                    .monospacedDigit()
                    .frame(maxWidth: 44)
            }
        case .transcribing, .error:
            EmptyView()
        }
    }
}
