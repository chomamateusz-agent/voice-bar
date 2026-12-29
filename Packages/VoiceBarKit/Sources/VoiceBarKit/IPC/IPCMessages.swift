import Foundation

public enum KeyboardCommandKind: String, Codable, Sendable {
    case start
    case stop
    case cancel

    public var notification: IPCNotification {
        switch self {
        case .start: .start
        case .stop: .stop
        case .cancel: .cancel
        }
    }
}

public struct KeyboardCommand: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let kind: KeyboardCommandKind
    public let issuedAt: Date

    public init(requestID: UUID, kind: KeyboardCommandKind, issuedAt: Date) {
        self.requestID = requestID
        self.kind = kind
        self.issuedAt = issuedAt
    }
}

public enum SessionPhase: String, Codable, Sendable {
    case inactive
    case ready
    case recording
    case transcribing
    case error
}

public struct SessionSnapshot: Codable, Equatable, Sendable {
    public var phase: SessionPhase
    public var requestID: UUID?
    public var recordingStartedAt: Date?
    public var idleDeadline: Date?
    public var errorMessage: String?
    public var updatedAt: Date

    public init(
        phase: SessionPhase,
        requestID: UUID? = nil,
        recordingStartedAt: Date? = nil,
        idleDeadline: Date? = nil,
        errorMessage: String? = nil,
        updatedAt: Date
    ) {
        self.phase = phase
        self.requestID = requestID
        self.recordingStartedAt = recordingStartedAt
        self.idleDeadline = idleDeadline
        self.errorMessage = errorMessage
        self.updatedAt = updatedAt
    }

    public static func inactive(at date: Date) -> SessionSnapshot {
        SessionSnapshot(phase: .inactive, updatedAt: date)
    }
}

public struct Heartbeat: Codable, Equatable, Sendable {
    public let date: Date

    public init(date: Date) {
        self.date = date
    }

    public func isAlive(at now: Date, tolerance: TimeInterval = Heartbeat.defaultTolerance) -> Bool {
        now.timeIntervalSince(date) <= tolerance && date.timeIntervalSince(now) <= tolerance
    }

    public static let interval: TimeInterval = 0.5
    public static let defaultTolerance: TimeInterval = 2
}

public struct AudioLevel: Codable, Equatable, Sendable {
    public let requestID: UUID?
    public let level: Float
    public let date: Date

    public init(requestID: UUID?, level: Float, date: Date) {
        self.requestID = requestID
        self.level = min(max(level, 0), 1)
        self.date = date
    }
}

public struct DictationResult: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let text: String?
    public let errorMessage: String?
    public let createdAt: Date

    public init(requestID: UUID, text: String?, errorMessage: String?, createdAt: Date) {
        self.requestID = requestID
        self.text = text
        self.errorMessage = errorMessage
        self.createdAt = createdAt
    }

    public static func success(_ requestID: UUID, text: String, at date: Date) -> DictationResult {
        DictationResult(requestID: requestID, text: text, errorMessage: nil, createdAt: date)
    }

    public static func failure(_ requestID: UUID, message: String, at date: Date) -> DictationResult {
        DictationResult(requestID: requestID, text: nil, errorMessage: message, createdAt: date)
    }
}

public struct DictationOrigin: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let documentID: UUID?
    public let isAbandoned: Bool

    public init(requestID: UUID, documentID: UUID?, isAbandoned: Bool = false) {
        self.requestID = requestID
        self.documentID = documentID
        self.isAbandoned = isAbandoned
    }

    public static func abandoned(_ requestID: UUID) -> DictationOrigin {
        DictationOrigin(requestID: requestID, documentID: nil, isAbandoned: true)
    }

    public func permits(_ requestID: UUID, in documentID: UUID?) -> Bool {
        guard self.requestID == requestID, !isAbandoned, let origin = self.documentID, let documentID else { return false }
        return origin == documentID
    }
}

public struct KeyboardStatus: Codable, Equatable, Sendable {
    public let hasFullAccess: Bool
    public let lastSeen: Date

    public init(hasFullAccess: Bool, lastSeen: Date) {
        self.hasFullAccess = hasFullAccess
        self.lastSeen = lastSeen
    }
}
