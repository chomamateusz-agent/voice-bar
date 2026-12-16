import Foundation

public enum ModelCatalog {
    public static let transcription: [ProviderID: [ModelInfo]] = [
        .elevenLabs: [
            ModelInfo(id: "scribe_v2", displayName: "Scribe v2"),
            ModelInfo(id: "scribe_v3", displayName: "Scribe v3"),
            ModelInfo(id: "scribe_v1", displayName: "Scribe v1", note: "Wycofywany przez ElevenLabs"),
        ],
        .openAI: [
            ModelInfo(id: "gpt-4o-transcribe", displayName: "GPT-4o Transcribe", note: "Wyłączenie 2027-02-26"),
            ModelInfo(id: "gpt-4o-mini-transcribe", displayName: "GPT-4o mini Transcribe", note: "Wyłączenie 2027-02-26"),
            ModelInfo(id: "whisper-1", displayName: "Whisper", note: "Wyłączenie 2027-02-26"),
            ModelInfo(id: "gpt-transcribe", displayName: "GPT Transcribe"),
        ],
        .groq: [
            ModelInfo(id: "whisper-large-v3-turbo", displayName: "Whisper Large v3 Turbo"),
            ModelInfo(id: "whisper-large-v3", displayName: "Whisper Large v3"),
        ],
        .deepgram: [
            ModelInfo(id: "nova-3", displayName: "Nova-3"),
        ],
        .gemini: [
            ModelInfo(id: "gemini-transcribe-1", displayName: "Gemini Transcribe 1"),
            ModelInfo(id: "gemini-3.8-flash", displayName: "Gemini 3.8 Flash"),
            ModelInfo(id: "gemini-4-hydrogen", displayName: "Gemini 4 Hydrogen"),
        ],
    ]

    public static let enhancement: [ProviderID: [ModelInfo]] = [
        .openAI: [
            ModelInfo(id: "gpt-6-luna", displayName: "GPT-6 Luna"),
        ],
        .groq: [
            ModelInfo(id: "openai/gpt-oss-20b", displayName: "GPT-OSS 20B"),
            ModelInfo(id: "openai/gpt-oss-120b", displayName: "GPT-OSS 120B"),
        ],
        .gemini: [
            ModelInfo(id: "gemini-3.8-flash", displayName: "Gemini 3.8 Flash"),
        ],
    ]

    public static let defaultTranscriptionProvider: ProviderID = .elevenLabs
    public static let defaultEnhancementProvider: ProviderID = .openAI

    public static var enhancementProviders: [ProviderID] {
        ProviderID.allCases.filter { enhancement[$0] != nil }
    }

    public static func transcriptionModels(for provider: ProviderID) -> [ModelInfo] {
        transcription[provider] ?? []
    }

    public static func enhancementModels(for provider: ProviderID) -> [ModelInfo] {
        enhancement[provider] ?? []
    }

    public static func defaultTranscriptionModel(for provider: ProviderID) -> String {
        transcriptionModels(for: provider).first?.id ?? ""
    }

    public static func defaultEnhancementModel(for provider: ProviderID) -> String {
        enhancementModels(for: provider).first?.id ?? ""
    }
}
