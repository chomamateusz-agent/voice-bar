import Foundation
import Testing
@testable import VoiceBarKit

@MainActor
private final class MockLiveActivityBackend: LiveActivityBackend {
    enum Event: Equatable {
        case request(id: String, phase: SessionPhase)
        case update(id: String, phase: SessionPhase)
        case end(id: String)
    }

    var areActivitiesEnabled = true
    var active: [String]
    var presentations: [String: LiveActivityPresentation] = [:]
    var events: [Event] = []
    var activeOperations = 0
    var maxConcurrentOperations = 0
    private var nextID = 1
    private var updateGate: CheckedContinuation<Void, Never>?
    private var endGate: CheckedContinuation<Void, Never>?
    var pauseNextUpdate = false
    var pauseNextEnd = false
    private var pausedUpdateReady: CheckedContinuation<Void, Never>?
    private var pausedEndReady: CheckedContinuation<Void, Never>?

    init(initialActiveIDs: [String] = []) {
        self.active = initialActiveIDs
    }

    func activeActivityIDs() -> [String] { active }

    func request(content: LiveActivityPresentation) throws -> String {
        let id = "activity-\(nextID)"
        nextID += 1
        active.append(id)
        presentations[id] = content
        events.append(.request(id: id, phase: content.phase))
        return id
    }

    func update(id: String, content: LiveActivityPresentation) async {
        activeOperations += 1
        maxConcurrentOperations = max(maxConcurrentOperations, activeOperations)
        defer { activeOperations -= 1 }
        if pauseNextUpdate {
            pauseNextUpdate = false
            await withCheckedContinuation { continuation in
                updateGate = continuation
                pausedUpdateReady?.resume()
                pausedUpdateReady = nil
            }
        }
        presentations[id] = content
        events.append(.update(id: id, phase: content.phase))
    }

    func end(id: String) async {
        activeOperations += 1
        maxConcurrentOperations = max(maxConcurrentOperations, activeOperations)
        defer { activeOperations -= 1 }
        if pauseNextEnd {
            pauseNextEnd = false
            await withCheckedContinuation { continuation in
                endGate = continuation
                pausedEndReady?.resume()
                pausedEndReady = nil
            }
        }
        active.removeAll { $0 == id }
        presentations.removeValue(forKey: id)
        events.append(.end(id: id))
    }

    func waitForPausedUpdate() async {
        if updateGate != nil { return }
        await withCheckedContinuation { pausedUpdateReady = $0 }
    }

    func resumePausedUpdate() {
        updateGate?.resume()
        updateGate = nil
    }

    func waitForPausedEnd() async {
        if endGate != nil { return }
        await withCheckedContinuation { pausedEndReady = $0 }
    }

    func resumePausedEnd() {
        endGate?.resume()
        endGate = nil
    }
}

@Suite @MainActor struct LiveActivityManagerTests {
    let t0 = Date(timeIntervalSince1970: 5_000)

