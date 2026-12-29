import Foundation
import Security
import Testing
@testable import VoiceBarKit

struct SecretStoreTests {
    @Test(arguments: [String?.none, "team.shared"])
    func keychainQueriesUseExpectedIdentityAndAttributes(accessGroup: String?) {
        let service = "test.voicebar"
        let delete = KeychainQueries.delete(provider: .groq, service: service, accessGroup: accessGroup)
        #expect(delete[kSecClass as String] as? String == kSecClassGenericPassword as String)
        #expect(delete[kSecAttrService as String] as? String == service)
        #expect(delete[kSecAttrAccount as String] as? String == "groq")
        #expect(delete[kSecUseDataProtectionKeychain as String] as? Bool == true)
        #expect(delete[kSecAttrAccessGroup as String] as? String == accessGroup)
        #expect(delete.count == (accessGroup == nil ? 4 : 5))
        #expect(delete[kSecValueData as String] == nil)
        #expect(delete[kSecReturnData as String] == nil)

        let read = KeychainQueries.read(provider: .groq, service: service, accessGroup: accessGroup)
        #expect(read[kSecReturnData as String] as? Bool == true)
        #expect(read[kSecMatchLimit as String] as? String == kSecMatchLimitOne as String)
        #expect(read[kSecValueData as String] == nil)
        #expect(read.count == delete.count + 2)
        for (key, value) in delete {
            #expect(NSDictionary(dictionary: [key: value]).isEqual(to: [key: read[key] as Any]))
        }

        let update = KeychainQueries.update(key: "test-value")
        #expect(update.count == 2)
        #expect(update[kSecValueData as String] as? Data == Data("test-value".utf8))
        #expect(update[kSecAttrAccessible as String] as? String == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        #expect(update[kSecAttrAccount as String] == nil)

        let presence = KeychainQueries.presence(provider: .groq, service: service, accessGroup: accessGroup)
        #expect(presence[kSecMatchLimit as String] as? String == kSecMatchLimitOne as String)
        #expect(presence[kSecReturnData as String] == nil)
        #expect(presence.count == delete.count + 1)

        let add = KeychainQueries.add(provider: .groq, key: "test-value", service: service, accessGroup: accessGroup)
        #expect(add.count == delete.count + update.count)
        #expect(NSDictionary(dictionary: add).isEqual(to: delete.merging(update) { _, value in value }))
    }

    @Test func memoryStoreSupportsReplaceDeleteAndProviderIsolation() throws {
        let store = InMemorySecretStore()
        #expect(try store.apiKey(for: .openAI) == nil)
        #expect(!store.hasAPIKey(for: .openAI))
        try store.setAPIKey("first", for: .openAI)
        try store.setAPIKey("other", for: .groq)
        #expect(store.hasAPIKey(for: .openAI))
        try store.setAPIKey("second", for: .openAI)
        #expect(try store.apiKey(for: .openAI) == "second")
        try store.setAPIKey("", for: .openAI)
        #expect(try store.apiKey(for: .openAI) == nil)
        #expect(!store.hasAPIKey(for: .openAI))
        #expect(try store.apiKey(for: .groq) == "other")
        try store.setAPIKey(nil, for: .groq)
        try store.setAPIKey(nil, for: .groq)
        #expect(!store.hasAPIKey(for: .groq))
    }

    @Test func memoryStoreSupportsConcurrentAccess() async throws {
        let store = InMemorySecretStore()
        try await withThrowingTaskGroup(of: Void.self) { group in
            for provider in ProviderID.allCases {
                group.addTask {
                    for index in 0..<100 {
                        try store.setAPIKey("value-\(index)", for: provider)
                        #expect(store.hasAPIKey(for: provider))
                        #expect(try store.apiKey(for: provider) != nil)
                    }
                }
            }
            try await group.waitForAll()
        }
        for provider in ProviderID.allCases {
            #expect(try store.apiKey(for: provider) == "value-99")
        }
    }

    @Test func presenceDistinguishesLockedKeychainFromMissingKey() throws {
        #expect(try KeychainQueries.isPresent(status: errSecSuccess))
        #expect(try !KeychainQueries.isPresent(status: errSecItemNotFound))
        #expect(throws: SecretStoreError(status: errSecInteractionNotAllowed)) {
            try KeychainQueries.isPresent(status: errSecInteractionNotAllowed)
        }
        #expect(throws: SecretStoreError(status: errSecMissingEntitlement)) {
            try KeychainQueries.isPresent(status: errSecMissingEntitlement)
        }
    }

    @Test func errorsExposeOnlyStatus() {
        #expect(SecretStoreError(status: errSecAuthFailed).status == errSecAuthFailed)
    }

    @Test func keyForSendingDataRequiresConsentForThatProvider() throws {
        let store = InMemorySecretStore()
        try store.setAPIKey("secret", for: .openAI)
        try store.setAPIKey("other", for: .groq)
        var settings = AppSettings()
        #expect(throws: TranscriptionError.sharingNotAllowed(.openAI)) {
            try store.apiKey(for: .openAI, consentedIn: settings)
        }
        settings.setSharing(true, with: .openAI)
        #expect(try store.apiKey(for: .openAI, consentedIn: settings) == "secret")
        #expect(throws: TranscriptionError.sharingNotAllowed(.groq)) {
            try store.apiKey(for: .groq, consentedIn: settings)
        }
        settings.setSharing(true, with: .gemini)
        #expect(throws: TranscriptionError.missingAPIKey(.gemini)) {
            try store.apiKey(for: .gemini, consentedIn: settings)
        }
        settings.setSharing(false, with: .openAI)
        #expect(throws: TranscriptionError.sharingNotAllowed(.openAI)) {
            try store.apiKey(for: .openAI, consentedIn: settings)
        }
    }
}
