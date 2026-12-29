import Foundation

public enum ProviderID: String, Codable, CaseIterable, Sendable, Identifiable {
    case elevenLabs
    case openAI
    case groq
    case deepgram
    case gemini

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .elevenLabs: "ElevenLabs"
        case .openAI: "OpenAI"
        case .groq: "Groq"
        case .deepgram: "Deepgram"
        case .gemini: "Google Gemini"
        }
    }

    public var apiKeyConsoleURL: URL {
        switch self {
        case .elevenLabs: URL(string: "https://elevenlabs.io/app/settings/api-keys")!
        case .openAI: URL(string: "https://platform.openai.com/api-keys")!
        case .groq: URL(string: "https://console.groq.com/keys")!
        case .deepgram: URL(string: "https://console.deepgram.com/")!
        case .gemini: URL(string: "https://aistudio.google.com/apikey")!
        }
    }

    public var privacyPolicyURL: URL {
        switch self {
        case .elevenLabs: URL(string: "https://elevenlabs.io/privacy-policy")!
        case .openAI: URL(string: "https://openai.com/policies/privacy-policy/")!
        case .groq: URL(string: "https://groq.com/privacy-policy")!
        case .deepgram: URL(string: "https://deepgram.com/privacy")!
        case .gemini: URL(string: "https://policies.google.com/privacy")!
        }
    }
}

public struct ModelInfo: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let displayName: String
    public let note: String?

    public init(id: String, displayName: String, note: String? = nil) {
        self.id = id
        self.displayName = displayName
        self.note = note
    }
}

public enum TranscriptionLanguage: String, Codable, CaseIterable, Sendable, Identifiable {
    case polish = "pl"
    case english = "en"
    case auto

    public var id: String { rawValue }

    public var isoCode: String? {
        self == .auto ? nil : rawValue
    }

    public var displayName: String {
        switch self {
        case .polish: "Polski"
        case .english: "Angielski"
        case .auto: "Wykrywaj automatycznie"
        }
    }
}

public struct AudioPayload: Sendable, Equatable {
    public let data: Data
    public let fileName: String
    public let mimeType: String
    public let duration: TimeInterval

    public init(data: Data, fileName: String = "audio.wav", mimeType: String = "audio/wav", duration: TimeInterval) {
        self.data = data
        self.fileName = fileName
        self.mimeType = mimeType
        self.duration = duration
    }
}

public struct Transcript: Sendable, Equatable {
    public let text: String
    public let languageCode: String?

    public init(text: String, languageCode: String? = nil) {
        self.text = text
        self.languageCode = languageCode
    }
}
