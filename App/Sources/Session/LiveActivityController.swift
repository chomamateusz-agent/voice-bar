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
            Task { await activity.update(content) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activity = try? Activity.request(attributes: VoiceBarActivityAttributes(), content: content, pushType: nil)
    }

    func end() {
        lastState = nil
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    func endOrphanedActivities() {
        for orphan in Activity<VoiceBarActivityAttributes>.activities where orphan.id != activity?.id {
            Task { await orphan.end(nil, dismissalPolicy: .immediate) }
        }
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