    @Test func recordingAndTranscribingSnapshotsAlwaysProvideStaleDates() throws {
        let deadline = t0.addingTimeInterval(300)
        let ready = try #require(LiveActivityPresentation.make(
            for: SessionSnapshot(phase: .ready, idleDeadline: deadline, updatedAt: t0)
        ))
        #expect(ready.staleDate == deadline)

        let error = try #require(LiveActivityPresentation.make(
            for: SessionSnapshot(phase: .error, idleDeadline: deadline, errorMessage: "Błąd", updatedAt: t0)
        ))
        #expect(error.staleDate == deadline)

        let recording = try #require(LiveActivityPresentation.make(
            for: SessionSnapshot(phase: .recording, requestID: UUID(), recordingStartedAt: t0, updatedAt: t0)
        ))
        #expect(recording.staleDate == t0.addingTimeInterval(LiveActivityPresentation.defaultRecordingStaleInterval))

        let transcribing = try #require(LiveActivityPresentation.make(
            for: SessionSnapshot(phase: .transcribing, requestID: UUID(), updatedAt: t0.addingTimeInterval(12))
        ))
        #expect(transcribing.staleDate == t0.addingTimeInterval(12 + LiveActivityPresentation.defaultTranscribingStaleInterval))

        #expect(LiveActivityPresentation.make(for: .inactive(at: t0)) == nil)
    }

    @Test func updatesAreSerializedAndNeverArriveOutOfOrder() async {
        let backend = MockLiveActivityBackend()
        let coordinator = LiveActivityCoordinator(backend: backend)

        coordinator.update(with: SessionSnapshot(phase: .ready, idleDeadline: t0.addingTimeInterval(300), updatedAt: t0))
        await coordinator.waitUntilIdle()
        #expect(backend.active == ["activity-1"])

        backend.pauseNextUpdate = true
        coordinator.update(with: SessionSnapshot(phase: .recording, requestID: UUID(), recordingStartedAt: t0, updatedAt: t0))
        await backend.waitForPausedUpdate()

        coordinator.update(with: SessionSnapshot(phase: .transcribing, requestID: UUID(), updatedAt: t0.addingTimeInterval(5)))
        let finalDeadline = t0.addingTimeInterval(310)
        coordinator.update(with: SessionSnapshot(phase: .ready, idleDeadline: finalDeadline, updatedAt: t0.addingTimeInterval(10)))

        backend.resumePausedUpdate()
        await coordinator.waitUntilIdle()

        #expect(backend.maxConcurrentOperations == 1)
        #expect(backend.active == ["activity-1"])
        #expect(backend.presentations["activity-1"]?.phase == .ready)
        #expect(backend.presentations["activity-1"]?.staleDate == finalDeadline)
        #expect(backend.events == [
            .request(id: "activity-1", phase: .ready),
            .update(id: "activity-1", phase: .recording),
            .update(id: "activity-1", phase: .ready),
        ])
    }

    @Test func endQueuedDuringInFlightUpdateRunsStrictlyAfterUpdate() async {
        let backend = MockLiveActivityBackend()
        let coordinator = LiveActivityCoordinator(backend: backend)

        coordinator.update(with: SessionSnapshot(phase: .ready, idleDeadline: t0.addingTimeInterval(300), updatedAt: t0))
        await coordinator.waitUntilIdle()

        backend.pauseNextUpdate = true
        coordinator.update(with: SessionSnapshot(phase: .recording, requestID: UUID(), recordingStartedAt: t0, updatedAt: t0))
        await backend.waitForPausedUpdate()

        coordinator.end()
        backend.resumePausedUpdate()
        await coordinator.waitUntilIdle()

        #expect(backend.maxConcurrentOperations == 1)
        #expect(backend.active.isEmpty)
        #expect(backend.events == [
            .request(id: "activity-1", phase: .ready),
            .update(id: "activity-1", phase: .recording),
            .end(id: "activity-1"),
        ])
    }

    @Test func restartCleanupBeforeActivationLeavesNoDuplicateActivity() async {
        let backend = MockLiveActivityBackend(initialActiveIDs: ["orphan-1", "orphan-2"])
        let coordinator = LiveActivityCoordinator(backend: backend)

        backend.pauseNextEnd = true
        coordinator.endOrphanedActivities()
        await backend.waitForPausedEnd()

        coordinator.update(with: SessionSnapshot(phase: .ready, idleDeadline: t0.addingTimeInterval(300), updatedAt: t0))
        backend.resumePausedEnd()
        await coordinator.waitUntilIdle()

        #expect(backend.maxConcurrentOperations == 1)
        #expect(backend.active == ["activity-1"])
        #expect(backend.events == [
            .end(id: "orphan-1"),
            .end(id: "orphan-2"),
            .request(id: "activity-1", phase: .ready),
        ])
    }

    @Test func directUpdateAfterRestartAdoptsOneExistingActivityAndEndsDuplicates() async {
        let backend = MockLiveActivityBackend(initialActiveIDs: ["orphan-1", "orphan-2"])
        let coordinator = LiveActivityCoordinator(backend: backend)

        coordinator.update(with: SessionSnapshot(phase: .ready, idleDeadline: t0.addingTimeInterval(300), updatedAt: t0))
        await coordinator.waitUntilIdle()

        #expect(backend.active == ["orphan-1"])
        #expect(backend.presentations["orphan-1"]?.phase == .ready)
        #expect(backend.events == [
            .end(id: "orphan-2"),
            .update(id: "orphan-1", phase: .ready),
        ])
    }

    @Test func identicalSnapshotSkipsRedundantUpdate() async {
        let backend = MockLiveActivityBackend()
        let coordinator = LiveActivityCoordinator(backend: backend)
        let snapshot = SessionSnapshot(phase: .ready, idleDeadline: t0.addingTimeInterval(300), updatedAt: t0)

        coordinator.update(with: snapshot)
        await coordinator.waitUntilIdle()
        coordinator.update(with: snapshot)
        await coordinator.waitUntilIdle()

        #expect(backend.events == [.request(id: "activity-1", phase: .ready)])
    }
}
