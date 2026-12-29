import Foundation
import Testing
@testable import VoiceBarKit

struct FileStoreTests {
    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "VoiceBarKitTests-\(UUID().uuidString)")
    }

    private func entry(_ index: Int) -> HistoryEntry {
        HistoryEntry(
            createdAt: Date(timeIntervalSince1970: Double(index)), text: "Tekst \(index)", rawText: "surowy",
            provider: .openAI, model: "gpt-transcribe", language: .polish, enhanced: true
        )
    }

    @Test func historyAndFailedTakeDirectoriesAreExcludedFromBackup() throws {
        let history = temporaryDirectory()
        let failedTake = temporaryDirectory()
        _ = try HistoryStore(directory: history)
        _ = try FailedTakeStore(directory: failedTake)
        for directory in [history, failedTake] {
            #expect(try directory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        }
    }

    @Test func historyCapsAtFiftyOrdersByDateAndPersists() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try HistoryStore(directory: directory)
        #expect(try store.entries().isEmpty)
        for index in (0..<55).reversed() { try store.add(entry(index)) }
        let entries = try store.entries()
        #expect(entries.count == 50)
        #expect(entries.map(\.createdAt) == (5..<55).reversed().map { Date(timeIntervalSince1970: Double($0)) })
        #expect(try HistoryStore(directory: directory).entries() == entries)
        #expect(entries.first?.rawText == "surowy")
        #expect(entries.first?.enhanced == true)
        let first = try #require(entries.first)
        try store.add(first)
        #expect(try store.entries().count == 50)
        try store.delete(id: first.id)
        #expect(try store.entries().count == 49)
        #expect(try !store.entries().contains(where: { $0.id == first.id }))
        try store.delete(id: UUID())
        #expect(try store.entries().count == 49)
        try store.clear()
        #expect(try HistoryStore(directory: directory).entries().isEmpty)
        try store.clear()
    }

    @Test func historySerializesConcurrentAdds() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try HistoryStore(directory: directory)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<40 {
                let value = entry(index)
                group.addTask { try store.add(value) }
            }
            try await group.waitForAll()
        }
        #expect(try store.entries().count == 40)
        #expect(try store.entries().map(\.text) == (0..<40).reversed().map { "Tekst \($0)" })
    }

    @Test func historyDoesNotOverwriteCorruptFilesOnAdd() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try HistoryStore(directory: directory)
        let file = directory.appending(path: "history.json")
        let corrupt = Data("invalid".utf8)
        try corrupt.write(to: file)
        #expect(throws: (any Error).self) { try store.add(entry(1)) }
        #expect(try Data(contentsOf: file) == corrupt)
        try store.clear()
        #expect(try store.entries().isEmpty)
    }

    @Test func failedTakeReplacesPersistsExpiresAndClears() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(try store.latest(now: now) == nil)
        try store.clear()
        let first = FailedTakeMetadata(
            requestID: UUID(), createdAt: now, provider: .groq, model: "whisper-large-v3",
            language: .english, duration: 1.5
        )
        try store.save(audio: Data([1, 2, 3]), metadata: first)
        #expect(try store.latest(now: now) == FailedTake(audio: Data([1, 2, 3]), metadata: first))
        let second = FailedTakeMetadata(
            requestID: UUID(), createdAt: now.addingTimeInterval(10), provider: .openAI,
            model: "gpt-transcribe", language: .polish, duration: 2
        )
        let replacement = FailedTake(audio: Data([4, 5]), metadata: second)
        try store.save(audio: replacement.audio, metadata: second)
        #expect(try FailedTakeStore(directory: directory).latest(now: now) == replacement)
        #expect(try store.latestMetadata(now: now) == second)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).count == 2)
        #expect(try store.latest(now: second.createdAt.addingTimeInterval(86_400)) == replacement)
        #expect(try store.latest(now: second.createdAt.addingTimeInterval(86_401)) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
        #expect(try store.latest(now: now) == nil)
        try store.save(audio: Data([6]), metadata: first)
        #expect(try store.latest(now: now)?.audio == Data([6]))
        try store.clear()
        #expect(try store.latest(now: now) == nil)
        try store.clear()
    }

    @Test func olderTakeFinishingLateNeverReplacesANewerOne() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let now = Date(timeIntervalSince1970: 1_000_000)
        func metadata(_ createdAt: Date) -> FailedTakeMetadata {
            FailedTakeMetadata(
                requestID: UUID(), createdAt: createdAt, provider: .groq, model: "whisper-large-v3",
                language: .polish, duration: 1
            )
        }
        let newer = metadata(now)
        try store.save(audio: Data([2]), metadata: newer)
        try store.save(audio: Data([1]), metadata: metadata(now.addingTimeInterval(-5)))
        #expect(try store.latest(now: now) == FailedTake(audio: Data([2]), metadata: newer))
    }

    @Test func audioLeftWithoutMetadataIsRemoved() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        try Data([1]).write(to: directory.appending(path: "\(UUID().uuidString).wav"))
        #expect(try store.latestMetadata() == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    @Test func metadataLeftWithoutItsAudioIsRemoved() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let metadata = FailedTakeMetadata(
            requestID: UUID(), provider: .groq, model: "whisper-large-v3", language: .polish, duration: 1
        )
        try store.save(audio: Data([1]), metadata: metadata)
        try FileManager.default.removeItem(at: directory.appending(path: "\(metadata.requestID.uuidString).wav"))
        #expect(try store.latestMetadata() == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    @Test func audioFromAnUnfinishedSaveIsRemoved() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let metadata = FailedTakeMetadata(
            requestID: UUID(), provider: .groq, model: "whisper-large-v3", language: .polish, duration: 1
        )
        try store.save(audio: Data([1]), metadata: metadata)
        try Data([2]).write(to: directory.appending(path: "\(UUID().uuidString).wav"))
        #expect(try store.latest() == FailedTake(audio: Data([1]), metadata: metadata))
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).count == 2)
    }

    @Test func clearingRetriedTakeKeepsNewerFailure() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let now = Date(timeIntervalSince1970: 1_000_000)
        let retried = UUID()
        let newer = FailedTakeMetadata(
            requestID: UUID(), createdAt: now, provider: .gemini, model: "gemini-transcribe-1",
            language: .polish, duration: 1
        )
        try store.save(audio: Data([9]), metadata: newer)
        try store.clear(requestID: retried)
        #expect(try store.latest(now: now)?.metadata == newer)
        try store.clear(requestID: newer.requestID)
        #expect(try store.latest(now: now) == nil)
    }

    @Test func failedTakeAudioAndMetadataStayTogetherDuringConcurrentSaves() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let now = Date()
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<30 {
                group.addTask {
                    let metadata = FailedTakeMetadata(
                        requestID: UUID(), createdAt: now, provider: .openAI, model: "\(index)",
                        language: .polish, duration: 1
                    )
                    try store.save(audio: Data("\(index)".utf8), metadata: metadata)
                    let latest = try #require(try store.latest(now: now))
                    #expect(String(data: latest.audio, encoding: .utf8) == latest.metadata.model)
                }
            }
            try await group.waitForAll()
        }
    }

    @Test func excludingActiveRequestHidesInFlightTakeWithoutDeletingIt() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let now = Date(timeIntervalSince1970: 1_000_000)
        let activeID = UUID()
        let metadata = FailedTakeMetadata(
            requestID: activeID, createdAt: now, provider: .groq, model: "whisper-large-v3",
            language: .polish, duration: 3
        )
        try store.save(audio: Data([7, 8, 9]), metadata: metadata)

        #expect(try store.latestMetadata(now: now, excluding: activeID) == nil)
        #expect(try store.latest(now: now, excluding: activeID) == nil)
        #expect(try store.latestMetadata(now: now, excluding: UUID()) == metadata)
        #expect(try store.latest(now: now) == FailedTake(audio: Data([7, 8, 9]), metadata: metadata))
    }

    @Test func cancellingRequestClearsMatchingTakeBlocksLateSaveAndKeepsNewerTake() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try FailedTakeStore(directory: directory)
        let now = Date(timeIntervalSince1970: 1_000_000)

        let first = FailedTakeMetadata(
            requestID: UUID(), createdAt: now, provider: .groq, model: "whisper-large-v3",
            language: .polish, duration: 1
        )
        try store.save(audio: Data([1]), metadata: first)
        try store.cancel(requestID: first.requestID)
        #expect(try store.latest(now: now) == nil)

        try store.save(audio: Data([1]), metadata: first)
        #expect(try store.latest(now: now) == nil)

        let cancelledBeforeSave = FailedTakeMetadata(
            requestID: UUID(), createdAt: now.addingTimeInterval(5), provider: .openAI, model: "gpt-transcribe",
            language: .polish, duration: 2
        )
        try store.cancel(requestID: cancelledBeforeSave.requestID)
        try store.save(audio: Data([2]), metadata: cancelledBeforeSave)
        #expect(try store.latest(now: now) == nil)

        let newer = FailedTakeMetadata(
            requestID: UUID(), createdAt: now.addingTimeInterval(10), provider: .deepgram, model: "nova-3",
            language: .polish, duration: 3
        )
        try store.save(audio: Data([3]), metadata: newer)
        try store.cancel(requestID: UUID())
        #expect(try store.latest(now: now) == FailedTake(audio: Data([3]), metadata: newer))
    }
}
