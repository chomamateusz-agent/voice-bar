import ActivityKit
import Foundation
import VoiceBarKit

@MainActor
final class LiveActivityController {
    private var activity: Activity<VoiceBarActivityAttributes>?
    private var lastState: VoiceBarActivityAttributes.ContentState?

    func update(with snapshot: SessionSnapshot) {
        guard let state = Self.contentState(for: snapshot) else {
            end()
            return
        }
        guard state != lastState else { return }
        lastState = state
        let content = ActivityContent(state: state, staleDate: state.idleDeadline)

        if let activity, activity.activityState == .active {
            Task { await Self.updateActivity(id: activity.id, content: content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activity = try? Activity.request(attributes: VoiceBarActivityAttributes(), content: content, pushType: nil)
    }

    func end() {
        lastState = nil
        guard let activity else { return }
        self.activity = nil
        Task { await Self.endActivity(id: activity.id) }
    }

    func endOrphanedActivities() {
        for orphan in Activity<VoiceBarActivityAttributes>.activities where orphan.id != activity?.id {
            Task { await Self.endActivity(id: orphan.id) }
        }
    }

    nonisolated private static func updateActivity(
        id: String,
        content: ActivityContent<VoiceBarActivityAttributes.ContentState>
    ) async {
        guard let activity = Activity<VoiceBarActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.update(content)
    }

    nonisolated private static func endActivity(id: String) async {
        guard let activity = Activity<VoiceBarActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
    }

    static func contentState(for snapshot: SessionSnapshot) -> VoiceBarActivityAttributes.ContentState? {
        let phase: VoiceBarActivityAttributes.Phase
        switch snapshot.phase {
        case .inactive: return nil
        case .ready: phase = .ready
        case .recording: phase = .recording
        case .transcribing: phase = .transcribing
        case .error: phase = .error
        }
        return .init(phase: phase, idleDeadline: snapshot.idleDeadline, recordingStartedAt: snapshot.recordingStartedAt)
    }
}
