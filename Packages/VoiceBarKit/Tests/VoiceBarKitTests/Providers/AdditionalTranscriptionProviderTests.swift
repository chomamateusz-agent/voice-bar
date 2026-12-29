import Foundation
import Testing
@testable import VoiceBarKit

private let sampleAudio = AudioPayload(data: Data([0x52, 0x49, 0x46, 0x46, 0x00, 0xFF]), duration: 1.5)

private func makeProvider(_ id: ProviderID, model: String? = nil, server: MockServer) -> any TranscriptionProvider {
    TranscriptionProviders.make(id, configuration: ProviderConfiguration(
        apiKey: "provider-test-key", model: model ?? ModelCatalog.defaultTranscriptionModel(for: id), session: server.session
    ))
}

struct ElevenLabsTranscriptionProviderTests {
    @Test(arguments: TranscriptionLanguage.allCases)
    func multipartRequestAndLanguage(language: TranscriptionLanguage) async throws {
        let server = MockServer.replying(.json(200, #"{"text":"  Dzień dobry. \n","language_code":"pl"}"#))
        let transcript = try await makeProvider(.elevenLabs, model: "scribe_v3", server: server)
            .transcribe(audio: sampleAudio, language: language)
        #expect(transcript == Transcript(text: "Dzień dobry.", languageCode: "pl"))
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == "https://api.elevenlabs.io/v1/speech-to-text")
        #expect(request.method == "POST")
        #expect(request.header("xi-api-key") == "provider-test-key")
        #expect(request.header("Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        #expect(request.bodyString.contains("name=\"model_id\"\r\n\r\nscribe_v3\r\n"))
        #expect(request.bodyString.contains("name=\"file\"; filename=\"audio.wav\"\r\nContent-Type: audio/wav"))
        #expect(request.body.range(of: sampleAudio.data) != nil)
        if let code = language.isoCode {
            #expect(request.bodyString.contains("name=\"language_code\"\r\n\r\n\(code)\r\n"))
        } else {
            #expect(!request.bodyString.contains("name=\"language_code\""))
        }
    }

    @Test func validationArrayExtractsReadableMessage() async {
        let server = MockServer.replying(.json(422, #"{"detail":[{"loc":["body","file"],"msg":"Nieprawidłowy plik","type":"value_error"}]}"#))
        await #expect(throws: TranscriptionError.invalidRequest("Nieprawidłowy plik")) {
            try await makeProvider(.elevenLabs, server: server).transcribe(audio: sampleAudio, language: .polish)
        }
    }

    @Test func missingResponseLanguageFallsBackToRequest() async throws {
        let server = MockServer.replying(.json(200, #"{"text":"hello"}"#))
        let result = try await makeProvider(.elevenLabs, server: server).transcribe(audio: sampleAudio, language: .english)
        #expect(result.languageCode == "en")
    }
}

struct DeepgramTranscriptionProviderTests {
    @Test(arguments: TranscriptionLanguage.allCases)
    func rawAudioRequestAndLanguage(language: TranscriptionLanguage) async throws {
        let server = MockServer.replying(.json(200, #"{"results":{"channels":[{"alternatives":[{"transcript":"  Pierwszy kanał. \n"},{"transcript":"Inna wersja"}]},{"alternatives":[{"transcript":"Drugi kanał"}]}]}}"#))
        let transcript = try await makeProvider(.deepgram, model: "nova-3", server: server)
            .transcribe(audio: sampleAudio, language: language)
        #expect(transcript == Transcript(text: "Pierwszy kanał.", languageCode: language.isoCode))
        let request = try #require(server.lastRequest)
        #expect(request.url.scheme == "https")
        #expect(request.url.host == "api.deepgram.com")
        #expect(request.url.path == "/v1/listen")
        #expect(request.method == "POST")
        #expect(request.header("Authorization") == "Token provider-test-key")
        #expect(request.header("Content-Type") == "audio/wav")
        #expect(request.body == sampleAudio.data)
        #expect(request.queryItems["model"] == "nova-3")
        #expect(request.queryItems["smart_format"] == "true")
        #expect(request.queryItems["punctuate"] == "true")
        if let code = language.isoCode {
            #expect(request.queryItems["language"] == code)
            #expect(request.queryItems["detect_language"] == nil)
        } else {
            #expect(request.queryItems["language"] == nil)
            #expect(request.queryItems["detect_language"] == "true")
        }
    }

    @Test func modelIsEncodedAsAQueryValue() async throws {
        let server = MockServer.replying(.json(200, #"{"results":{"channels":[{"alternatives":[{"transcript":"ok"}]}]}}"#))
        _ = try await makeProvider(.deepgram, model: "custom&language=en", server: server)
            .transcribe(audio: sampleAudio, language: .polish)
        let request = try #require(server.lastRequest)
        #expect(request.queryItems["model"] == "custom&language=en")
        #expect(request.queryItems["language"] == "pl")
    }
}

struct GeminiTranscriptionProviderTests {
    @Test(arguments: ["gemini-transcribe-1", "gemini-4-hydrogen", "gemini-3.8-flash"], TranscriptionLanguage.allCases)
    func inlineAudioRequestAndLanguage(model: String, language: TranscriptionLanguage) async throws {
        let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"text":"  Zwykła transkrypcja. \n"}]}}]}"#))
        let transcript = try await makeProvider(.gemini, model: model, server: server)
            .transcribe(audio: sampleAudio, language: language)
        #expect(transcript == Transcript(text: "Zwykła transkrypcja.", languageCode: language.isoCode))
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")
        #expect(!request.url.absoluteString.contains("provider-test-key"))
        #expect(request.url.query == nil)
        #expect(request.method == "POST")
        #expect(request.header("x-goog-api-key") == "provider-test-key")
        #expect(request.header("Content-Type") == "application/json")
        let body = try #require(JSONSerialization.jsonObject(with: request.body) as? [String: Any])
        let contents = try #require(body["contents"] as? [[String: Any]])
        let parts = try #require(contents.first?["parts"] as? [[String: Any]])
        let instruction = try #require(parts.first?["text"] as? String)
        #expect(instruction.contains("dosłownie"))
        #expect(instruction.contains("wyłącznie transkrypcję"))
        #expect(instruction.contains(language == .auto ? "wykrytym języku" : language.displayName))
        let inline = try #require(parts.last?["inlineData"] as? [String: String])
        #expect(inline["mimeType"] == "audio/wav")
        #expect(inline["data"] == sampleAudio.data.base64EncodedString())
        let config = try #require(body["generationConfig"] as? [String: Any])
        #expect(config["temperature"] as? Int == 0)
        if model.hasPrefix("gemini-transcribe") {
            let transcriptionConfig = try #require(config["audioTranscriptionConfig"] as? [String: [String]])
            #expect(transcriptionConfig == ["languageCodes": language.isoCode.map { [$0] } ?? []])
        } else {
            #expect(config["audioTranscriptionConfig"] == nil)
        }
    }

    @Test func dedicatedModelPrefersAudioTranscriptionAndAcceptsSnakeCase() async throws {
        let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"text":"Nie wybieraj tego"},{"audioTranscription":{"text":" Pierwsza "}},{"audio_transcription":{"text":" część. "}}]}},{"content":{"parts":[{"text":"Inny kandydat"}]}}]}"#))
        let result = try await makeProvider(.gemini, server: server).transcribe(audio: sampleAudio, language: .polish)
        #expect(result.text == "Pierwsza część.")
    }

    @Test func generalModelConcatenatesTextAndIgnoresInlineDataInEitherCasing() async throws {
        let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"text":" Pierwsza "},{"inlineData":{"mimeType":"audio/wav","data":"AA=="}},{"inline_data":{"mime_type":"audio/wav","data":"AA=="}},{"text":"część. "},{"audioTranscription":{"text":"Nie wybieraj tego"}}]}}]}"#))
        let result = try await makeProvider(.gemini, model: "gemini-4-hydrogen", server: server)
            .transcribe(audio: sampleAudio, language: .polish)
        #expect(result.text == "Pierwsza część.")
    }

    @Test func emptyAudioTranscriptionFallsBackToText() async throws {
        let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"audioTranscription":{"text":"  "}},{"text":"Tekst zastępczy"}]}}]}"#))
        let result = try await makeProvider(.gemini, server: server).transcribe(audio: sampleAudio, language: .auto)
        #expect(result == Transcript(text: "Tekst zastępczy"))
    }

    @Test func tenMinuteRecordingExceedsInlineLimitAndFailsBeforeSending() async {
        let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"text":"ok"}]}}]}"#))
        let tenMinuteWAV = AudioPayload(data: Data(repeating: 0, count: 44 + 10 * 60 * 16_000 * 2), duration: 600)
        await #expect(throws: TranscriptionError.payloadTooLarge(.gemini)) {
            try await makeProvider(.gemini, server: server).transcribe(audio: tenMinuteWAV, language: .polish)
        }
        #expect(server.requests.isEmpty)
        let message = TranscriptionError.payloadTooLarge(.gemini).userMessage
        #expect(message.contains("Google Gemini"))
        #expect(message.contains("20 MB"))
        #expect(message.contains("Historii"))
    }

    @Test func inlineLimitChecksTotalSerializedJSONSize() async throws {
        let server = MockServer.replying(.json(200, #"{"candidates":[{"content":{"parts":[{"text":"ok"}]}}]}"#))
        let config = ProviderConfiguration(apiKey: "provider-test-key", model: "gemini-transcribe-1", session: server.session)
        let tinyAudio = AudioPayload(data: Data(repeating: 1, count: 30), duration: 0.5)
        let rejecting = GeminiTranscriptionProvider(configuration: config, maxInlineRequestBytes: 250)
        await #expect(throws: TranscriptionError.payloadTooLarge(.gemini)) {
            try await rejecting.transcribe(audio: tinyAudio, language: .polish)
        }
        #expect(server.requests.isEmpty)

        let accepting = GeminiTranscriptionProvider(configuration: config, maxInlineRequestBytes: 1_000)
        let transcript = try await accepting.transcribe(audio: tinyAudio, language: .polish)
        #expect(transcript.text == "ok")
        #expect(server.requests.count == 1)
    }
}

