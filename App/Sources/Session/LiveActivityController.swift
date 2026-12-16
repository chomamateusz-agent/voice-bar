import ActivityKit
import Foundation
import os
import VoiceBarKit

@MainActor
final class LiveActivityController {
    nonisolated private static let logger = Logger(subsystem: AppIdentity.appBundleID, category: "live-activity")
    private var activity: Activity<VoiceBarActivityAttributes>?
    private var lastState: VoiceBarActivityAttributes.ContentState?

    func update(with snapshot: SessionSnapshot) {
        guard let state = Self.contentState(for: snapshot) else {
            end()
            return
        }
        let content = ActivityContent(state: state, staleDate: state.idleDeadline)

        if let activity, activity.activityState == .active {
            guard state != lastState else { return }
            lastState = state
            Task { await Self.updateActivity(id: activity.id, content: content) }
            return
        }
        activity = nil
        lastState = nil
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            Self.logger.notice("Live Activities are disabled for this app")
            return
        }
        do {
            activity = try Activity.request(attributes: VoiceBarActivityAttributes(), content: content, pushType: nil)
            lastState = state
        } catch {
            Self.logger.error("Requesting Live Activity failed: \(String(describing: error), privacy: .public)")
        }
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
