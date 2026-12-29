import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct SessionMachineTests {
    let t0 = Date(timeIntervalSince1970: 1_000)
    let id = UUID()

    func activeMachine() -> SessionMachine {
        var machine = SessionMachine(idleTimeout: 300)
        _ = machine.handle(.activate(at: t0))
        return machine
    }

    func command(_ kind: KeyboardCommandKind, _ requestID: UUID? = nil) -> SessionEvent {
        .command(KeyboardCommand(requestID: requestID ?? id, kind: kind, issuedAt: t0), at: t0.addingTimeInterval(1))
    }

    @Test func activationStartsSessionAndIdleTimer() {
        var machine = SessionMachine(idleTimeout: 300)
        let effects = machine.handle(.activate(at: t0))
        #expect(effects == [.startSession, .scheduleIdleTimer(deadline: t0.addingTimeInterval(300))])
        #expect(machine.snapshot.phase == .ready)
        #expect(machine.snapshot.idleDeadline == t0.addingTimeInterval(300))
        #expect(machine.handle(.activate(at: t0)).isEmpty)
    }

    @Test func startIsIgnoredWhileInactive() {
        var machine = SessionMachine(idleTimeout: 300)
        #expect(machine.handle(command(.start)).isEmpty)
        #expect(machine.state == .inactive)
    }

    @Test func fullDictationRoundTrip() {
        var machine = activeMachine()
        #expect(machine.handle(command(.start)) == [.startCapture(requestID: id)])
        #expect(machine.snapshot.phase == .recording)
        #expect(machine.snapshot.requestID == id)

        #expect(machine.handle(command(.stop)) == [.stopCaptureAndTranscribe(requestID: id)])
        #expect(machine.snapshot.phase == .transcribing)

        let done = t0.addingTimeInterval(5)
        let effects = machine.handle(.transcriptionFinished(requestID: id, text: "Cześć", at: done))
        #expect(effects == [
            .publishResult(.success(id, text: "Cześć", at: done)),
            .scheduleIdleTimer(deadline: done.addingTimeInterval(300)),
        ])
        #expect(machine.state == .ready(idleDeadline: done.addingTimeInterval(300)))
    }

    @Test func repeatedStartForSameRequestIsIgnored() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        #expect(machine.handle(command(.start)).isEmpty)
        #expect(machine.snapshot.requestID == id)
    }

    @Test func startForNewRequestSupersedesRecording() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        let next = UUID()
        #expect(machine.handle(command(.start, next)) == [.discardCapture, .startCapture(requestID: next)])
        #expect(machine.state == .recording(requestID: next, startedAt: t0.addingTimeInterval(1)))
    }

    @Test func startWhileTranscribingCancelsPreviousRequest() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        _ = machine.handle(command(.stop))
        let next = UUID()
        #expect(machine.handle(command(.start, next)) == [.cancelTranscription(requestID: id), .startCapture(requestID: next)])
        #expect(machine.snapshot.requestID == next)
        #expect(machine.handle(.transcriptionFinished(requestID: id, text: "stare", at: t0)).isEmpty)
    }

    @Test func activationFailureMovesReadySessionToError() {
        var machine = activeMachine()
        let effects = machine.handle(.recordingFailed(message: "Mikrofon", at: t0))
        #expect(effects == [.scheduleIdleTimer(deadline: t0.addingTimeInterval(300))])
        #expect(machine.state == .error(requestID: nil, message: "Mikrofon", idleDeadline: t0.addingTimeInterval(300)))
        #expect(machine.handle(command(.start)) == [.startCapture(requestID: id)])
    }

    @Test func idleTimeoutChangeReschedulesReadyDeadline() {
        var machine = activeMachine()
        let now = t0.addingTimeInterval(10)
        #expect(machine.handle(.idleTimeoutChanged(60, at: now)) == [.scheduleIdleTimer(deadline: now.addingTimeInterval(60))])
        #expect(machine.state == .ready(idleDeadline: now.addingTimeInterval(60)))

        _ = machine.handle(command(.start))
        #expect(machine.handle(.idleTimeoutChanged(120, at: now)).isEmpty)
        #expect(machine.idleTimeout == 120)
    }

    @Test func stopAndCancelWithForeignIDAreIgnored() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        #expect(machine.handle(command(.stop, UUID())).isEmpty)
        #expect(machine.handle(command(.cancel, UUID())).isEmpty)
        #expect(machine.snapshot.phase == .recording)
    }

    @Test func cancelWhileRecordingDiscardsCapture() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        let effects = machine.handle(command(.cancel))
        #expect(effects.first == .discardCapture)
        #expect(machine.snapshot.phase == .ready)
    }

    @Test func cancelWhileTranscribingCancelsRequestAndDropsLateResult() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        _ = machine.handle(command(.stop))
        #expect(machine.handle(command(.cancel)).first == .cancelTranscription(requestID: id))
        #expect(machine.handle(.transcriptionFinished(requestID: id, text: "late", at: t0)).isEmpty)
        #expect(machine.snapshot.phase == .ready)
    }

    @Test func staleTranscriptionResultIsIgnored() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        _ = machine.handle(command(.stop))
        #expect(machine.handle(.transcriptionFinished(requestID: UUID(), text: "x", at: t0)).isEmpty)
        #expect(machine.handle(.transcriptionFailed(requestID: UUID(), message: "x", at: t0)).isEmpty)
        #expect(machine.snapshot.phase == .transcribing)
    }

    @Test func failurePublishesErrorAndAllowsNextStart() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        _ = machine.handle(command(.stop))
        let effects = machine.handle(.transcriptionFailed(requestID: id, message: "Błąd", at: t0))
        #expect(effects.first == .publishResult(.failure(id, message: "Błąd", at: t0)))
        #expect(machine.snapshot.phase == .error)
        #expect(machine.snapshot.errorMessage == "Błąd")

        let next = UUID()
        #expect(machine.handle(command(.start, next)) == [.startCapture(requestID: next)])
    }

    @Test func recordingFailurePreservesCaptureAndPublishes() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        let effects = machine.handle(.recordingFailed(message: "Mikrofon", at: t0))
        #expect(effects.prefix(2) == [.preserveCapture(requestID: id), .publishResult(.failure(id, message: "Mikrofon", at: t0))])
        #expect(machine.snapshot.phase == .error)
    }

    @Test func recordingFailureOutsideARecordingNeverPreservesAudio() {
        var ready = activeMachine()
        #expect(ready.handle(.recordingFailed(message: "Mikrofon", at: t0)) == [.scheduleIdleTimer(deadline: t0.addingTimeInterval(300))])

        var transcribing = activeMachine()
        _ = transcribing.handle(command(.start))
        _ = transcribing.handle(command(.stop))
        #expect(transcribing.handle(.recordingFailed(message: "Mikrofon", at: t0)).isEmpty)
        #expect(transcribing.snapshot.phase == .transcribing)
    }

    @Test func idleTimerEndsSessionOnlyAfterDeadline() {
        var machine = activeMachine()
        let deadline = t0.addingTimeInterval(300)
        #expect(machine.handle(.idleTimerFired(at: t0.addingTimeInterval(10))) == [.scheduleIdleTimer(deadline: deadline)])
        #expect(machine.handle(.idleTimerFired(at: deadline)) == [.endSession])
        #expect(machine.state == .inactive)
    }

    @Test func idleTimerIsIgnoredWhileRecording() {
        var machine = activeMachine()
        _ = machine.handle(command(.start))
        #expect(machine.handle(.idleTimerFired(at: t0.addingTimeInterval(10_000))).isEmpty)
        #expect(machine.snapshot.phase == .recording)
    }

    @Test func deactivateCleansUpInFlightWork() {
        var recording = activeMachine()
        _ = recording.handle(command(.start))
        #expect(recording.handle(.deactivate(at: t0)) == [.discardCapture, .endSession])

        var transcribing = activeMachine()
        _ = transcribing.handle(command(.start))
        _ = transcribing.handle(command(.stop))
        #expect(transcribing.handle(.deactivate(at: t0)) == [.cancelTranscription(requestID: id), .endSession])

        var inactive = SessionMachine(idleTimeout: 300)
        #expect(inactive.handle(.deactivate(at: t0)).isEmpty)
    }

    @Test func activeTranscriptionRequestIDIsPresentOnlyWhileTranscribing() {
        var machine = activeMachine()
        #expect(machine.state.activeTranscriptionRequestID == nil)
        _ = machine.handle(command(.start))
        #expect(machine.state.activeTranscriptionRequestID == nil)
        _ = machine.handle(command(.stop))
        #expect(machine.state.activeTranscriptionRequestID == id)
        _ = machine.handle(.transcriptionFailed(requestID: id, message: "Błąd", at: t0))
        #expect(machine.state.activeTranscriptionRequestID == nil)
    }
}
