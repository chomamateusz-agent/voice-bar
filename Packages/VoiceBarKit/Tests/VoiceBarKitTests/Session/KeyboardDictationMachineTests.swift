import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct KeyboardDictationMachineTests {
    let t0 = Date(timeIntervalSince1970: 2_000)
    let id = UUID()

    func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    func snapshot(_ phase: SessionPhase, _ requestID: UUID?, error: String? = nil) -> SessionSnapshot {
        SessionSnapshot(phase: phase, requestID: requestID, recordingStartedAt: phase == .recording ? t0 : nil, errorMessage: error, updatedAt: t0)
    }

    func connected() -> KeyboardDictationMachine {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(0.3)))
        return machine
    }

    @Test func micTapSendsStartAndHostAckStartsRecording() {
        var machine = KeyboardDictationMachine()
        let effects = machine.handle(.micTapped(newRequestID: id, at: t0))
        #expect(effects == [.send(KeyboardCommand(requestID: id, kind: .start, issuedAt: t0))])
        #expect(machine.state == .connecting(requestID: id, since: t0, openedHostApp: false))

        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(0.3)))
        #expect(machine.state == .recording(requestID: id, startedAt: t0))
    }

    @Test func noAckWithinTwoSecondsOpensHostAppOnce() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        #expect(machine.handle(.tick(at: at(1), hostAlive: false)).isEmpty)
        #expect(machine.handle(.tick(at: at(2), hostAlive: false)) == [.openHostApp(requestID: id)])
        #expect(machine.handle(.tick(at: at(3), hostAlive: false)).isEmpty)
    }

    @Test func liveHostDoesNotTriggerFallback() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        #expect(machine.handle(.tick(at: at(2.5), hostAlive: true)).isEmpty)
    }

    @Test func connectTimeoutBecomesError() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        _ = machine.handle(.tick(at: at(15), hostAlive: false))
        #expect(machine.state == .error(message: KeyboardDictationMessages.hostUnreachable))
    }

    @Test func secondTapStopsAndResultIsInsertedOnce() {
        var machine = connected()
        let stop = machine.handle(.micTapped(newRequestID: UUID(), at: at(4)))
        #expect(stop == [.send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: at(4)))])
        #expect(machine.state == .transcribing(requestID: id, since: at(4)))

        let result = DictationResult.success(id, text: "Dzień dobry", at: at(5))
        #expect(machine.handle(.resultArrived(result)) == [.insert(text: "Dzień dobry", requestID: id)])
        #expect(machine.state == .idle)
        #expect(machine.handle(.resultArrived(result)).isEmpty)
    }

    @Test func foreignResultIsNeverInserted() {
        var machine = connected()
        _ = machine.handle(.micTapped(newRequestID: UUID(), at: at(4)))
        #expect(machine.handle(.resultArrived(.success(UUID(), text: "obce", at: at(5)))).isEmpty)
        #expect(machine.state == .transcribing(requestID: id, since: at(4)))
    }

    @Test func failureResultShowsError() {
        var machine = connected()
        _ = machine.handle(.micTapped(newRequestID: UUID(), at: at(4)))
        _ = machine.handle(.resultArrived(.failure(id, message: "Zły klucz", at: at(5))))
        #expect(machine.state == .error(message: "Zły klucz"))
        _ = machine.handle(.errorDismissed)
        #expect(machine.state == .idle)
    }

    @Test func cancelSendsCancelForCurrentRequest() {
        var machine = connected()
        #expect(machine.handle(.cancelTapped(at: at(1))) == [.send(KeyboardCommand(requestID: id, kind: .cancel, issuedAt: at(1)))])
        #expect(machine.state == .idle)
        var idle = KeyboardDictationMachine()
        #expect(idle.handle(.cancelTapped(at: t0)).isEmpty)
    }

    @Test func freshInstanceAdoptsLiveRecordingAfterFallback() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(1)))
        #expect(machine.state == .recording(requestID: id, startedAt: t0))
    }

    @Test func staleRecordingSnapshotFromDeadHostIsIgnored() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: false, at: at(1)))
        #expect(machine.state == .idle)
    }

    @Test func alreadyInsertedTranscriptionIsNotAdoptedAgain() {
        var machine = KeyboardDictationMachine(lastInsertedRequestID: id)
        _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(1)))
        #expect(machine.state == .idle)
    }

    @Test func hostDyingMidRecordingShowsError() {
        var machine = connected()
        _ = machine.handle(.tick(at: at(5), hostAlive: false))
        #expect(machine.state == .error(message: KeyboardDictationMessages.hostStopped))
    }

    @Test func sessionEndingMidRecordingShowsError() {
        var machine = connected()
        _ = machine.handle(.snapshotChanged(snapshot(.inactive, nil), hostAlive: true, at: at(5)))
        #expect(machine.state == .error(message: KeyboardDictationMessages.sessionEnded))
    }

    @Test func hostErrorForOwnRequestIsShown() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        _ = machine.handle(.snapshotChanged(snapshot(.error, id, error: "Brak mikrofonu"), hostAlive: true, at: at(1)))
        #expect(machine.state == .error(message: "Brak mikrofonu"))
    }

    @Test func cancelledRequestIsNotReadoptedFromLateSnapshot() {
        var machine = connected()
        _ = machine.handle(.cancelTapped(at: at(1)))
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(1.1)))
        #expect(machine.state == .idle)
        _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(1.2)))
        #expect(machine.state == .idle)
        #expect(machine.handle(.resultArrived(.success(id, text: "x", at: at(2)))).isEmpty)
    }

    @Test func disappearingWhileRecordingStopsAndAbandonsRequest() {
        var machine = connected()
        let effects = machine.handle(.disappeared(at: at(3)))
        #expect(effects == [.send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: at(3)))])
        #expect(machine.state == .idle)
        _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(4)))
        #expect(machine.state == .idle)
    }

    @Test func disappearingWhileConnectingKeepsFallbackAlive() {
        var machine = KeyboardDictationMachine()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        _ = machine.handle(.tick(at: at(2.1), hostAlive: false))
        #expect(machine.handle(.disappeared(at: at(2.2))).isEmpty)
        #expect(machine.state == .connecting(requestID: id, since: t0, openedHostApp: true))
    }

    @Test func hostReturningToReadyReleasesOwnRequest() {
        var machine = connected()
        _ = machine.handle(.snapshotChanged(snapshot(.ready, id), hostAlive: true, at: at(2)))
        #expect(machine.state == .idle)
    }
}
