import Foundation
import os
import Testing
@testable import VoiceBarKit

struct DictationPipelineTests {
    private let payload = AudioPayload.wav(samples: [Int16](repeating: 1, count: 1_600))

    private func withStore(_ body: (SettingsStore) async throws -> Void) async throws {
        let suite = "VoiceBarKitTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        store.update {
            $0.transcriptionProvider = .groq
            $0.enhancementEnabled = true
            $0.enhancementProvider = .openAI
        }
        try await body(store)
    }

    private func secrets() throws -> InMemorySecretStore {
        let secrets = InMemorySecretStore()
        try secrets.setAPIKey("groq-key", for: .groq)
        try secrets.setAPIKey("openai-key", for: .openAI)
        return secrets
    }

    private func server(onTranscription: @escaping @Sendable () -> Void = {}) -> MockServer {
        MockServer { request in
            guard request.url.path().hasSuffix("audio/transcriptions") else {
                return .json(200, #"{"choices":[{"message":{"content":"Dzień dobry."}}]}"#)
            }
            onTranscription()
            return .json(200, #"{"text":"dzień dobry"}"#)
        }
    }

    private func run(_ store: SettingsStore, on server: MockServer) async throws -> DictationOutcome {
        let pipeline = DictationPipeline(secrets: try secrets(), settingsStore: store, session: server.session)
        return await pipeline.run(payload: payload, provider: .groq, model: "whisper-large-v3", settings: store.load())
    }

    @Test func nothingIsSentWithoutConsent() async throws {
        try await withStore { store in
            let server = server()
            let outcome = try await run(store, on: server)
            #expect(outcome == .failure(.sharingNotAllowed(.groq)))
            #expect(server.requests.isEmpty)
        }
    }

    @Test func consentedProvidersTranscribeAndEnhance() async throws {
        try await withStore { store in
            store.update { $0.sharingConsents = [.groq, .openAI] }
            let server = server()
            let outcome = try await run(store, on: server)
            #expect(outcome == .success(text: "Dzień dobry.", rawText: "dzień dobry", enhanced: true))
            #expect(server.requests.count == 2)
        }
    }

    @Test func textStaysOnDeviceWithoutConsentForTheEnhancer() async throws {
        try await withStore { store in
            store.update { $0.sharingConsents = [.groq] }
            let server = server()
            let outcome = try await run(store, on: server)
            #expect(outcome == .success(text: "dzień dobry", rawText: "dzień dobry", enhanced: false))
            #expect(server.requests.count == 1)
        }
    }

    @Test func revokingConsentDuringTranscriptionStopsEnhancement() async throws {
        try await withStore { store in
            store.update { $0.sharingConsents = [.groq, .openAI] }
            let server = server { store.update { $0.setSharing(false, with: .openAI) } }
            let outcome = try await run(store, on: server)
            #expect(outcome == .success(text: "dzień dobry", rawText: "dzień dobry", enhanced: false))
            #expect(server.requests.count == 1)
        }
    }

    private struct Takes {
        let root = FileManager.default.temporaryDirectory.appending(path: "VoiceBarPipelineTests-\(UUID().uuidString)")
        let inFlight: FailedTakeStore
        let failed: FailedTakeStore

        init() throws {
            inFlight = try FailedTakeStore(directory: root.appending(path: "in-flight"))
            failed = try FailedTakeStore(directory: root.appending(path: "failed"))
        }

        func remove() { try? FileManager.default.removeItem(at: root) }
    }

    private func metadata(secondsAgo: TimeInterval = 0) -> FailedTakeMetadata {
        let now = Date.now.timeIntervalSinceReferenceDate.rounded(.down)
        return FailedTakeMetadata(
            requestID: UUID(), createdAt: Date(timeIntervalSinceReferenceDate: now - secondsAgo), provider: .groq, model: "whisper-large-v3",
            language: .polish, duration: payload.duration
        )
    }

    private func run(_ take: FailedTakeMetadata, _ takes: Takes, on server: MockServer, _ store: SettingsStore) async throws -> DictationOutcome {
        store.update {
            $0.enhancementEnabled = false
            $0.sharingConsents = [.groq]
        }
        let pipeline = DictationPipeline(secrets: try secrets(), settingsStore: store, session: server.session)
        return await pipeline.run(
            payload: payload, metadata: take, settings: store.load(), inFlight: takes.inFlight, failedTakes: takes.failed
        )
    }

    @Test func successfulDictationNeverTouchesAnEarlierFailedTake() async throws {
        let takes = try Takes()
        defer { takes.remove() }
        let earlier = metadata(secondsAgo: 60)
        try takes.failed.save(audio: Data([9]), metadata: earlier)
        let current = metadata()
        let onDisk = OSAllocatedUnfairLock<FailedTake?>(initialState: nil)
        let visible = OSAllocatedUnfairLock<FailedTakeMetadata?>(initialState: nil)
        let server = server {
            onDisk.withLock { $0 = try? takes.inFlight.latest() }
            visible.withLock { $0 = try? takes.failed.latestMetadata() }
        }
        try await withStore { store in
            let outcome = try await run(current, takes, on: server, store)
            #expect(outcome == .success(text: "dzień dobry", rawText: "dzień dobry", enhanced: false))
        }
        #expect(onDisk.withLock { $0 } == FailedTake(audio: payload.data, metadata: current))
        #expect(visible.withLock { $0 } == earlier)
        #expect(try takes.inFlight.latest() == nil)
        #expect(try takes.failed.latest() == FailedTake(audio: Data([9]), metadata: earlier))
    }

    @Test func failedDictationMovesToTheFailedTakes() async throws {
        let takes = try Takes()
        defer { takes.remove() }
        let current = metadata()
        try await withStore { store in
            let outcome = try await run(current, takes, on: .replying(.json(500, #"{"error":{"message":"down"}}"#)), store)
            #expect(outcome == .failure(.server(status: 500, message: "down")))
        }
        #expect(try takes.inFlight.latest() == nil)
        #expect(try takes.failed.latest() == FailedTake(audio: payload.data, metadata: current))
    }

    @Test func cancelledDictationIsErasedAndKeepsAnEarlierFailedTake() async throws {
        let takes = try Takes()
        defer { takes.remove() }
        let earlier = metadata(secondsAgo: 60)
        try takes.failed.save(audio: Data([9]), metadata: earlier)
        try await withStore { store in
            let outcome = try await run(metadata(), takes, on: .replying(.failure(.cancelled)), store)
            #expect(outcome == .failure(.cancelled))
        }
        #expect(try takes.inFlight.latest() == nil)
        #expect(try takes.failed.latestMetadata() == earlier)
    }

    @Test func dictationCancelledBeforeItStartsIsNeitherSavedNorSent() async throws {
        let takes = try Takes()
        defer { takes.remove() }
        try await withStore { store in
            let server = server()
            let (gate, open) = AsyncStream.makeStream(of: Void.self)
            let take = metadata()
            let task = Task {
                for await _ in gate {}
                return try await run(take, takes, on: server, store)
            }
            task.cancel()
            open.finish()
            let outcome = try await task.value
            #expect(outcome == .failure(.cancelled))
            #expect(server.requests.isEmpty)
        }
        #expect(try takes.inFlight.latest() == nil)
        #expect(try takes.failed.latest() == nil)
    }

    @Test func takeLeftByATerminatedAppIsRecoveredOnce() throws {
        let takes = try Takes()
        defer { takes.remove() }
        let left = metadata()
        try takes.failed.save(audio: Data([9]), metadata: metadata(secondsAgo: 60))
        try takes.inFlight.save(audio: payload.data, metadata: left)
        try takes.failed.recover(from: takes.inFlight)
        #expect(try takes.failed.latest() == FailedTake(audio: payload.data, metadata: left))
        #expect(try takes.inFlight.latest() == nil)

        try takes.failed.clear()
        try takes.failed.recover(from: takes.inFlight)
        #expect(try takes.failed.latest() == nil)
    }
}
