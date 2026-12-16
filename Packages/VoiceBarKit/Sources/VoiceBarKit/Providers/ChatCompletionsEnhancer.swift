import Foundation

public struct ChatCompletionsEnhancer: TextEnhancer {
    public let provider: ProviderID
    private let configuration: ProviderConfiguration

    public init(provider: ProviderID, configuration: ProviderConfiguration) {
        precondition(provider == .openAI || provider == .groq, "Only OpenAI and Groq speak this API")
        self.provider = provider
        self.configuration = configuration
    }

    public func enhance(_ transcript: String, language: TranscriptionLanguage) async throws(TranscriptionError) -> String {
        guard !configuration.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw .missingAPIKey(provider)
        }
        let url = provider == .openAI
            ? URL(string: "https://api.openai.com/v1/chat/completions")!
            : URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try EnhancementRequest.encode(RequestBody(
            model: configuration.model,
            messages: [
                Message(role: "system", content: EnhancementPrompt.system),
                Message(role: "user", content: transcript),
            ],
            temperature: provider == .groq ? 0 : nil,
            reasoningEffort: provider == .openAI && configuration.model == "gpt-6-luna" ? "none" : nil
        ))
        let data = try await EnhancementRequest.send(request, configuration: configuration)
        guard let decoded = try? JSONDecoder().decode(ResponseBody.self, from: data),
              let choice = decoded.choices.first,
              choice.finishReason == nil || choice.finishReason == "stop",
              let content = choice.message.content else {
            throw .invalidResponse
        }
        return content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct Message: Encodable {
        let role: String
        let content: String
    }

    private struct RequestBody: Encodable {
        let model: String
        let messages: [Message]
        let temperature: Int?
        let reasoningEffort: String?

        enum CodingKeys: String, CodingKey {
            case model, messages, temperature
            case reasoningEffort = "reasoning_effort"
        }
    }

    private struct ResponseBody: Decodable {
        let choices: [Choice]

        struct Choice: Decodable {
            let message: ResponseMessage
            let finishReason: String?

            enum CodingKeys: String, CodingKey {
                case message
                case finishReason = "finish_reason"
            }
        }

        struct ResponseMessage: Decodable {
            let content: String?
        }
    }
}
