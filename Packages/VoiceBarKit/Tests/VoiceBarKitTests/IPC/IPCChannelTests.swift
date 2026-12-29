import Foundation
import os
import Testing
@testable import VoiceBarKit

final class RecordingPoster: IPCPosting {
    private let posted = OSAllocatedUnfairLock(initialState: [IPCNotification]())
    var notifications: [IPCNotification] { posted.withLock { $0 } }
    func post(_ notification: IPCNotification) { posted.withLock { $0.append(notification) } }
}

@Suite struct IPCChannelTests {
    let directory = FileManager.default.temporaryDirectory.appending(path: "voicebar-ipc-\(UUID().uuidString)")
    let t0 = Date(timeIntervalSince1970: 1_700_000_000.123)

    @Test func commandRoundTripsFromKeyboardToHost() throws {
        let store = try AppGroupStore(directory: directory)
        let poster = RecordingPoster()
        let keyboard = KeyboardIPCClient(store: store, poster: poster)
        let host = HostIPCServer(store: store, poster: poster)

        let command = KeyboardCommand(requestID: UUID(), kind: .start, issuedAt: t0)
        try keyboard.send(command)
        #expect(host.pendingCommand() == command)
        #expect(poster.notifications == [.start])
    }

    @Test func hostPublicationsReachKeyboard() throws {
        let store = try AppGroupStore(directory: directory)
        let poster = RecordingPoster()
        let keyboard = KeyboardIPCClient(store: store, poster: poster)
        let host = HostIPCServer(store: store, poster: poster)
        let id = UUID()

        try host.publish(SessionSnapshot(phase: .recording, requestID: id, recordingStartedAt: t0, updatedAt: t0))
        try host.publish(AudioLevel(requestID: id, level: 1.7, date: t0))
        try host.publish(DictationResult.success(id, text: "Zażółć gęślą jaźń", at: t0))
        try host.beat(at: t0)

        #expect(keyboard.snapshot()?.requestID == id)
        #expect(keyboard.level()?.level == 1)
        #expect(keyboard.result()?.text == "Zażółć gęślą jaźń")
        #expect(keyboard.isHostAlive(at: t0.addingTimeInterval(1.5)))
        #expect(!keyboard.isHostAlive(at: t0.addingTimeInterval(2.5)))
        #expect(poster.notifications == [.state, .level, .result])
    }

    @Test func consumedResultIsDeletedOnlyForItsOwnRequest() throws {
        let store = try AppGroupStore(directory: directory)
        let keyboard = KeyboardIPCClient(store: store, poster: RecordingPoster())
        let host = HostIPCServer(store: store, poster: RecordingPoster())
        let id = UUID()
        try host.publish(DictationResult.success(id, text: "Tekst", at: t0))

        keyboard.discardResult(for: UUID())
        #expect(keyboard.result()?.requestID == id)
        keyboard.discardResult(for: id)
        #expect(keyboard.result() == nil)
        #expect(!FileManager.default.fileExists(atPath: store.url(for: .result).path()))
    }

    @Test func originIsSharedAcrossKeyboardInstances() throws {
        let store = try AppGroupStore(directory: directory)
        let first = KeyboardIPCClient(store: store, poster: RecordingPoster())
        let second = KeyboardIPCClient(store: store, poster: RecordingPoster())
        let id = UUID()
        let document = UUID()
        #expect(second.origin() == nil)

        try first.record(DictationOrigin(requestID: id, documentID: document))
        #expect(second.origin()?.permits(id, in: document) == true)
        #expect(second.origin()?.permits(id, in: UUID()) == false)

        try first.record(.abandoned(id))
        #expect(second.origin() == .abandoned(id))
        #expect(second.origin()?.permits(id, in: document) == false)
    }

    @Test func inactiveSessionIsNeverAlive() throws {
        let store = try AppGroupStore(directory: directory)
        let host = HostIPCServer(store: store, poster: RecordingPoster())
        try host.publish(.inactive(at: t0))
        try host.beat(at: t0)
        #expect(!KeyboardIPCClient(store: store, poster: RecordingPoster()).isHostAlive(at: t0))
    }

    @Test func missingOrCorruptFilesReadAsNil() throws {
        let store = try AppGroupStore(directory: directory)
        #expect(store.read(SessionSnapshot.self, from: .snapshot) == nil)
        try Data("{".utf8).write(to: store.url(for: .snapshot))
        #expect(store.read(SessionSnapshot.self, from: .snapshot) == nil)
    }

    @Test func notificationNamesAreNamespaced() {
        #expect(IPCNotification.start.name == "pl.coderoad.voicebar.ipc.start")
        #expect(Set(IPCNotification.allCases.map(\.name)).count == IPCNotification.allCases.count)
    }

    @Test func clearKeyboardStatusRemovesStoredStatus() throws {
        let store = try AppGroupStore(directory: directory)
        let keyboard = KeyboardIPCClient(store: store, poster: RecordingPoster())
        let host = HostIPCServer(store: store, poster: RecordingPoster())
        let status = KeyboardStatus(hasFullAccess: true, lastSeen: t0)
        try keyboard.reportStatus(status)
        #expect(host.keyboardStatus() == status)
        host.clearKeyboardStatus()
        #expect(host.keyboardStatus() == nil)
    }
}
