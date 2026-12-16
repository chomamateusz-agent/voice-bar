import Foundation

public struct CommandGate: Sendable {
    public static let staleAge: TimeInterval = 15

    private var lastAccepted: KeyboardCommand?

    public init() {}

    public mutating func accept(_ command: KeyboardCommand?, expecting requestID: UUID? = nil, at now: Date) -> KeyboardCommand? {
        guard let command, command != lastAccepted else { return nil }
        if let requestID, command.requestID != requestID { return nil }
        guard now.timeIntervalSince(command.issuedAt) < Self.staleAge else { return nil }
        lastAccepted = command
        return command
    }
}
