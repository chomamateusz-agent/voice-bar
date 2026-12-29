import Foundation

public enum KeyboardHeight: String, Codable, CaseIterable, Sendable {
    case compact
    case normal

    public var pointHeight: Double {
        switch self {
        case .compact: 80
        case .normal: 100
        }
    }
}

public enum IdleTimeout: String, Codable, CaseIterable, Sendable {
    case oneMinute
    case fiveMinutes
    case fifteenMinutes
    case thirtyMinutes

    public var timeInterval: TimeInterval {
        switch self {
        case .oneMinute: 60
        case .fiveMinutes: 300
        case .fifteenMinutes: 900
        case .thirtyMinutes: 1_800
        }
    }

    public var displayName: String {
        switch self {
        case .oneMinute: "1 minuta"
        case .fiveMinutes: "5 minut"
        case .fifteenMinutes: "15 minut"
        case .thirtyMinutes: "30 minut"
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var transcriptionProvider = ModelCatalog.defaultTranscriptionProvider
    public var transcriptionModels: [ProviderID: String] = [:]
    public var language: TranscriptionLanguage = .polish
    public var enhancementEnabled = false
    public var enhancementProvider = ModelCatalog.defaultEnhancementProvider
    public var enhancementModels: [ProviderID: String] = [:]
    public var keyboardHeight: KeyboardHeight = .normal
    public var hapticsEnabled = true
    public var autoSpace = true
    public var enterAfterInsertion = false
    public var idleTimeout: IdleTimeout = .fiveMinutes
    public var onboardingCompleted = false
    public var sharingConsents: Set<ProviderID> = []

    public init() {}

    public func allowsSharing(with provider: ProviderID) -> Bool {
        sharingConsents.contains(provider)
    }

    public mutating func setSharing(_ allowed: Bool, with provider: ProviderID) {
        if allowed {
            sharingConsents.insert(provider)
        } else {
            sharingConsents.remove(provider)
        }
    }

    public func transcriptionModel(for provider: ProviderID) -> String {
        guard let model = transcriptionModels[provider],
              ModelCatalog.transcriptionModels(for: provider).contains(where: { $0.id == model }) else {
            return ModelCatalog.defaultTranscriptionModel(for: provider)
        }
        return model
    }

    public func enhancementModel(for provider: ProviderID) -> String {
        guard let model = enhancementModels[provider],
              ModelCatalog.enhancementModels(for: provider).contains(where: { $0.id == model }) else {
            return ModelCatalog.defaultEnhancementModel(for: provider)
        }
        return model
    }

    private enum CodingKeys: String, CodingKey {
        case transcriptionProvider, transcriptionModels, language, enhancementEnabled
        case enhancementProvider, enhancementModels, keyboardHeight, hapticsEnabled
        case autoSpace, enterAfterInsertion, idleTimeout, onboardingCompleted, sharingConsents
    }

    public init(from decoder: any Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        transcriptionProvider = (try? values.decode(ProviderID.self, forKey: .transcriptionProvider)) ?? transcriptionProvider
        transcriptionModels = Self.models(from: values, key: .transcriptionModels, catalog: ModelCatalog.transcription)
        language = (try? values.decode(TranscriptionLanguage.self, forKey: .language)) ?? language
        enhancementEnabled = (try? values.decode(Bool.self, forKey: .enhancementEnabled)) ?? enhancementEnabled
        enhancementProvider = (try? values.decode(ProviderID.self, forKey: .enhancementProvider)) ?? enhancementProvider
        enhancementModels = Self.models(from: values, key: .enhancementModels, catalog: ModelCatalog.enhancement)
        keyboardHeight = (try? values.decode(KeyboardHeight.self, forKey: .keyboardHeight)) ?? keyboardHeight
        hapticsEnabled = (try? values.decode(Bool.self, forKey: .hapticsEnabled)) ?? hapticsEnabled
        autoSpace = (try? values.decode(Bool.self, forKey: .autoSpace)) ?? autoSpace
        enterAfterInsertion = (try? values.decode(Bool.self, forKey: .enterAfterInsertion)) ?? enterAfterInsertion
        idleTimeout = (try? values.decode(IdleTimeout.self, forKey: .idleTimeout)) ?? idleTimeout
        onboardingCompleted = (try? values.decode(Bool.self, forKey: .onboardingCompleted)) ?? onboardingCompleted
        let consents = (try? values.decode([String].self, forKey: .sharingConsents)) ?? []
        sharingConsents = Set(consents.compactMap(ProviderID.init(rawValue:)))
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(transcriptionProvider, forKey: .transcriptionProvider)
        try values.encode(Self.rawModels(transcriptionModels), forKey: .transcriptionModels)
        try values.encode(language, forKey: .language)
        try values.encode(enhancementEnabled, forKey: .enhancementEnabled)
        try values.encode(enhancementProvider, forKey: .enhancementProvider)
        try values.encode(Self.rawModels(enhancementModels), forKey: .enhancementModels)
        try values.encode(keyboardHeight, forKey: .keyboardHeight)
        try values.encode(hapticsEnabled, forKey: .hapticsEnabled)
        try values.encode(autoSpace, forKey: .autoSpace)
        try values.encode(enterAfterInsertion, forKey: .enterAfterInsertion)
        try values.encode(idleTimeout, forKey: .idleTimeout)
        try values.encode(onboardingCompleted, forKey: .onboardingCompleted)
        try values.encode(sharingConsents.map(\.rawValue).sorted(), forKey: .sharingConsents)
    }

    private static func rawModels(_ models: [ProviderID: String]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: models.map { ($0.key.rawValue, $0.value) })
    }

    private static func models(
        from values: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys,
        catalog: [ProviderID: [ModelInfo]]
    ) -> [ProviderID: String] {
        let raw = (try? values.decode([String: String].self, forKey: key)) ?? [:]
        return Dictionary(uniqueKeysWithValues: raw.compactMap { name, model in
            guard let provider = ProviderID(rawValue: name),
                  catalog[provider]?.contains(where: { $0.id == model }) == true else { return nil }
            return (provider, model)
        })
    }
}
