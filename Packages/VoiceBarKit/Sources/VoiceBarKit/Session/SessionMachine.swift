import Foundation

public enum SessionState: Equatable, Sendable {
    case inactive
    case ready(idleDeadline: Date)
    case recording(requestID: UUID, startedAt: Date)
    case transcribing(requestID: UUID)
    case error(requestID: UUID?, message: String, idleDeadline: Date)
}

public enum SessionEvent: Equatable, Sendable {
    case activate(at: Date)
    case command(KeyboardCommand, at: Date)
    case recordingFailed(message: String, at: Date)
    case transcriptionFinished(requestID: UUID, text: String, at: Date)
    case transcriptionFailed(requestID: UUID, message: String, at: Date)
    case idleTimerFired(at: Date)
    case deactivate(at: Date)
}

public enum SessionEffect: Equatable, Sendable {
    case startSession
    case startCapture(requestID: UUID)
    case stopCaptureAndTranscribe(requestID: UUID)
    case discardCapture
    case cancelTranscription(requestID: UUID)
    case publishResult(DictationResult)
    case scheduleIdleTimer(deadline: Date)
    case endSession
}

public struct SessionMachine: Sendable {
    public private(set) var state: SessionState
    public private(set) var updatedAt: Date
    public var idleTimeout: TimeInterval

    public init(idleTimeout: TimeInterval, state: SessionState = .inactive, at date: Date = .distantPast) {
        self.idleTimeout = idleTimeout
        self.state = state
        self.updatedAt = date
    }

    public var isActive: Bool { state != .inactive }

    public var snapshot: SessionSnapshot {
        switch state {
        case .inactive:
            SessionSnapshot(phase: .inactive, updatedAt: updatedAt)
        case .ready(let deadline):
            SessionSnapshot(phase: .ready, idleDeadline: deadline, updatedAt: updatedAt)
        case .recording(let id, let startedAt):
            SessionSnapshot(phase: .recording, requestID: id, recordingStartedAt: startedAt, updatedAt: updatedAt)
        case .transcribing(let id):
            SessionSnapshot(phase: .transcribing, requestID: id, updatedAt: updatedAt)
        case .error(let id, let message, let deadline):
            SessionSnapshot(phase: .error, requestID: id, idleDeadline: deadline, errorMessage: message, updatedAt: updatedAt)
        }
    }

    public mutating func handle(_ event: SessionEvent) -> [SessionEffect] {
        switch event {
        case .activate(let now):
            guard state == .inactive else { return [] }
            return [.startSession] + becomeReady(at: now)

        case .command(let command, let now):
            return handle(command, at: now)

        case .recordingFailed(let message, let now):
            guard case .recording(let id, _) = state else { return [] }
            return [.discardCapture] + fail(id, message: message, at: now)

        case .transcriptionFinished(let requestID, let text, let now):
            guard state == .transcribing(requestID: requestID) else { return [] }
            return [.publishResult(.success(requestID, text: text, at: now))] + becomeReady(at: now)

        case .transcriptionFailed(let requestID, let message, let now):
            guard state == .transcribing(requestID: requestID) else { return [] }
            return fail(requestID, message: message, at: now)

        case .idleTimerFired(let now):
            switch state {
            case .ready(let deadline), .error(_, _, let deadline):
                guard now >= deadline else { return [.scheduleIdleTimer(deadline: deadline)] }
                transition(to: .inactive, at: now)
                return [.endSession]
            default:
                return []
            }

        case .deactivate(let now):
            let cleanup: [SessionEffect] = switch state {
            case .inactive: []
            case .recording: [.discardCapture]
            case .transcribing(let id): [.cancelTranscription(requestID: id)]
            case .ready, .error: []
            }
            guard state != .inactive else { return [] }
            transition(to: .inactive, at: now)
            return cleanup + [.endSession]
        }
    }

    private mutating func handle(_ command: KeyboardCommand, at now: Date) -> [SessionEffect] {
        switch (command.kind, state) {
        case (.start, .ready), (.start, .error):
            transition(to: .recording(requestID: command.requestID, startedAt: now), at: now)
            return [.startCapture(requestID: command.requestID)]

        case (.stop, .recording(let id, _)) where id == command.requestID:
            transition(to: .transcribing(requestID: id), at: now)
            return [.stopCaptureAndTranscribe(requestID: id)]

        case (.cancel, .recording(let id, _)) where id == command.requestID:
            return [.discardCapture] + becomeReady(at: now)

        case (.cancel, .transcribing(let id)) where id == command.requestID:
            return [.cancelTranscription(requestID: id)] + becomeReady(at: now)

        default:
            return []
        }
    }

    private mutating func becomeReady(at now: Date) -> [SessionEffect] {
        let deadline = now.addingTimeInterval(idleTimeout)
        transition(to: .ready(idleDeadline: deadline), at: now)
        return [.scheduleIdleTimer(deadline: deadline)]
    }

    private mutating func fail(_ requestID: UUID, message: String, at now: Date) -> [SessionEffect] {
        let deadline = now.addingTimeInterval(idleTimeout)
        transition(to: .error(requestID: requestID, message: message, idleDeadline: deadline), at: now)
        return [
            .publishResult(.failure(requestID, message: message, at: now)),
            .scheduleIdleTimer(deadline: deadline),
        ]
    }

    private mutating func transition(to newState: SessionState, at now: Date) {
        state = newState
        updatedAt = now
    }
}
