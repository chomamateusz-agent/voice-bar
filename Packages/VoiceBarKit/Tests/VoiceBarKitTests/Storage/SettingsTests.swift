import Foundation
import Testing
@testable import VoiceBarKit

struct SettingsTests {
    @Test func defaultsAndDisplayValues() {
        let settings = AppSettings()
        #expect(settings.transcriptionProvider == ModelCatalog.defaultTranscriptionProvider)
        #expect(settings.transcriptionModels.isEmpty)
        #expect(settings.language == .polish)
        #expect(!settings.enhancementEnabled)
        #expect(settings.enhancementProvider == ModelCatalog.defaultEnhancementProvider)
        #expect(settings.enhancementModels.isEmpty)
        #expect(settings.keyboardHeight == .normal)
        #expect(settings.hapticsEnabled)
        #expect(settings.autoSpace)
        #expect(!settings.enterAfterInsertion)
        #expect(settings.idleTimeout == .fiveMinutes)
        #expect(!settings.onboardingCompleted)
        #expect(ProviderID.allCases.allSatisfy { !settings.allowsSharing(with: $0) })
        #expect(KeyboardHeight.compact.pointHeight == 80)
        #expect(KeyboardHeight.normal.pointHeight == 100)
        #expect(IdleTimeout.allCases.map(\.timeInterval) == [60, 300, 900, 1_800])
        #expect(IdleTimeout.allCases.map(\.displayName) == ["1 minuta", "5 minut", "15 minut", "30 minut"])
    }

    @Test func missingAndUnknownFieldsFallBackIndependently() throws {
        let decoder = JSONDecoder()
        #expect(try decoder.decode(AppSettings.self, from: Data("{}".utf8)) == AppSettings())
        let data = Data(#"{"transcriptionProvider":"future","language":"future","enhancementProvider":"future","keyboardHeight":"future","idleTimeout":"future","hapticsEnabled":false,"onboardingCompleted":true,"unknown":42}"#.utf8)
        var expected = AppSettings()
        expected.hapticsEnabled = false
        expected.onboardingCompleted = true
        #expect(try decoder.decode(AppSettings.self, from: data) == expected)
        let malformed = Data(#"{"autoSpace":null,"language":12,"transcriptionModels":null}"#.utf8)
        #expect(try decoder.decode(AppSettings.self, from: malformed) == AppSettings())
    }

    @Test func modelLookupIgnoresRemovedModelsAndUnknownProviders() throws {
        var settings = AppSettings()
        for provider in ProviderID.allCases {
            #expect(settings.transcriptionModel(for: provider) == ModelCatalog.defaultTranscriptionModel(for: provider))
            #expect(settings.enhancementModel(for: provider) == ModelCatalog.defaultEnhancementModel(for: provider))
        }
        settings.transcriptionModels[.openAI] = "gpt-transcribe"
        settings.enhancementModels[.groq] = "openai/gpt-oss-120b"
        #expect(settings.transcriptionModel(for: .openAI) == "gpt-transcribe")
        #expect(settings.enhancementModel(for: .groq) == "openai/gpt-oss-120b")
        settings.transcriptionModels[.groq] = "removed"
        settings.enhancementModels[.openAI] = "removed"
        #expect(settings.transcriptionModel(for: .groq) == ModelCatalog.defaultTranscriptionModel(for: .groq))
        #expect(settings.enhancementModel(for: .openAI) == ModelCatalog.defaultEnhancementModel(for: .openAI))

        let data = Data(#"{"transcriptionModels":{"openAI":"gpt-transcribe","groq":"removed","future":"other"},"enhancementModels":{"groq":"openai/gpt-oss-120b","openAI":"removed","future":"other"}}"#.utf8)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        #expect(decoded.transcriptionModels == [.openAI: "gpt-transcribe"])
        #expect(decoded.enhancementModels == [.groq: "openai/gpt-oss-120b"])
    }

    @Test func settingsStoreRoundTripUpdateAndCorruptBlobFallback() throws {
        let suite = "VoiceBarKitTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        #expect(store.load() == AppSettings())
        var settings = AppSettings()
        settings.transcriptionProvider = .groq
        settings.transcriptionModels = [.groq: "whisper-large-v3"]
        settings.language = .english
        settings.enhancementEnabled = true
        settings.enhancementProvider = .gemini
        settings.enhancementModels = [.gemini: "gemini-3.8-flash"]
        settings.keyboardHeight = .compact
        settings.hapticsEnabled = false
        settings.autoSpace = false
        settings.enterAfterInsertion = true
        settings.idleTimeout = .thirtyMinutes
        settings.onboardingCompleted = true
        settings.sharingConsents = [.groq, .gemini]
        store.save(settings)
        #expect(store.load() == settings)
        #expect(SettingsStore(defaults: defaults).load() == settings)
        store.update { $0.language = .auto }
        settings.language = .auto
        #expect(store.load() == settings)
        let domain = try #require(defaults.persistentDomain(forName: suite))
        #expect(domain.count == 1)
        let key = try #require(domain.keys.first)
        #expect(domain[key] is Data)
        defaults.set(Data("not json".utf8), forKey: key)
        #expect(store.load() == AppSettings())
    }

    @Test func sharingConsentIsPerProviderAndRevocable() throws {
        var settings = AppSettings()
        settings.setSharing(true, with: .openAI)
        settings.setSharing(true, with: .groq)
        #expect(settings.sharingConsents == [.openAI, .groq])
        settings.setSharing(false, with: .openAI)
        #expect(!settings.allowsSharing(with: .openAI))
        #expect(settings.allowsSharing(with: .groq))
        #expect(!settings.allowsSharing(with: .elevenLabs))

        let decoder = JSONDecoder()
        let data = Data(#"{"sharingConsents":["groq","future"]}"#.utf8)
        #expect(try decoder.decode(AppSettings.self, from: data).sharingConsents == [.groq])
        let malformed = Data(#"{"sharingConsents":true,"onboardingCompleted":true}"#.utf8)
        #expect(try decoder.decode(AppSettings.self, from: malformed).sharingConsents.isEmpty)
    }

    @Test func updatesAreSerialized() async throws {
        let suite = "VoiceBarKitTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<101 {
                group.addTask { store.update { $0.enhancementEnabled.toggle() } }
            }
        }
        #expect(store.load().enhancementEnabled)
    }
}
