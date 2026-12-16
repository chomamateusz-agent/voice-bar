import Foundation

public struct OpenAICompatibleTranscriptionProvider: TranscriptionProvider {
    public let id: ProviderID
    private let baseURL: URL
    private let configuration: ProviderConfiguration
    private let http: HTTPClient

    public init(id: ProviderID, configuration: ProviderConfiguration) {
        precondition(id == .openAI || id == .groq, "Only OpenAI and Groq speak this API")
        self.id = id
        self.configuration = configuration
        self.http = HTTPClient(session: configuration.session, timeout: configuration.timeout)
        self.baseURL = id == .openAI
            ? URL(string: "https://api.openai.com/v1")!
            : URL(string: "https://api.groq.com/openai/v1")!
    }

    public func transcribe(audio: AudioPayload, language: TranscriptionLanguage) async throws -> Transcript {
        var form = MultipartFormData()
        form.addField(name: "model", value: configuration.model)
        form.addField(name: "response_format", value: "json")
        if let code = language.isoCode {
            if usesLanguageList {
                form.addField(name: "languages[]", value: code)
            } else {
                form.addField(name: "language", value: code)
            }
        }
        form.addFile(name: "file", fileName: audio.fileName, mimeType: audio.mimeType, data: audio.data)

        var request = authorizedRequest(path: "audio/transcriptions", method: "POST")
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = form.finalized()

        let data = try await http.sendExpectingSuccess(request, redacting: configuration.apiKey)
        guard let decoded = try? JSONDecoder().decode(TranscriptionResponse.self, from: data) else {
            throw TranscriptionError.invalidResponse
        }
        let text = decoded.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriptionError.emptyTranscript }
        return Transcript(text: text, languageCode: decoded.language ?? language.isoCode)
    }

    public func testConnection() async throws {
        _ = try await http.sendExpectingSuccess(authorizedRequest(path: "models", method: "GET"), redacting: configuration.apiKey)
    }

    private var usesLanguageList: Bool {
        id == .openAI && configuration.model == "gpt-transcribe"
    }

    private func authorizedRequest(path: String, method: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = method
        request.setValue("Bearer \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        return request
    }

    private struct TranscriptionResponse: Decodable {
        let text: String
        let language: String?
    }
}
