import Foundation

public struct LiveActivityPresentation: Equatable, Sendable {
    public static let defaultRecordingStaleInterval: TimeInterval = 10 * 60 + 30
    public static let defaultTranscribingStaleInterval: TimeInterval = 2 * 60

    public let phase: SessionPhase
    public let idleDeadline: Date?
    public let recordingStartedAt: Date?
    public let staleDate: Date?

    public init(
        phase: SessionPhase,
        idleDeadline: Date? = nil,
        recordingStartedAt: Date? = nil,
        staleDate: Date? = nil
    ) {
        self.phase = phase
        self.idleDeadline = idleDeadline
        self.recordingStartedAt = recordingStartedAt
        self.staleDate = staleDate
    }

    public static func make(
        for snapshot: SessionSnapshot,
        recordingStaleInterval: TimeInterval = defaultRecordingStaleInterval,
        transcribingStaleInterval: TimeInterval = defaultTranscribingStaleInterval
    ) -> LiveActivityPresentation? {
        switch snapshot.phase {
        case .inactive:
            return nil
        case .ready, .error:
            return LiveActivityPresentation(
                phase: snapshot.phase,
                idleDeadline: snapshot.idleDeadline,
                recordingStartedAt: nil,
                staleDate: snapshot.idleDeadline
            )
        case .recording:
            let startedAt = snapshot.recordingStartedAt ?? snapshot.updatedAt
            return LiveActivityPresentation(
                phase: .recording,
                idleDeadline: nil,
                recordingStartedAt: snapshot.recordingStartedAt,
                staleDate: startedAt.addingTimeInterval(recordingStaleInterval)
            )
        case .transcribing:
            return LiveActivityPresentation(
                phase: .transcribing,
                idleDeadline: nil,
                recordingStartedAt: nil,
                staleDate: snapshot.updatedAt.addingTimeInterval(transcribingStaleInterval)
            )
        }
    }
}

@MainActor
public protocol LiveActivityBackend: AnyObject {
    var areActivitiesEnabled: Bool { get }
    func activeActivityIDs() -> [String]
    func request(content: LiveActivityPresentation) throws -> String
    func update(id: String, content: LiveActivityPresentation) async
    func end(id: String) async
}

@MainActor
public final class LiveActivityCoordinator {
    private enum DesiredState: Equatable {
        case ended
        case active(LiveActivityPresentation)
    }

    private let backend: any LiveActivityBackend
    private let recordingStaleInterval: TimeInterval
    private let transcribingStaleInterval: TimeInterval
    private var desired: DesiredState = .ended
    private var appliedActivityID: String?
    private var appliedPresentation: LiveActivityPresentation?
    private var drainTask: Task<Void, Never>?
    private var needsReconcile = false

    public init(
        backend: any LiveActivityBackend,
        recordingStaleInterval: TimeInterval = LiveActivityPresentation.defaultRecordingStaleInterval,
        transcribingStaleInterval: TimeInterval = LiveActivityPresentation.defaultTranscribingStaleInterval
    ) {
        self.backend = backend
        self.recordingStaleInterval = recordingStaleInterval
        self.transcribingStaleInterval = transcribingStaleInterval
    }

    public func update(with snapshot: SessionSnapshot) {
        if let presentation = LiveActivityPresentation.make(
            for: snapshot,
            recordingStaleInterval: recordingStaleInterval,
            transcribingStaleInterval: transcribingStaleInterval
        ) {
            desired = .active(presentation)
        } else {
            desired = .ended
        }
        scheduleReconcile()
    }

    public func end() {
        desired = .ended
        scheduleReconcile()
    }

    public func endOrphanedActivities() {
        scheduleReconcile()
    }

    public func waitUntilIdle() async {
        while let task = drainTask {
            await task.value
        }
    }

    private func scheduleReconcile() {
        needsReconcile = true
        guard drainTask == nil else { return }
        drainTask = Task { @MainActor [weak self] in
            await self?.reconcileLoop()
        }
    }

    private func reconcileLoop() async {
        defer { drainTask = nil }
        while needsReconcile {
            needsReconcile = false
            switch desired {
            case .ended:
                await endAllActive()
            case .active(let presentation):
                await applyActive(presentation)
            }
        }
    }

    private func endAllActive() async {
        let ids = backend.activeActivityIDs()
        appliedActivityID = nil
        appliedPresentation = nil
        for id in ids {
            await backend.end(id: id)
        }
    }

    private func applyActive(_ presentation: LiveActivityPresentation) async {
        let activeIDs = backend.activeActivityIDs()
        if let primaryID = pickPrimaryID(from: activeIDs) {
            for extraID in activeIDs where extraID != primaryID {
                await backend.end(id: extraID)
            }
            if desired != .active(presentation) {
                needsReconcile = true
                return
            }
            if appliedActivityID == primaryID && appliedPresentation == presentation {
                return
            }
            await backend.update(id: primaryID, content: presentation)
            appliedActivityID = primaryID
            appliedPresentation = presentation
            return
        }

        appliedActivityID = nil
        appliedPresentation = nil
        guard backend.areActivitiesEnabled else { return }
        do {
            let id = try backend.request(content: presentation)
            appliedActivityID = id
            appliedPresentation = presentation
        } catch {
            return
        }
    }

    private func pickPrimaryID(from activeIDs: [String]) -> String? {
        if let current = appliedActivityID, activeIDs.contains(current) {
            return current
        }
        return activeIDs.first
    }
}
