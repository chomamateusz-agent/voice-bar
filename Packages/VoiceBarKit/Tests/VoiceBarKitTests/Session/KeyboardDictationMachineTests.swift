import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct KeyboardDictationMachineTests {
    let t0 = Date(timeIntervalSince1970: 2_000)
    let id = UUID()
    let document = UUID()
    let otherDocument = UUID()

    func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    func snapshot(_ phase: SessionPhase, _ requestID: UUID?, error: String? = nil) -> SessionSnapshot {
        SessionSnapshot(phase: phase, requestID: requestID, recordingStartedAt: phase == .recording ? t0 : nil, errorMessage: error, updatedAt: t0)
    }

    func fresh(origin: DictationOrigin? = nil, in documentID: UUID? = nil) -> KeyboardDictationMachine {
        KeyboardDictationMachine(origin: origin, documentID: documentID ?? document)
    }

    func connected() -> KeyboardDictationMachine {
        var machine = fresh()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(0.3)))
        return machine
    }

    @Test func micTapSendsStartAndHostAckStartsRecording() {
        var machine = fresh()
        let effects = machine.handle(.micTapped(newRequestID: id, at: t0))
        #expect(effects == [
            .recordOrigin(DictationOrigin(requestID: id, documentID: document)),
            .send(KeyboardCommand(requestID: id, kind: .start, issuedAt: t0)),
        ])
        #expect(machine.state == .connecting(requestID: id, since: t0, openedHostApp: false))

        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(0.3)))
        #expect(machine.state == .recording(requestID: id, startedAt: t0))
    }

    @Test func noAckWithinTwoSecondsOpensHostAppOnce() {
        var machine = fresh()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        #expect(machine.handle(.tick(at: at(1), hostAlive: false)).isEmpty)
        #expect(machine.handle(.tick(at: at(2), hostAlive: false)) == [.openHostApp(requestID: id)])
        #expect(machine.handle(.tick(at: at(3), hostAlive: false)).isEmpty)
    }

    @Test func liveHostDoesNotTriggerFallback() {
        var machine = fresh()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        #expect(machine.handle(.tick(at: at(2.5), hostAlive: true)).isEmpty)
    }

    @Test func connectTimeoutBecomesError() {
        var machine = fresh()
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
        #expect(machine.handle(.resultArrived(result)) == [.insert(text: "Dzień dobry", requestID: id), .discardResult(requestID: id)])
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
        #expect(machine.handle(.cancelTapped(at: at(1))) == [
            .recordOrigin(.abandoned(id)),
            .send(KeyboardCommand(requestID: id, kind: .cancel, issuedAt: at(1))),
        ])
        #expect(machine.state == .idle)
        var idle = fresh()
        #expect(idle.handle(.cancelTapped(at: t0)).isEmpty)
    }

    @Test func freshInstanceAdoptsLiveRecordingAfterFallback() {
        var machine = fresh(origin: DictationOrigin(requestID: id, documentID: document))
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(1)))
        #expect(machine.state == .recording(requestID: id, startedAt: t0))
    }

    @Test func staleRecordingSnapshotFromDeadHostIsIgnored() {
        var machine = fresh(origin: DictationOrigin(requestID: id, documentID: document))
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: false, at: at(1)))
        #expect(machine.state == .idle)
    }

    @Test func alreadyInsertedTranscriptionIsNotAdoptedAgain() {
        var machine = KeyboardDictationMachine(
            lastInsertedRequestID: id, origin: DictationOrigin(requestID: id, documentID: document), documentID: document
        )
        _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(1)))
        #expect(machine.state == .idle)
    }

    @Test func hostDyingMidRecordingShowsError() {
        var machine = connected()
        _ = machine.handle(.tick(at: at(5), hostAlive: false))
        #expect(machine.state == .error(message: KeyboardDictationMessages.hostStopped))
    }

    @Test func resultArrivingAfterTheHostWentSilentIsNeverInsertedLater() {
        var machine = connected()
        _ = machine.handle(.micTapped(newRequestID: UUID(), at: at(4)))
        #expect(machine.handle(.tick(at: at(5), hostAlive: false)) == [.recordOrigin(.abandoned(id))])
        #expect(machine.state == .error(message: KeyboardDictationMessages.hostStopped))
        let result = DictationResult.success(id, text: "stare", at: at(6))
        #expect(machine.handle(.resultArrived(result)).isEmpty)
        _ = machine.handle(.errorDismissed)
        #expect(machine.handle(.resultArrived(result)).isEmpty)
        #expect(machine.state == .idle)
    }

    @Test func silentHostDuringRecordingStopsAndNeverInsertsTheAutomaticResult() {
        var machine = connected()
        #expect(machine.handle(.tick(at: at(5), hostAlive: false)) == [
            .recordOrigin(.abandoned(id)),
            .send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: at(5))),
        ])
        _ = machine.handle(.errorDismissed)
        _ = machine.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(6)))
        _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(600)))
        #expect(machine.state == .idle)
        #expect(machine.handle(.resultArrived(.success(id, text: "stare", at: at(601)))).isEmpty)
    }

    @Test func everyErrorEndsOwnershipOfTheRequest() {
        var unreachable = fresh()
        _ = unreachable.handle(.micTapped(newRequestID: id, at: t0))
        #expect(unreachable.handle(.tick(at: at(15), hostAlive: false)).contains(
            .send(KeyboardCommand(requestID: id, kind: .cancel, issuedAt: at(15)))
        ))
        var ended = connected()
        _ = ended.handle(.snapshotChanged(snapshot(.inactive, nil), hostAlive: true, at: at(5)))
        var failed = connected()
        _ = failed.handle(.snapshotChanged(snapshot(.error, id, error: "Błąd"), hostAlive: true, at: at(5)))

        var failedResult = connected()
        #expect(failedResult.handle(.resultArrived(.failure(id, message: "Błąd", at: at(5)))) == [
            .recordOrigin(.abandoned(id)), .discardResult(requestID: id),
        ])

        for var machine in [unreachable, ended, failed, failedResult] {
            #expect(machine.origin == .abandoned(id))
            _ = machine.handle(.errorDismissed)
            #expect(machine.state == .idle)
            #expect(machine.handle(.resultArrived(.success(id, text: "stare", at: at(20)))).isEmpty)
            _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(21)))
            #expect(machine.state == .idle)
        }
    }

    func returnedFromHostWithoutDocument() -> KeyboardDictationMachine {
        var machine = fresh()
        _ = machine.handle(.micTapped(newRequestID: id, at: t0))
        _ = machine.handle(.tick(at: at(2.1), hostAlive: false))
        _ = machine.handle(.disappeared(at: at(2.2)))
        machine.documentID = nil
        return machine
    }

    @Test func resultForASurvivingKeyboardWaitsForItsDocument() {
        var machine = returnedFromHostWithoutDocument()
        let result = DictationResult.success(id, text: "Tekst", at: at(30))
        #expect(machine.handle(.resultArrived(result)).isEmpty)
        #expect(machine.awaitsDocumentID)
        #expect(machine.handle(.tick(at: at(40), hostAlive: true)).isEmpty)

        machine.documentID = document
        #expect(machine.handle(.tick(at: at(40.25), hostAlive: true)).isEmpty)
        #expect(machine.handle(.resultArrived(result)) == [.insert(text: "Tekst", requestID: id), .discardResult(requestID: id)])
        #expect(machine.state == .idle)
    }

    @Test func resultPointsToHistoryWhenTheDocumentStaysUnknown() {
        var machine = returnedFromHostWithoutDocument()
        _ = machine.handle(.resultArrived(.success(id, text: "Tekst", at: at(30))))
        _ = machine.handle(.tick(at: at(40), hostAlive: true))
        #expect(machine.handle(.tick(at: at(42), hostAlive: true)) == [.recordOrigin(.abandoned(id)), .discardResult(requestID: id)])
        #expect(machine.state == .error(message: KeyboardDictationMessages.notInserted))
        #expect(!machine.awaitsDocumentID)
    }

    @Test func waitingResultIsRefusedInAForeignDocument() {
        var machine = returnedFromHostWithoutDocument()
        let result = DictationResult.success(id, text: "prywatne", at: at(30))
        _ = machine.handle(.resultArrived(result))
        machine.documentID = otherDocument
        _ = machine.handle(.tick(at: at(40), hostAlive: true))
        #expect(machine.handle(.resultArrived(result)) == [.recordOrigin(.abandoned(id)), .discardResult(requestID: id)])
        #expect(machine.state == .error(message: KeyboardDictationMessages.notInserted))
    }

    @Test func sessionEndingMidRecordingShowsError() {
        var machine = connected()
        _ = machine.handle(.snapshotChanged(snapshot(.inactive, nil), hostAlive: true, at: at(5)))
        #expect(machine.state == .error(message: KeyboardDictationMessages.sessionEnded))
    }

    @Test func hostErrorForOwnRequestIsShown() {
        var machine = fresh()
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
        #expect(effects == [.recordOrigin(.abandoned(id)), .send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: at(3)))])
        #expect(machine.state == .idle)
        _ = machine.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(4)))
        #expect(machine.state == .idle)
    }

    @Test func disappearingWhileConnectingKeepsFallbackAlive() {
        var machine = fresh()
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

    func recordedOrigin(in effects: [KeyboardDictationEffect]) -> DictationOrigin? {
        effects.compactMap { effect -> DictationOrigin? in
            if case .recordOrigin(let origin) = effect { return origin }
            return nil
        }.last
    }

    @Test func originRecordedAtStartLetsSameDocumentAdoptAfterFallback() {
        var origin = fresh()
        let started = recordedOrigin(in: origin.handle(.micTapped(newRequestID: id, at: t0)))
        var successor = fresh(origin: started)
        _ = successor.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(3)))
        #expect(successor.state == .transcribing(requestID: id, since: at(3)))
        let result = DictationResult.success(id, text: "Tekst", at: at(4))
        #expect(successor.handle(.resultArrived(result)) == [.insert(text: "Tekst", requestID: id), .discardResult(requestID: id)])
    }

    @Test func requestAbandonedByAnotherInstanceIsNeverAdoptedOrInserted() {
        var origin = connected()
        _ = origin.handle(.micTapped(newRequestID: UUID(), at: at(1)))
        let persisted = recordedOrigin(in: origin.handle(.disappeared(at: at(2))))
        #expect(persisted == .abandoned(id))

        var successor = fresh(origin: persisted)
        _ = successor.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(3)))
        #expect(successor.state == .idle)
        _ = successor.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(3)))
        #expect(successor.state == .idle)
        #expect(successor.handle(.resultArrived(.success(id, text: "prywatne", at: at(4)))).isEmpty)
    }

    @Test func instanceInForeignDocumentCannotAdoptSession() {
        let persisted = DictationOrigin(requestID: id, documentID: document)
        var foreign = fresh(origin: persisted, in: otherDocument)
        _ = foreign.handle(.snapshotChanged(snapshot(.recording, id), hostAlive: true, at: at(1)))
        #expect(foreign.state == .idle)
        _ = foreign.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(2)))
        #expect(foreign.state == .idle)
        #expect(foreign.handle(.resultArrived(.success(id, text: "prywatne", at: at(3)))).isEmpty)
    }

    @Test func unknownOriginFailsClosed() {
        var withoutOrigin = fresh()
        _ = withoutOrigin.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(1)))
        #expect(withoutOrigin.state == .idle)

        var withoutDocument = KeyboardDictationMachine(origin: DictationOrigin(requestID: id, documentID: nil), documentID: document)
        _ = withoutDocument.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(1)))
        #expect(withoutDocument.state == .idle)

        var unknownCurrentDocument = KeyboardDictationMachine(origin: DictationOrigin(requestID: id, documentID: document))
        _ = unknownCurrentDocument.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(1)))
        #expect(unknownCurrentDocument.state == .idle)
    }

    func recreatedWithoutDocument() -> KeyboardDictationMachine {
        KeyboardDictationMachine(origin: DictationOrigin(requestID: id, documentID: document))
    }

    @Test(arguments: [SessionPhase.recording, .transcribing])
    func liveRequestIsAdoptedOnceTheDocumentBecomesKnown(phase: SessionPhase) {
        var machine = recreatedWithoutDocument()
        _ = machine.handle(.snapshotChanged(snapshot(phase, id), hostAlive: true, at: at(1)))
        #expect(machine.state == .idle)
        #expect(machine.awaitsDocumentID)

        machine.documentID = document
        #expect(!machine.awaitsDocumentID)
        _ = machine.handle(.snapshotChanged(snapshot(phase, id), hostAlive: true, at: at(1.25)))
        #expect(machine.state.requestID == id)
    }

    @Test func resultFinishedBeforeTheKeyboardReturnedIsInsertedOnce() {
        var machine = recreatedWithoutDocument()
        let result = DictationResult.success(id, text: "Tekst", at: at(2))
        #expect(machine.handle(.resultArrived(result)).isEmpty)
        #expect(machine.awaitsDocumentID)

        machine.documentID = document
        #expect(machine.handle(.resultArrived(result)) == [.insert(text: "Tekst", requestID: id), .discardResult(requestID: id)])
        #expect(machine.state == .idle)
        #expect(machine.handle(.resultArrived(result)).isEmpty)
        machine.documentID = nil
        #expect(!machine.awaitsDocumentID)
    }

    @Test func pendingResultIsLeftUntouchedInAForeignDocument() {
        var machine = recreatedWithoutDocument()
        machine.documentID = otherDocument
        #expect(machine.handle(.resultArrived(.success(id, text: "prywatne", at: at(2)))).isEmpty)
        #expect(machine.state == .idle)
    }

    @Test func pendingResultIsAwaitedUntilItsOwnDocumentReturns() {
        for result in [DictationResult.success(id, text: "Tekst", at: at(2)), .failure(id, message: "Błąd", at: at(2))] {
            var machine = recreatedWithoutDocument()
            machine.documentID = otherDocument
            #expect(machine.handle(.resultArrived(result)).isEmpty)
            #expect(machine.awaitsDocumentID)

            machine.documentID = document
            #expect(!machine.awaitsDocumentID)
            #expect(machine.handle(.resultArrived(result)).last == .discardResult(requestID: id))
            #expect(machine.state == (result.errorMessage.map { KeyboardDictationState.error(message: $0) } ?? .idle))
        }
    }

    @Test func abandonedOrUnownedRequestsNeverWaitForADocument() {
        for origin in [.abandoned(id), DictationOrigin(requestID: id, documentID: nil), nil] as [DictationOrigin?] {
            var machine = KeyboardDictationMachine(origin: origin)
            #expect(!machine.awaitsDocumentID)
            machine.documentID = document
            #expect(machine.handle(.resultArrived(.success(id, text: "prywatne", at: at(2)))).isEmpty)
        }
    }

    @Test func resultForDocumentLeftMidTakeIsDiscardedNotInserted() {
        var machine = connected()
        _ = machine.handle(.micTapped(newRequestID: UUID(), at: at(1)))
        machine.documentID = otherDocument
        let effects = machine.handle(.resultArrived(.success(id, text: "prywatne", at: at(2))))
        #expect(effects == [.recordOrigin(.abandoned(id)), .discardResult(requestID: id)])
        #expect(machine.state == .error(message: KeyboardDictationMessages.notInserted))
    }

    @Test func abandoningDoesNotOverwriteNewerOriginFromAnotherInstance() {
        var stale = connected()
        let newer = DictationOrigin(requestID: UUID(), documentID: otherDocument)
        stale.origin = newer
        let effects = stale.handle(.disappeared(at: at(2)))
        #expect(effects == [.send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: at(2)))])
        #expect(stale.origin == newer)
    }

    @Test func failureResultIsDiscardedAfterShowingError() {
        var machine = connected()
        _ = machine.handle(.micTapped(newRequestID: UUID(), at: at(1)))
        #expect(machine.handle(.resultArrived(.failure(id, message: "Błąd", at: at(2)))) == [
            .recordOrigin(.abandoned(id)), .discardResult(requestID: id),
        ])
    }

    @Test func waitingResultNeverInterruptsTheNextRequest() {
        let next = UUID()
        var failed = returnedFromHostWithoutDocument()
        _ = failed.handle(.resultArrived(.success(id, text: "Tekst", at: at(30))))
        _ = failed.handle(.resultArrived(.failure(id, message: "Błąd", at: at(31))))
        var released = returnedFromHostWithoutDocument()
        _ = released.handle(.snapshotChanged(snapshot(.transcribing, id), hostAlive: true, at: at(29)))
        _ = released.handle(.resultArrived(.success(id, text: "Tekst", at: at(30))))
        _ = released.handle(.snapshotChanged(snapshot(.ready, id), hostAlive: true, at: at(31)))
        #expect(released.state == .idle)

        for var machine in [failed, released] {
            _ = machine.handle(.micTapped(newRequestID: next, at: at(40)))
            #expect(machine.handle(.tick(at: at(40.5), hostAlive: true)).isEmpty)
            #expect(machine.handle(.tick(at: at(43), hostAlive: true)).isEmpty)
            #expect(machine.state == .connecting(requestID: next, since: at(40), openedHostApp: false))
        }
    }
}
