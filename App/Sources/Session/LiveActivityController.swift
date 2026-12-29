import ActivityKit
import Foundation
import os
import VoiceBarKit

@MainActor
final class LiveActivityController {
    private let coordinator = LiveActivityCoordinator(backend: ActivityKitBackend())

    func update(with snapshot: SessionSnapshot) {
        coordinator.update(with: snapshot)
    }

    func end() {
        coordinator.end()
    }

    func endOrphanedActivities() {
        coordinator.endOrphanedActivities()
    }
}

@MainActor
private final class ActivityKitBackend: LiveActivityBackend {
    nonisolated private static let logger = Logger(subsystem: AppIdentity.appBundleID, category: "live-activity")

    var areActivitiesEnabled: Bool {
        let enabled = ActivityAuthorizationInfo().areActivitiesEnabled
        if !enabled {
            Self.logger.notice("Live Activities are disabled for this app")
        }
        return enabled
    }

    func activeActivityIDs() -> [String] {
        Activity<VoiceBarActivityAttributes>.activities
            .filter {
                switch $0.activityState {
                case .ended, .dismissed: false
                default: true
                }
            }
            .map(\.id)
    }

    func request(content: LiveActivityPresentation) throws -> String {
        do {
            let activity = try Activity.request(
                attributes: VoiceBarActivityAttributes(),
                content: Self.activityContent(for: content),
                pushType: nil
            )
            return activity.id
        } catch {
            Self.logger.error("Requesting Live Activity failed: \(String(describing: error), privacy: .public)")
            throw error
        }
    }

    func update(id: String, content: LiveActivityPresentation) async {
        let activityContent = Self.activityContent(for: content)
        await Self.updateActivity(id: id, content: activityContent)
    }

    func end(id: String) async {
        await Self.endActivity(id: id)
    }

    private static func activityContent(
        for presentation: LiveActivityPresentation
    ) -> ActivityContent<VoiceBarActivityAttributes.ContentState> {
        let phase: VoiceBarActivityAttributes.Phase = switch presentation.phase {
        case .ready, .inactive: .ready
        case .recording: .recording
        case .transcribing: .transcribing
        case .error: .error
        }
        let state = VoiceBarActivityAttributes.ContentState(
            phase: phase,
            idleDeadline: presentation.idleDeadline,
            recordingStartedAt: presentation.recordingStartedAt
        )
        return ActivityContent(state: state, staleDate: presentation.staleDate)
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
}
