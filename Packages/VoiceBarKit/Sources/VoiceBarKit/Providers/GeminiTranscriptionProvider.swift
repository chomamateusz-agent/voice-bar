import Foundation

public struct GeminiTranscriptionProvider: TranscriptionProvider {
    public let id: ProviderID = .gemini
    private let configuration: ProviderConfiguration
    private let http: HTTPClient

    public init(configuration: ProviderConfiguration) {
        self.configuration = configuration
        self.http = HTTPClient(session: configuration.session, timeout: configuration.timeout)
    }

    public func transcribe(audio: AudioPayload, language: TranscriptionLanguage) async throws -> Transcript {
        var generationConfig: [String: Any] = ["temperature": 0]
        if isTranscriptionModel {
            var transcriptionConfig: [String: String] = [:]
            if let code = language.isoCode {
                transcriptionConfig["languageCode"] = code
            }
            generationConfig["audioTranscriptionConfig"] = transcriptionConfig
        }
        let instruction = if language == .auto {
            "Przepisz nagranie dosłownie w wykrytym języku. Zwróć wyłącznie transkrypcję, bez komentarzy."
        } else {
            "Przepisz nagranie dosłownie w języku: \(language.displayName). Zwróć wyłącznie transkrypcję, bez komentarzy."
        }
        let body: [String: Any] = [
            "contents": [["parts": [
                ["text": instruction],
                ["inlineData": ["mimeType": audio.mimeType, "data": audio.data.base64EncodedString()]],
            ]]],
            "generationConfig": generationConfig,
        ]
        var request = authorizedRequest(path: "models/\(configuration.model):generateContent", method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data = try await http.sendExpectingSuccess(request, redacting: configuration.apiKey)
        guard let response = try? JSONDecoder().decode(TranscriptionResponse.self, from: data),
              let parts = response.candidates.first?.content?.parts else {
            throw TranscriptionError.invalidResponse
        }
        let audioTexts = parts.compactMap(\.audioTranscription?.text)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let combined = isTranscriptionModel && !audioTexts.isEmpty
            ? audioTexts.joined(separator: " ")
            : parts.compactMap(\.text).joined()
        let text = combined.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriptionError.emptyTranscript }
        return Transcript(text: text, languageCode: language.isoCode)
    }

    public func testConnection() async throws {
        _ = try await http.sendExpectingSuccess(
            authorizedRequest(path: "models", method: "GET"), redacting: configuration.apiKey
        )
    }

    private var isTranscriptionModel: Bool { configuration.model.hasPrefix("gemini-transcribe") }

    private func authorizedRequest(path: String, method: String) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta")!.appending(path: path))
        request.httpMethod = method
        request.setValue(configuration.apiKey, forHTTPHeaderField: "x-goog-api-key")
        return request
    }

    private struct TranscriptionResponse: Decodable {
        let candidates: [Candidate]

        struct Candidate: Decodable {
            let content: Content?
        }

        struct Content: Decodable {
            let parts: [Part]
        }

        struct Part: Decodable {
            let text: String?
            let audioTranscription: AudioTranscription?

            enum CodingKeys: String, CodingKey {
                case text, audioTranscription
                case audioTranscriptionSnakeCase = "audio_transcription"
            }

            init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                text = try container.decodeIfPresent(String.self, forKey: .text)
                audioTranscription = try container.decodeIfPresent(AudioTranscription.self, forKey: .audioTranscription)
                    ?? container.decodeIfPresent(AudioTranscription.self, forKey: .audioTranscriptionSnakeCase)
            }
        }

        struct AudioTranscription: Decodable {
            let text: String?
        }
    }
}
