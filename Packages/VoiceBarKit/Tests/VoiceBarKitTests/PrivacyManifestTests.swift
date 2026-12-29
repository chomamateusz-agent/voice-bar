import Foundation
import Testing

@Suite struct PrivacyManifestTests {
    private static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func accessedAPIs(at relativePath: String) throws -> [String: [String]] {
        let url = Self.repoRoot.appending(path: relativePath)
        let data = try Data(contentsOf: url)
        let plist = try #require(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )
        let entries = try #require(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        var result: [String: [String]] = [:]
        for entry in entries {
            let apiType = try #require(entry["NSPrivacyAccessedAPIType"] as? String)
            let reasons = try #require(entry["NSPrivacyAccessedAPITypeReasons"] as? [String])
            result[apiType] = reasons
        }
        return result
    }

    @Test func widgetsManifestDeclaresNoRequiredReasonAPIs() throws {
        let apis = try accessedAPIs(at: "Widgets/Sources/PrivacyInfo.xcprivacy")
        #expect(apis.isEmpty)
    }

    @Test func appManifestDeclaresOnlyAppGroupUserDefaults() throws {
        let apis = try accessedAPIs(at: "App/Resources/PrivacyInfo.xcprivacy")
        #expect(apis == ["NSPrivacyAccessedAPICategoryUserDefaults": ["1C8F.1"]])
    }

    @Test func keyboardManifestDeclaresAppAndAppGroupUserDefaults() throws {
        let apis = try accessedAPIs(at: "Keyboard/Sources/PrivacyInfo.xcprivacy")
        #expect(apis == ["NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1", "1C8F.1"]])
    }

    @Test func onboardingDoesNotUseUndocumentedAppleKeyboardsOrUserDefaults() throws {
        let source = try String(contentsOf: Self.repoRoot.appending(path: "App/Sources/Views/OnboardingView.swift"), encoding: .utf8)
        #expect(!source.contains("AppleKeyboards"))
        #expect(!source.contains("UserDefaults"))
    }

    @Test func widgetsTargetDoesNotLinkVoiceBarKitOrUseUserDefaults() throws {
        let widgetSource = try String(contentsOf: Self.repoRoot.appending(path: "Widgets/Sources/VoiceBarWidgetsBundle.swift"), encoding: .utf8)
        #expect(!widgetSource.contains("import VoiceBarKit"))
        #expect(!widgetSource.contains("UserDefaults"))
        let projectSpec = try String(contentsOf: Self.repoRoot.appending(path: "project.yml"), encoding: .utf8)
        let widgetsStart = try #require(projectSpec.range(of: "  VoiceBarWidgets:")).lowerBound
        let uiTestsStart = try #require(projectSpec.range(of: "  VoiceBarUITests:")).lowerBound
        let widgetsSection = String(projectSpec[widgetsStart..<uiTestsStart])
        #expect(!widgetsSection.contains("package: VoiceBarKit"))
        #expect(widgetsSection.contains("VBURLScheme: $(VB_URL_SCHEME)"))
    }
}
