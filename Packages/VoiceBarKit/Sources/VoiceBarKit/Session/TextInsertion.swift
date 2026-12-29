import Foundation

public enum TextInsertion {
    public static func prepare(_ transcript: String, after contextBefore: String?, autoSpace: Bool) -> String {
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard autoSpace, let previous = contextBefore?.last, let first = text.first else { return text }
        return needsSpace(between: previous, and: first) ? " " + text : text
    }

    private static func needsSpace(between previous: Character, and next: Character) -> Bool {
        guard previous.isLetter || previous.isNumber || isSpaceSeekingPunctuation(previous) else { return false }
        return !isClosingPunctuation(next)
    }

    private static func isSpaceSeekingPunctuation(_ character: Character) -> Bool {
        guard character.isPunctuation, let scalar = character.unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        case .openPunctuation, .initialPunctuation, .dashPunctuation, .connectorPunctuation: return false
        default: return !"\"'/".contains(character)
        }
    }

    private static func isClosingPunctuation(_ character: Character) -> Bool {
        guard let scalar = character.unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        case .closePunctuation, .finalPunctuation: return true
        default: return ".,;:!?…".contains(character)
        }
    }
}

public struct InsertionUndo: Equatable, Sendable {
    public private(set) var lastInserted: String?
    private var documentID: UUID?

    public init() {}

    public var canUndo: Bool { lastInserted != nil }

    public mutating func record(_ inserted: String, in documentID: UUID?) {
        lastInserted = inserted.isEmpty || documentID == nil ? nil : inserted
        self.documentID = documentID
    }

    public mutating func clear() {
        lastInserted = nil
    }

    public mutating func undo(contextBefore: String?, in documentID: UUID?) -> Int? {
        defer { lastInserted = nil }
        guard let documentID, documentID == self.documentID else { return nil }
        guard let inserted = lastInserted, let context = contextBefore else { return nil }
        let contextStillEndsWithInsertion = context.hasSuffix(inserted)
            || (!context.isEmpty && inserted.hasSuffix(context))
            || (context.isEmpty && inserted.hasSuffix("\n"))
        return contextStillEndsWithInsertion ? inserted.count : nil
    }
}
