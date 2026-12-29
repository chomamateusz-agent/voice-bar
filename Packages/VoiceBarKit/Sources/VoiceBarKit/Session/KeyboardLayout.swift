import Foundation

public enum KeyboardKey: Equatable, Sendable {
    case nextKeyboard
    case space
    case backspace
    case returnKey

    public var textAction: KeyboardTextAction? {
        switch self {
        case .nextKeyboard: nil
        case .space: .insert(" ")
        case .backspace: .deleteBackward
        case .returnKey: .insert("\n")
        }
    }
}

public enum KeyboardTextAction: Equatable, Sendable {
    case insert(String)
    case deleteBackward
}

public struct KeyboardLayout: Equatable, Sendable {
    public let allowsDictation: Bool
    public let showsFullAccessBanner: Bool
    public let basicKeys: [KeyboardKey]

    public init(hasFullAccess: Bool, needsInputModeSwitchKey: Bool) {
        allowsDictation = hasFullAccess
        showsFullAccessBanner = !hasFullAccess
        basicKeys = (needsInputModeSwitchKey ? [.nextKeyboard] : []) + [.space, .backspace, .returnKey]
    }
}
