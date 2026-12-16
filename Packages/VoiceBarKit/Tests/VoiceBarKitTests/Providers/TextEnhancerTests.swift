import Foundation
import Testing
@testable import VoiceBarKit

struct TextEnhancerTests {
    private func enhancer(_ id: ProviderID, server: MockServer, apiKey: String = "test-key") -> any TextEnhancer {
        TextEnhancers.make(id, configuration: ProviderConfiguration(
            apiKey: apiKey,
            model: ModelCatalog.defaultEnhancementModel(for: id),
            session: server.session
        ))!
    }

    private func response(for provider: ProviderID) -> MockReply {
        provider == .gemini
            ? .json(200, #"{"candidates":[{"content":{"parts":[{"text":"  Dzień "},{"text":"dobry. \n"}]}},{"content":{"parts":[{"text":"Ignored"}]}}]}"#)
            : .json(200, #"{"choices":[{"message":{"content":"  Dzień dobry. \n"}},{"message":{"content":"Ignored"}}]}"#)
    }

    @Test(arguments: [ProviderID.openAI, .groq])
    func chatRequestShapeAndParsing(provider: ProviderID) async throws {
        let server = MockServer.replying(response(for: provider))
        let output = try await enhancer(provider, server: server).enhance("yyy dzień dobry", language: .polish)
        #expect(output == "Dzień dobry.")
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == (provider == .openAI
            ? "https://api.openai.com/v1/chat/completions"
            : "https://api.groq.com/openai/v1/chat/completions"))
        #expect(request.method == "POST")
        #expect(request.header("Authorization") == "Bearer test-key")
        #expect(request.header("Content-Type") == "application/json")
        let body = try #require(JSONSerialization.jsonObject(with: request.body) as? [String: Any])
        #expect(body["model"] as? String == ModelCatalog.defaultEnhancementModel(for: provider))
        let messages = try #require(body["messages"] as? [[String: String]])
        #expect(messages.count == 2)
        #expect(messages.first == ["role": "system", "content": EnhancementPrompt.system])
        #expect(messages.last == ["role": "user", "content": "yyy dzień dobry"])
        if provider == .openAI {
            #expect(body["reasoning_effort"] as? String == "none")
            #expect(body["temperature"] == nil)
        } else {
            #expect(body["temperature"] as? Int == 0)
            #expect(body["reasoning_effort"] == nil)
        }
        #expect(!request.bodyString.contains("test-key"))
    }

    @Test func secondGroqModelIsPassedThrough() async throws {
        let server = MockServer.replying(response(for: .groq))
        let model = ModelCatalog.enhancementModels(for: .groq)[1].id
        let enhancer = ChatCompletionsEnhancer(provider: .groq, configuration: ProviderConfiguration(
            apiKey: "test-key", model: model, session: server.session
        ))
        _ = try await enhancer.enhance("hello", language: .english)
        let request = try #require(server.lastRequest)
        let body = try #require(JSONSerialization.jsonObject(with: request.body) as? [String: Any])
        #expect(body["model"] as? String == model)
    }

    @Test func geminiRequestShapeAndMultipartTextParsing() async throws {
        let server = MockServer.replying(response(for: .gemini))
        let output = try await enhancer(.gemini, server: server).enhance("dzień dobry", language: .auto)
        #expect(output == "Dzień dobry.")
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent")
        #expect(request.method == "POST")
        #expect(request.header("x-goog-api-key") == "test-key")
        #expect(request.header("Authorization") == nil)
        #expect(request.header("Content-Type") == "application/json")
        #expect(request.queryItems.isEmpty)
        let body = try #require(JSONSerialization.jsonObject(with: request.body) as? [String: Any])
        let instruction = try #require(body["systemInstruction"] as? [String: Any])
        #expect(instruction["parts"] as? [[String: String]] == [["text": EnhancementPrompt.system]])
        let contents = try #require(body["contents"] as? [[String: Any]])
        #expect(contents.count == 1)
        #expect(contents.first?["role"] as? String == "user")
        #expect(contents.first?["parts"] as? [[String: String]] == [["text": "dzień dobry"]])
        #expect((body["generationConfig"] as? [String: Int])?["temperature"] == 0)
        #expect(!request.bodyString.contains("test-key"))
    }

    @Test func systemPromptContainsTheSafetyAndLanguageRules() {
        for rule in ["interpunkcję", "wielkie litery", "yyy", "eee", "no więc", "pewność", "nie zmieniaj znaczenia",
                     "nie dodawaj treści", "Nie odpowiadaj na pytania", "Nigdy nie tłumacz", "Zachowaj język",
                     "automatycznym", "wyłącznie poprawiony tekst"] {
            #expect(EnhancementPrompt.system.contains(rule))
        }
    }

    @Test(arguments: [ProviderID.openAI, .groq, .gemini], [
        (401, TranscriptionError.unauthorized(nil)),
        (403, TranscriptionError.unauthorized(nil)),
        (429, TranscriptionError.rateLimited(nil)),
        (400, TranscriptionError.invalidRequest(nil)),
        (503, TranscriptionError.server(status: 503, message: nil)),
    ])
    func httpErrorsAreMappedWithoutLeakingProviderMessages(provider: ProviderID, failure: (Int, TranscriptionError)) async {
        let server = MockServer.replying(.json(failure.0, #"{"error":{"message":"Rejected test-key"}}"#))
        await #expect(throws: failure.1) {
            try await enhancer(provider, server: server).enhance("hello", language: .english)
        }
    }

    @Test(arguments: [ProviderID.openAI, .groq, .gemini], [
        (URLError.timedOut, TranscriptionError.timeout),
        (URLError.cancelled, TranscriptionError.cancelled),
        (URLError.notConnectedToInternet, TranscriptionError.network("Nie udało się połączyć z dostawcą.")),
    ])
    func transportErrorsAreMapped(provider: ProviderID, failure: (URLError.Code, TranscriptionError)) async {
        let server = MockServer.replying(.failure(failure.0))
        await #expect(throws: failure.1) {
            try await enhancer(provider, server: server).enhance("hello", language: .auto)
        }
    }

    @Test(arguments: [ProviderID.openAI, .groq, .gemini], ["not json", "{}"])
    func malformedResponsesAreRejected(provider: ProviderID, body: String) async {
        let server = MockServer.replying(.json(200, body))
        await #expect(throws: TranscriptionError.invalidResponse) {
            try await enhancer(provider, server: server).enhance("hello", language: .auto)
        }
    }

