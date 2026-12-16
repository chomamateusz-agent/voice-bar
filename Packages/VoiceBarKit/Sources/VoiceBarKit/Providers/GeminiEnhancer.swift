import Foundation

public struct GeminiEnhancer: TextEnhancer {
    public let provider: ProviderID = .gemini
    private let configuration: ProviderConfiguration

    public init(configuration: ProviderConfiguration) {
        self.configuration = configuration
    }

    public func enhance(_ transcript: String, language: TranscriptionLanguage) async throws(TranscriptionError) -> String {
        guard !configuration.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw .missingAPIKey(provider)
        }
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models")!
            .appendingPathComponent(configuration.model + ":generateContent")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(configuration.apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try EnhancementRequest.encode(RequestBody(
            systemInstruction: Content(role: nil, parts: [Part(text: EnhancementPrompt.system)]),
            contents: [Content(role: "user", parts: [Part(text: transcript)])],
            generationConfig: GenerationConfig(temperature: 0)
        ))
        let data = try await EnhancementRequest.send(request, configuration: configuration)
        guard let decoded = try? JSONDecoder().decode(ResponseBody.self, from: data),
              let candidate = decoded.candidates.first,
              candidate.finishReason == nil || candidate.finishReason == "STOP",
              let parts = candidate.content?.parts else {
            throw .invalidResponse
        }
        return parts.compactMap(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct Part: Encodable {
        let text: String
    }

    private struct Content: Encodable {
        let role: String?
        let parts: [Part]
    }

    private struct GenerationConfig: Encodable {
        let temperature: Int
    }

    private struct RequestBody: Encodable {
        let systemInstruction: Content
        let contents: [Content]
        let generationConfig: GenerationConfig
    }

    private struct ResponseBody: Decodable {
        let candidates: [Candidate]

        struct Candidate: Decodable {
            let content: ResponseContent?
            let finishReason: String?
        }

        struct ResponseContent: Decodable {
            let parts: [ResponsePart]
        }

        struct ResponsePart: Decodable {
            let text: String?
        }
    }
}
