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

    private func temporaryFailedTakes() throws -> (FailedTakeStore, URL) {
        let dir = FileManager.default.temporaryDirectory.appending(path: "VoiceBarPipelineTests-\(UUID().uuidString)")
        return (try FailedTakeStore(directory: dir), dir)
    }

    @Test func takeIsPersistedBeforeFirstRequestHiddenWhileInFlightAndClearedOnSuccess() async throws {
        let (failedTakes, dir) = try temporaryFailedTakes()
        defer { try? FileManager.default.removeItem(at: dir) }
        try await withStore { store in
            store.update {
                $0.enhancementEnabled = false
                $0.sharingConsents = [.groq]
            }
            let requestID = UUID()
            let createdAt = Date(timeIntervalSince1970: 2_000_000)
            let metadata = FailedTakeMetadata(
                requestID: requestID, createdAt: createdAt, provider: .groq,
                model: "whisper-large-v3", language: .polish, duration: payload.duration
            )
            let lock = OSAllocatedUnfairLock(initialState: (savedDuringRequest: false, hiddenDuringRequest: false))
            let server = server {
                let stored = try? failedTakes.latestMetadata(now: createdAt)
                let visible = try? failedTakes.latestMetadata(now: createdAt, excluding: requestID)
                lock.withLock {
                    $0.savedDuringRequest = (stored == metadata)
                    $0.hiddenDuringRequest = (visible == nil)
                }
            }
            let pipeline = DictationPipeline(secrets: try secrets(), settingsStore: store, session: server.session)
            let outcome = await pipeline.run(
                payload: payload, metadata: metadata, provider: .groq, model: "whisper-large-v3",
                settings: store.load(), failedTakes: failedTakes
            )
            #expect(outcome == .success(text: "dzień dobry", rawText: "dzień dobry", enhanced: false))
            let observed = lock.withLock { $0 }
            #expect(observed.savedDuringRequest)
            #expect(observed.hiddenDuringRequest)
            #expect(try failedTakes.latestMetadata(now: createdAt) == nil)
        }
    }

    @Test func takeRemainsSavedOnProviderFailureAndIsClearedOnCancelWithoutDeletingNewerTake() async throws {
        let (failedTakes, dir) = try temporaryFailedTakes()
        defer { try? FileManager.default.removeItem(at: dir) }
        try await withStore { store in
            store.update {
                $0.enhancementEnabled = false
                $0.sharingConsents = [.groq]
            }
            let t0 = Date(timeIntervalSince1970: 2_000_000)
            let failedMeta = FailedTakeMetadata(
                requestID: UUID(), createdAt: t0, provider: .groq,
                model: "whisper-large-v3", language: .polish, duration: payload.duration
            )
            let failingServer = MockServer.replying(.json(500, #"{"error":{"message":"down"}}"#))
            let failingPipeline = DictationPipeline(secrets: try secrets(), settingsStore: store, session: failingServer.session)
            let failedOutcome = await failingPipeline.run(
                payload: payload, metadata: failedMeta, provider: .groq, model: "whisper-large-v3",
                settings: store.load(), failedTakes: failedTakes
            )
            #expect(failedOutcome == .failure(.server(status: 500, message: "down")))
            #expect(try failedTakes.latest(now: t0) == FailedTake(audio: payload.data, metadata: failedMeta))

            let cancelledMeta = FailedTakeMetadata(
                requestID: UUID(), createdAt: t0.addingTimeInterval(10), provider: .groq,
                model: "whisper-large-v3", language: .polish, duration: payload.duration
            )
            let cancelledServer = MockServer.replying(.failure(.cancelled))
            let cancelledPipeline = DictationPipeline(secrets: try secrets(), settingsStore: store, session: cancelledServer.session)
            let cancelledOutcome = await cancelledPipeline.run(
                payload: payload, metadata: cancelledMeta, provider: .groq, model: "whisper-large-v3",
                settings: store.load(), failedTakes: failedTakes
            )
            #expect(cancelledOutcome == .failure(.cancelled))
            #expect(try failedTakes.latestMetadata(now: t0.addingTimeInterval(10)) == nil)

            let newerMeta = FailedTakeMetadata(
                requestID: UUID(), createdAt: t0.addingTimeInterval(30), provider: .groq,
                model: "whisper-large-v3", language: .polish, duration: payload.duration
            )
            let olderMeta = FailedTakeMetadata(
                requestID: UUID(), createdAt: t0.addingTimeInterval(20), provider: .groq,
                model: "whisper-large-v3", language: .polish, duration: payload.duration
            )
            try failedTakes.save(audio: Data([9, 9]), metadata: newerMeta)
            let olderSuccessPipeline = DictationPipeline(secrets: try secrets(), settingsStore: store, session: server().session)
            let olderOutcome = await olderSuccessPipeline.run(
                payload: payload, metadata: olderMeta, provider: .groq, model: "whisper-large-v3",
                settings: store.load(), failedTakes: failedTakes
            )
            #expect(olderOutcome == .success(text: "dzień dobry", rawText: "dzień dobry", enhanced: false))
            #expect(try failedTakes.latest(now: t0.addingTimeInterval(30)) == FailedTake(audio: Data([9, 9]), metadata: newerMeta))

            let olderFailOutcome = await failingPipeline.run(
                payload: payload, metadata: olderMeta, provider: .groq, model: "whisper-large-v3",
                settings: store.load(), failedTakes: failedTakes
            )
            #expect(olderFailOutcome == .failure(.server(status: 500, message: "down")))
            #expect(try failedTakes.latest(now: t0.addingTimeInterval(30)) == FailedTake(audio: Data([9, 9]), metadata: newerMeta))
        }
    }

    @Test func oversizedGeminiTakeFailsBeforeSendingAndStaysInFailedTakeStoreForRetry() async throws {
        let (failedTakes, dir) = try temporaryFailedTakes()
        defer { try? FileManager.default.removeItem(at: dir) }
        try await withStore { store in
            store.update {
                $0.transcriptionProvider = .gemini
                $0.enhancementEnabled = false
                $0.sharingConsents = [.gemini]
            }
            let secrets = try secrets()
            try secrets.setAPIKey("gemini-key", for: .gemini)
            let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"text":"ok"}]}}]}"#))
            let tenMinuteWAV = AudioPayload(data: Data(repeating: 0, count: 44 + 10 * 60 * 16_000 * 2), duration: 600)
            let now = Date(timeIntervalSince1970: 2_000_000)
            let metadata = FailedTakeMetadata(
                requestID: UUID(), createdAt: now, provider: .gemini,
                model: "gemini-transcribe-1", language: .polish, duration: 600
            )
            let pipeline = DictationPipeline(secrets: secrets, settingsStore: store, session: server.session)
            let outcome = await pipeline.run(
                payload: tenMinuteWAV, metadata: metadata, provider: .gemini, model: "gemini-transcribe-1",
                settings: store.load(), failedTakes: failedTakes
            )
            #expect(outcome == .failure(.payloadTooLarge(.gemini)))
            #expect(server.requests.isEmpty)
            #expect(try failedTakes.latestMetadata(now: now) == metadata)
        }
    }
}