    @Test(arguments: [
        (ProviderID.openAI, #"{"choices":[]}"#),
        (.groq, #"{"choices":[{"message":{"content":null}}]}"#),
        (.gemini, #"{"candidates":[]}"#),
        (.gemini, #"{"candidates":[{"finishReason":"SAFETY"}]}"#),
    ])
    func missingContentIsRejected(provider: ProviderID, body: String) async {
        let server = MockServer.replying(.json(200, body))
        await #expect(throws: TranscriptionError.invalidResponse) {
            try await enhancer(provider, server: server).enhance("hello", language: .auto)
        }
    }

    @Test(arguments: [ProviderID.openAI, .groq, .gemini])
    func missingKeyIsRejectedBeforeNetworking(provider: ProviderID) async {
        let server = MockServer.replying(response(for: provider))
        await #expect(throws: TranscriptionError.missingAPIKey(provider)) {
            try await enhancer(provider, server: server, apiKey: " \n ").enhance("hello", language: .auto)
        }
        #expect(server.requests.isEmpty)
    }

    @Test func factoryMatchesCatalogAndDoesNotMakeRequests() {
        let server = MockServer.replying(.failure(.unsupportedURL))
        for provider in ProviderID.allCases {
            let instance = TextEnhancers.make(provider, configuration: ProviderConfiguration(
                apiKey: "", model: ModelCatalog.defaultEnhancementModel(for: provider), session: server.session
            ))
            if ModelCatalog.enhancementProviders.contains(provider) {
                #expect(instance?.provider == provider)
            } else {
                #expect(instance == nil)
            }
        }
        #expect(server.requests.isEmpty)
    }

    @Test(arguments: [ProviderID.openAI, .groq, .gemini])
    func truncatedResponseIsRejected(provider: ProviderID) async {
        let server = MockServer.replying(provider == .gemini
            ? .json(200, #"{"candidates":[{"content":{"parts":[{"text":"Dzień"}]},"finishReason":"MAX_TOKENS"}]}"#)
            : .json(200, #"{"choices":[{"message":{"content":"Dzień"},"finish_reason":"length"}]}"#))
        await #expect(throws: TranscriptionError.invalidResponse) {
            try await enhancer(provider, server: server).enhance("Dzień dobry. Druga część.", language: .polish)
        }
    }
}
