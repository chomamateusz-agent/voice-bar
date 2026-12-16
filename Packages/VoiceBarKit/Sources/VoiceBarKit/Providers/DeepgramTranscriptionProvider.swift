import Foundation

public struct DeepgramTranscriptionProvider: TranscriptionProvider {
    public let id: ProviderID = .deepgram
    private let configuration: ProviderConfiguration
    private let http: HTTPClient

    public init(configuration: ProviderConfiguration) {
        self.configuration = configuration
        self.http = HTTPClient(session: configuration.session, timeout: configuration.timeout)
    }

    public func transcribe(audio: AudioPayload, language: TranscriptionLanguage) async throws -> Transcript {
        var components = URLComponents(string: "https://api.deepgram.com/v1/listen")!
        components.queryItems = [
            URLQueryItem(name: "model", value: configuration.model),
            URLQueryItem(name: "smart_format", value: "true"),
            URLQueryItem(name: "punctuate", value: "true"),
        ]
        if let code = language.isoCode {
            components.queryItems?.append(URLQueryItem(name: "language", value: code))
        } else {
            components.queryItems?.append(URLQueryItem(name: "detect_language", value: "true"))
        }
        var request = authorizedRequest(url: components.url!, method: "POST")
        request.setValue(audio.mimeType, forHTTPHeaderField: "Content-Type")
        request.httpBody = audio.data

        let data = try await http.sendExpectingSuccess(request, redacting: configuration.apiKey)
        guard let response = try? JSONDecoder().decode(TranscriptionResponse.self, from: data),
              let alternative = response.results.channels.first?.alternatives.first else {
            throw TranscriptionError.invalidResponse
        }
        let text = alternative.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriptionError.emptyTranscript }
        return Transcript(text: text, languageCode: language.isoCode)
    }

    public func testConnection() async throws {
        let request = authorizedRequest(url: URL(string: "https://api.deepgram.com/v1/projects")!, method: "GET")
        _ = try await http.sendExpectingSuccess(request, redacting: configuration.apiKey)
    }

    private func authorizedRequest(url: URL, method: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Token \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        return request
    }

    private struct TranscriptionResponse: Decodable {
        let results: Results

        struct Results: Decodable {
            let channels: [Channel]
        }

        struct Channel: Decodable {
            let alternatives: [Alternative]
        }

        struct Alternative: Decodable {
            let transcript: String
        }
    }
}
