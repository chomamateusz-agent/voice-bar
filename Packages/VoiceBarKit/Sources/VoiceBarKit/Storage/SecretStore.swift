import Foundation
import Security
import os

public protocol SecretStore: Sendable {
    func apiKey(for provider: ProviderID) throws -> String?
    func setAPIKey(_ key: String?, for provider: ProviderID) throws
    func hasAPIKey(for provider: ProviderID) throws -> Bool
}

public extension SecretStore {
    func apiKey(for provider: ProviderID, consentedIn settings: AppSettings) throws -> String {
        guard settings.allowsSharing(with: provider) else { throw TranscriptionError.sharingNotAllowed(provider) }
        guard let key = try apiKey(for: provider), !key.isEmpty else { throw TranscriptionError.missingAPIKey(provider) }
        return key
    }
}

public struct SecretStoreError: Error, Equatable, Sendable {
    public let status: OSStatus

    public init(status: OSStatus) {
        self.status = status
    }
}

public struct KeychainSecretStore: SecretStore {
    private let accessGroup: String?
    private let service: String

    public init(accessGroup: String?, service: String = "pl.coderoad.voicebar.apikeys") {
        self.accessGroup = accessGroup
        self.service = service
    }

    public func apiKey(for provider: ProviderID) throws -> String? {
        let query = KeychainQueries.read(provider: provider, service: service, accessGroup: accessGroup)
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw SecretStoreError(status: status) }
        guard let data = result as? Data, let key = String(data: data, encoding: .utf8) else {
            throw SecretStoreError(status: errSecDecode)
        }
        return key
    }

    public func setAPIKey(_ key: String?, for provider: ProviderID) throws {
        let query = KeychainQueries.delete(provider: provider, service: service, accessGroup: accessGroup)
        guard let key, !key.isEmpty else {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw SecretStoreError(status: status)
            }
            return
        }
        let attributes = KeychainQueries.update(key: key)
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(
                KeychainQueries.add(provider: provider, key: key, service: service, accessGroup: accessGroup) as CFDictionary,
                nil
            )
            if status == errSecDuplicateItem {
                status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            }
        }
        guard status == errSecSuccess else { throw SecretStoreError(status: status) }
    }

    public func hasAPIKey(for provider: ProviderID) throws -> Bool {
        let query = KeychainQueries.presence(provider: provider, service: service, accessGroup: accessGroup)
        return try KeychainQueries.isPresent(status: SecItemCopyMatching(query as CFDictionary, nil))
    }
}

enum KeychainQueries {
    static func delete(provider: ProviderID, service: String, accessGroup: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue,
            kSecUseDataProtectionKeychain as String: true,
        ]
        if let accessGroup { query[kSecAttrAccessGroup as String] = accessGroup }
        return query
    }

    static func read(provider: ProviderID, service: String, accessGroup: String?) -> [String: Any] {
        var query = delete(provider: provider, service: service, accessGroup: accessGroup)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        return query
    }

    static func presence(provider: ProviderID, service: String, accessGroup: String?) -> [String: Any] {
        var query = delete(provider: provider, service: service, accessGroup: accessGroup)
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        return query
    }

    static func isPresent(status: OSStatus) throws -> Bool {
        switch status {
        case errSecSuccess: return true
        case errSecItemNotFound: return false
        default: throw SecretStoreError(status: status)
        }
    }

    static func update(key: String) -> [String: Any] {
        [
            kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
    }

    static func add(provider: ProviderID, key: String, service: String, accessGroup: String?) -> [String: Any] {
        delete(provider: provider, service: service, accessGroup: accessGroup)
            .merging(update(key: key)) { _, new in new }
    }
}

public final class InMemorySecretStore: SecretStore {
    private let keys = OSAllocatedUnfairLock(initialState: [ProviderID: String]())

    public init() {}

    public func apiKey(for provider: ProviderID) throws -> String? {
        keys.withLock { $0[provider] }
    }

    public func setAPIKey(_ key: String?, for provider: ProviderID) throws {
        keys.withLock { $0[provider] = key?.isEmpty == false ? key : nil }
    }

    public func hasAPIKey(for provider: ProviderID) -> Bool {
        keys.withLock { $0[provider]?.isEmpty == false }
    }
}