struct TranscriptionProvidersTests {
    private static let additionalIDs: [ProviderID] = [.elevenLabs, .deepgram, .gemini]

    @Test(arguments: ProviderID.allCases)
    func factoryPreservesProviderID(id: ProviderID) {
        let configuration = ProviderConfiguration(apiKey: "test-key", model: ModelCatalog.defaultTranscriptionModel(for: id))
        let provider = TranscriptionProviders.make(id, configuration: configuration)
        #expect(provider.id == id)
        #expect(provider.models == ModelCatalog.transcriptionModels(for: id))
    }

    @Test(arguments: additionalIDs, [401, 429, 400, 422, 500])
    func errorMapping(id: ProviderID, status: Int) async {
        let body: String
        switch id {
        case .elevenLabs: body = #"{"detail":{"status":"rejected","message":"Żądanie odrzucone"}}"#
        case .deepgram: body = #"{"err_code":"REJECTED","err_msg":"Żądanie odrzucone","request_id":"test"}"#
        default: body = #"{"error":{"code":400,"message":"Żądanie odrzucone","status":"INVALID_ARGUMENT"}}"#
        }
        let server = MockServer.replying(.json(status, body))
        let expected: TranscriptionError
        switch status {
        case 401: expected = .unauthorized("Żądanie odrzucone")
        case 429: expected = .rateLimited("Żądanie odrzucone")
        case 400, 422: expected = .invalidRequest("Żądanie odrzucone")
        default: expected = .server(status: status, message: "Żądanie odrzucone")
        }
        await #expect(throws: expected) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .polish)
        }
    }

    @Test(arguments: additionalIDs)
    func emptyTranscript(id: ProviderID) async {
        let body: String
        switch id {
        case .elevenLabs: body = #"{"text":" \n "}"#
        case .deepgram: body = #"{"results":{"channels":[{"alternatives":[{"transcript":" \n "}]}]}}"#
        default: body = #"{"candidates":[{"content":{"parts":[{"audioTranscription":{"text":" \n "}}]}}]}"#
        }
        let server = MockServer.replying(.json(200, body))
        await #expect(throws: TranscriptionError.emptyTranscript) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .auto)
        }
    }

    @Test(arguments: additionalIDs, ["{}", "not json"])
    func malformedResponse(id: ProviderID, body: String) async {
        let server = MockServer.replying(.json(200, body))
        await #expect(throws: TranscriptionError.invalidResponse) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .polish)
        }
    }

    @Test(arguments: additionalIDs)
    func testConnectionEndpoint(id: ProviderID) async throws {
        let server = MockServer.replying(.json(200, "{}"))
        try await makeProvider(id, server: server).testConnection()
        let request = try #require(server.lastRequest)
        #expect(request.method == "GET")
        #expect(request.body.isEmpty)
        switch id {
        case .elevenLabs:
            #expect(request.url.absoluteString == "https://api.elevenlabs.io/v1/models")
            #expect(request.header("xi-api-key") == "provider-test-key")
        case .deepgram:
            #expect(request.url.absoluteString == "https://api.deepgram.com/v1/projects")
            #expect(request.header("Authorization") == "Token provider-test-key")
        default:
            #expect(request.url.absoluteString == "https://generativelanguage.googleapis.com/v1beta/models")
            #expect(request.header("x-goog-api-key") == "provider-test-key")
        }
    }

    @Test(arguments: additionalIDs)
    func connectionErrorsAreMappedAndSecretsRedacted(id: ProviderID) async {
        let server = MockServer.replying(.json(401, #"{"message":"Odrzucono provider-test-key"}"#))
        await #expect(throws: TranscriptionError.unauthorized("Odrzucono [ukryto]")) {
            try await makeProvider(id, server: server).testConnection()
        }
    }

    @Test(arguments: additionalIDs)
    func transcriptionErrorsRedactSecrets(id: ProviderID) async {
        let server = MockServer.replying(.json(400, #"{"message":"Odrzucono provider-test-key"}"#))
        await #expect(throws: TranscriptionError.invalidRequest("Odrzucono [ukryto]")) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .polish)
        }
    }

    @Test(arguments: additionalIDs)
    func secretsAreRedactedBeforeMessageTruncation(id: ProviderID) async throws {
        let prefix = String(repeating: "x", count: 295)
        let data = try JSONSerialization.data(withJSONObject: ["message": prefix + "provider-test-key"])
        let server = MockServer.replying(.response(status: 400, body: data))
        await #expect(throws: TranscriptionError.invalidRequest(String((prefix + "[ukryto]").prefix(300)))) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .polish)
        }
    }

    @Test(arguments: additionalIDs)
    func timeoutMapsToTimeout(id: ProviderID) async {
        let server = MockServer.replying(.failure(.timedOut))
        await #expect(throws: TranscriptionError.timeout) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .polish)
        }
    }

    @Test(arguments: [
        (ProviderID.deepgram, #"{"results":{"channels":[]}}"#),
        (ProviderID.deepgram, #"{"results":{"channels":[{"alternatives":[]}]}}"#),
        (ProviderID.gemini, #"{"candidates":[]}"#),
        (ProviderID.gemini, #"{"candidates":[{"finishReason":"SAFETY"}]}"#),
    ])
    func missingTranscriptStructureIsInvalid(id: ProviderID, body: String) async {
        let server = MockServer.replying(.json(200, body))
        await #expect(throws: TranscriptionError.invalidResponse) {
            try await makeProvider(id, server: server).transcribe(audio: sampleAudio, language: .auto)
        }
    }
}
