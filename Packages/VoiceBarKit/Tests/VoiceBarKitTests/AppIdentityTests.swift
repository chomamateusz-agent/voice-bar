import Foundation
import Testing
@testable import VoiceBarKit

struct AppIdentityTests {
    private static func xcconfigValues() throws -> [String: String] {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let text = try String(contentsOf: repoRoot.appending(path: "Config/Identity.xcconfig"), encoding: .utf8)
        var values: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.hasPrefix("//"), let separator = trimmed.firstIndex(of: "=") else { continue }
            let key = trimmed[..<separator].trimmingCharacters(in: .whitespaces)
            let value = trimmed[trimmed.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            values[key] = value
        }
        return values
    }

    @Test func swiftConstantsMatchXcconfig() throws {
        let values = try Self.xcconfigValues()
        #expect(values["IDENTITY_IS_PLACEHOLDER"] == (AppIdentity.isPlaceholder ? "YES" : "NO"))
        #expect(values["VB_TEAM_ID"] == AppIdentity.teamID)
        #expect(values["VB_APP_BUNDLE_ID"] == AppIdentity.appBundleID)
        #expect(values["VB_KEYBOARD_BUNDLE_ID"] == AppIdentity.keyboardBundleID)
        #expect(values["VB_WIDGETS_BUNDLE_ID"] == AppIdentity.widgetsBundleID)
        #expect(values["VB_APP_GROUP"] == AppIdentity.appGroup)
        #expect(values["VB_KEYCHAIN_GROUP_SUFFIX"] == AppIdentity.keychainGroupSuffix)
        #expect(values["VB_URL_SCHEME"] == AppIdentity.urlScheme)
        #expect(values["VB_DISPLAY_NAME"] == AppIdentity.displayName)
    }

    @Test func xcconfigValuesAreLiteral() throws {
        for (key, value) in try Self.xcconfigValues() {
            #expect(!value.contains("$("), "\(key) must be a literal")
        }
    }

    @Test func extensionBundleIDsArePrefixedByAppBundleID() {
        #expect(AppIdentity.keyboardBundleID.hasPrefix(AppIdentity.appBundleID + "."))
        #expect(AppIdentity.widgetsBundleID.hasPrefix(AppIdentity.appBundleID + "."))
    }

    @Test func keychainGroupFallsBackToTeamPrefix() {
        #expect(AppIdentity.keychainAccessGroup(in: Bundle(for: BundleToken.self)) == "7YZRN7B3UC.pl.coderoad.voicebar.shared")
    }
}

private final class BundleToken {}
