public enum TranscriptionProviders {
    public static func make(_ id: ProviderID, configuration: ProviderConfiguration) -> any TranscriptionProvider {
        switch id {
        case .elevenLabs: ElevenLabsTranscriptionProvider(configuration: configuration)
        case .openAI, .groq: OpenAICompatibleTranscriptionProvider(id: id, configuration: configuration)
        case .deepgram: DeepgramTranscriptionProvider(configuration: configuration)
        case .gemini: GeminiTranscriptionProvider(configuration: configuration)
        }
    }
}
