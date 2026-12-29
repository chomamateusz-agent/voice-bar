import Foundation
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
}
