import Foundation

public enum AppIdentity {
    public static let isPlaceholder = false
    public static let teamID = "7YZRN7B3UC"
    public static let appBundleID = "pl.coderoad.voicebar"
    public static let keyboardBundleID = "pl.coderoad.voicebar.keyboard"
    public static let widgetsBundleID = "pl.coderoad.voicebar.widgets"
    public static let appGroup = "group.pl.coderoad.voicebar"
    public static let keychainGroupSuffix = "pl.coderoad.voicebar.shared"
    public static let urlScheme = "voicebar"
    public static let displayName = "VoiceBar"

    public static let keychainAccessGroupInfoKey = "VBKeychainAccessGroup"

    public static func keychainAccessGroup(in bundle: Bundle = .main) -> String {
        if let value = bundle.object(forInfoDictionaryKey: keychainAccessGroupInfoKey) as? String, !value.isEmpty {
            return value
        }
        return "\(teamID).\(keychainGroupSuffix)"
    }
}
