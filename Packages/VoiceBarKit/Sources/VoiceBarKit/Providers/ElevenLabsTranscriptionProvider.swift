import Foundation

public struct ElevenLabsTranscriptionProvider: TranscriptionProvider {
    public let id: ProviderID = .elevenLabs
    private let configuration: ProviderConfiguration
    private let http: HTTPClient

    public init(configuration: ProviderConfiguration) {
        self.configuration = configuration
        self.http = HTTPClient(session: configuration.session, timeout: configuration.timeout)
    }

    public func transcribe(audio: AudioPayload, language: TranscriptionLanguage) async throws -> Transcript {
        var form = MultipartFormData()
        form.addField(name: "model_id", value: configuration.model)
        if let code = language.isoCode {
            form.addField(name: "language_code", value: code)
        }
        form.addFile(name: "file", fileName: audio.fileName, mimeType: audio.mimeType, data: audio.data)

        var request = authorizedRequest(path: "speech-to-text", method: "POST")
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = form.finalized()
        let data = try await http.sendExpectingSuccess(request, redacting: configuration.apiKey)
        guard let response = try? JSONDecoder().decode(TranscriptionResponse.self, from: data) else {
            throw TranscriptionError.invalidResponse
        }
        let text = response.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriptionError.emptyTranscript }
        return Transcript(text: text, languageCode: response.language_code ?? language.isoCode)
    }

    public func testConnection() async throws {
        _ = try await http.sendExpectingSuccess(
            authorizedRequest(path: "models", method: "GET"), redacting: configuration.apiKey
        )
    }

    private func authorizedRequest(path: String, method: String) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://api.elevenlabs.io/v1")!.appending(path: path))
        request.httpMethod = method
        request.setValue(configuration.apiKey, forHTTPHeaderField: "xi-api-key")
        return request
    }

    private struct TranscriptionResponse: Decodable {
        let text: String
        let language_code: String?
    }
}
