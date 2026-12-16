import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct CommandGateTests {
    let t0 = Date(timeIntervalSince1970: 1_000)
    let id = UUID()

    func command(_ kind: KeyboardCommandKind, at offset: TimeInterval = 0) -> KeyboardCommand {
        KeyboardCommand(requestID: id, kind: kind, issuedAt: t0.addingTimeInterval(offset))
    }

    @Test func stopAndCancelForAcceptedStartPassThrough() {
        var gate = CommandGate()
        #expect(gate.accept(command(.start), at: t0) == command(.start))
        #expect(gate.accept(command(.stop, at: 1), at: t0.addingTimeInterval(1)) == command(.stop, at: 1))
        #expect(gate.accept(command(.cancel, at: 2), at: t0.addingTimeInterval(2)) == command(.cancel, at: 2))
    }

    @Test func sameCommandIsAcceptedOnce() {
        var gate = CommandGate()
        #expect(gate.accept(command(.start), at: t0) != nil)
        #expect(gate.accept(command(.start), at: t0.addingTimeInterval(0.5)) == nil)
    }

    @Test func staleCommandIsRejected() {
        var gate = CommandGate()
        #expect(gate.accept(command(.start), at: t0.addingTimeInterval(CommandGate.staleAge)) == nil)
    }

    @Test func expectedRequestMustMatch() {
        var gate = CommandGate()
        #expect(gate.accept(command(.start), expecting: UUID(), at: t0) == nil)
        #expect(gate.accept(command(.start), expecting: id, at: t0) != nil)
    }

    @Test func missingCommandIsRejected() {
        var gate = CommandGate()
        #expect(gate.accept(nil, at: t0) == nil)
    }
}
