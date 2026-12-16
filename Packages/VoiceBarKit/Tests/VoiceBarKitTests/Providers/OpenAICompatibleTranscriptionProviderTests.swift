import Foundation
import Testing
@testable import VoiceBarKit

struct OpenAICompatibleTranscriptionProviderTests {
    private let audio = AudioPayload(data: Data([0x52, 0x49, 0x46, 0x46]), duration: 1.5)

    private func provider(_ id: ProviderID, model: String, server: MockServer) -> OpenAICompatibleTranscriptionProvider {
        OpenAICompatibleTranscriptionProvider(
            id: id,
            configuration: ProviderConfiguration(apiKey: "sk-test", model: model, session: server.session)
        )
    }

    @Test func openAIRequestIsMultipartWithModelLanguageAndFile() async throws {
        let server = MockServer.replying(.json(200, #"{"text":"  Dzień dobry. "}"#))
        let transcript = try await provider(.openAI, model: "gpt-4o-transcribe", server: server)
            .transcribe(audio: audio, language: .polish)

        #expect(transcript.text == "Dzień dobry.")
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == "https://api.openai.com/v1/audio/transcriptions")
        #expect(request.method == "POST")
        #expect(request.header("Authorization") == "Bearer sk-test")
        #expect(request.header("Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        #expect(request.bodyString.contains("name=\"model\"\r\n\r\ngpt-4o-transcribe\r\n"))
        #expect(request.bodyString.contains("name=\"language\"\r\n\r\npl\r\n"))
        #expect(request.bodyString.contains("name=\"response_format\"\r\n\r\njson\r\n"))
        #expect(request.bodyString.contains("name=\"file\"; filename=\"audio.wav\"\r\nContent-Type: audio/wav"))
    }

    @Test func gptTranscribeUsesLanguageList() async throws {
        let server = MockServer.replying(.json(200, #"{"text":"ok"}"#))
        _ = try await provider(.openAI, model: "gpt-transcribe", server: server).transcribe(audio: audio, language: .polish)
        let body = try #require(server.lastRequest).bodyString
        #expect(body.contains("name=\"languages[]\"\r\n\r\npl\r\n"))
        #expect(!body.contains("name=\"language\""))
    }

    @Test func autoLanguageOmitsLanguageField() async throws {
        let server = MockServer.replying(.json(200, #"{"text":"hello"}"#))
        _ = try await provider(.groq, model: "whisper-large-v3-turbo", server: server).transcribe(audio: audio, language: .auto)
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == "https://api.groq.com/openai/v1/audio/transcriptions")
        #expect(!request.bodyString.contains("name=\"language\""))
    }

    @Test(arguments: [
        (401, TranscriptionError.unauthorized("Incorrect API key provided")),
        (429, TranscriptionError.rateLimited("Incorrect API key provided")),
        (400, TranscriptionError.invalidRequest("Incorrect API key provided")),
        (503, TranscriptionError.server(status: 503, message: "Incorrect API key provided")),
    ])
    func httpErrorsMapToTranscriptionErrors(status: Int, expected: TranscriptionError) async {
        let server = MockServer.replying(.json(status, #"{"error":{"message":"Incorrect API key provided","type":"invalid_request_error"}}"#))
        await #expect(throws: expected) {
            try await provider(.openAI, model: "whisper-1", server: server).transcribe(audio: audio, language: .polish)
        }
    }

    @Test func emptyTextIsAnError() async {
        let server = MockServer.replying(.json(200, #"{"text":"   "}"#))
        await #expect(throws: TranscriptionError.emptyTranscript) {
            try await provider(.openAI, model: "whisper-1", server: server).transcribe(audio: audio, language: .polish)
        }
    }

    @Test func timeoutMapsToTimeout() async {
        let server = MockServer.replying(.failure(.timedOut))
        await #expect(throws: TranscriptionError.timeout) {
            try await provider(.groq, model: "whisper-large-v3", server: server).transcribe(audio: audio, language: .polish)
        }
    }

    @Test func testConnectionCallsModelsEndpoint() async throws {
        let server = MockServer.replying(.json(200, #"{"data":[]}"#))
        try await provider(.groq, model: "whisper-large-v3", server: server).testConnection()
        let request = try #require(server.lastRequest)
        #expect(request.url.absoluteString == "https://api.groq.com/openai/v1/models")
        #expect(request.method == "GET")
        #expect(request.header("Authorization") == "Bearer sk-test")
    }
}
