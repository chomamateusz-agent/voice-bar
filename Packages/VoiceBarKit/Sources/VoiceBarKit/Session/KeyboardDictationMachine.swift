import Foundation

public enum KeyboardDictationState: Equatable, Sendable {
    case idle
    case connecting(requestID: UUID, since: Date, openedHostApp: Bool)
    case recording(requestID: UUID, startedAt: Date)
    case transcribing(requestID: UUID, since: Date)
    case error(message: String)

    public var requestID: UUID? {
        switch self {
        case .connecting(let id, _, _), .recording(let id, _), .transcribing(let id, _): id
        case .idle, .error: nil
        }
    }
}

public enum KeyboardDictationEvent: Equatable, Sendable {
    case micTapped(newRequestID: UUID, at: Date)
    case cancelTapped(at: Date)
    case errorDismissed
    case tick(at: Date, hostAlive: Bool)
    case snapshotChanged(SessionSnapshot, hostAlive: Bool, at: Date)
    case resultArrived(DictationResult)
    case disappeared(at: Date)
}

public enum KeyboardDictationEffect: Equatable, Sendable {
    case send(KeyboardCommand)
    case openHostApp(requestID: UUID)
    case insert(text: String, requestID: UUID)
    case recordOrigin(DictationOrigin)
    case discardResult(requestID: UUID)
}

public enum KeyboardDictationMessages {
    public static let hostUnreachable = "Nie udało się połączyć z aplikacją VoiceBar. Otwórz ją i spróbuj ponownie."
    public static let hostStopped = "Aplikacja VoiceBar przestała odpowiadać."
    public static let sessionEnded = "Sesja VoiceBar została zakończona."
    public static let notInserted = "Nie wstawiono tekstu. Znajdziesz go w Historii VoiceBar."
}

public struct KeyboardDictationMachine: Sendable {
    public static let ackTimeout: TimeInterval = 2
    public static let connectTimeout: TimeInterval = 15
    public static let silentHostTimeout: TimeInterval = 10

    public private(set) var state: KeyboardDictationState = .idle
    public private(set) var lastInsertedRequestID: UUID?
    public private(set) var abandonedRequestID: UUID?
    public var origin: DictationOrigin?
    public var documentID: UUID?
    private var deferredSnapshot: SessionSnapshot?

    public init(lastInsertedRequestID: UUID? = nil, origin: DictationOrigin? = nil, documentID: UUID? = nil) {
        self.lastInsertedRequestID = lastInsertedRequestID
        self.origin = origin
        self.documentID = documentID
    }

    public mutating func handle(_ event: KeyboardDictationEvent) -> [KeyboardDictationEffect] {
        switch event {
        case .micTapped(let newID, let now):
            return micTapped(newID: newID, at: now)

        case .cancelTapped(let now):
            guard let id = state.requestID else { return [] }
            return abandon(id) + [.send(KeyboardCommand(requestID: id, kind: .cancel, issuedAt: now))]

        case .errorDismissed:
            if case .error = state { state = .idle }
            return []

        case .tick(let now, let hostAlive):
            return tick(at: now, hostAlive: hostAlive)

        case .snapshotChanged(let snapshot, let hostAlive, let now):
            apply(snapshot, hostAlive: hostAlive, at: now)
            return []

        case .resultArrived(let result):
            return deliver(result)

        case .disappeared(let now):
            return disappeared(at: now)
        }
    }

    private mutating func disappeared(at now: Date) -> [KeyboardDictationEffect] {
        switch state {
        case .recording(let id, _):
            return abandon(id) + [.send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: now))]
        case .transcribing(let id, _):
            return abandon(id)
        case .connecting, .idle, .error:
            return []
        }
    }

    private mutating func abandon(_ requestID: UUID) -> [KeyboardDictationEffect] {
        abandonedRequestID = requestID
        state = .idle
        guard origin == nil || origin?.requestID == requestID else { return [] }
        let abandoned = DictationOrigin.abandoned(requestID)
        origin = abandoned
        return [.recordOrigin(abandoned)]
    }

    private func canAdopt(_ requestID: UUID) -> Bool {
        requestID != abandonedRequestID && origin?.permits(requestID, in: documentID) == true
    }

    private mutating func micTapped(newID: UUID, at now: Date) -> [KeyboardDictationEffect] {
        switch state {
        case .idle, .error:
            state = .connecting(requestID: newID, since: now, openedHostApp: false)
            let started = DictationOrigin(requestID: newID, documentID: documentID)
            origin = started
            return [.recordOrigin(started), .send(KeyboardCommand(requestID: newID, kind: .start, issuedAt: now))]
        case .connecting(let id, _, _):
            return abandon(id) + [.send(KeyboardCommand(requestID: id, kind: .cancel, issuedAt: now))]
        case .recording(let id, _):
            state = .transcribing(requestID: id, since: now)
            return [.send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: now))]
        case .transcribing:
            return []
        }
    }

    private mutating func tick(at now: Date, hostAlive: Bool) -> [KeyboardDictationEffect] {
        switch state {
        case .connecting(let id, let since, let opened):
            let waited = now.timeIntervalSince(since)
            if waited >= Self.connectTimeout {
                state = .error(message: KeyboardDictationMessages.hostUnreachable)
                return []
            }
            guard !opened, !hostAlive, waited >= Self.ackTimeout else { return [] }
            state = .connecting(requestID: id, since: since, openedHostApp: true)
            return [.openHostApp(requestID: id)]
        case .recording, .transcribing:
            if !hostAlive { state = .error(message: KeyboardDictationMessages.hostStopped) }
            return []
        case .idle:
            guard hostAlive, documentID != nil, let snapshot = deferredSnapshot else { return [] }
            apply(snapshot, hostAlive: hostAlive, at: now)
            return []
        case .error:
            return []
        }
    }

    private mutating func apply(_ snapshot: SessionSnapshot, hostAlive: Bool, at now: Date) {
        deferredSnapshot = nil
        let ownID = state.requestID
        let matches = snapshot.requestID != nil && snapshot.requestID == ownID

        switch (snapshot.phase, state) {
        case (.recording, .connecting) where matches:
            state = .recording(requestID: ownID!, startedAt: snapshot.recordingStartedAt ?? now)

        case (.transcribing, .connecting) where matches, (.transcribing, .recording) where matches:
            state = .transcribing(requestID: ownID!, since: now)

        case (.error, _) where matches:
            state = .error(message: snapshot.errorMessage ?? KeyboardDictationMessages.hostStopped)

        case (.inactive, .recording), (.inactive, .transcribing):
            state = .error(message: KeyboardDictationMessages.sessionEnded)

        case (.ready, .recording) where matches, (.ready, .transcribing) where matches:
            state = .idle

        case (.recording, .idle) where hostAlive:
            guard let id = snapshot.requestID, canAdopt(id) else { return deferUntilDocumentIsKnown(snapshot) }
            state = .recording(requestID: id, startedAt: snapshot.recordingStartedAt ?? now)

        case (.transcribing, .idle) where hostAlive:
            guard let id = snapshot.requestID, id != lastInsertedRequestID, canAdopt(id) else {
                return deferUntilDocumentIsKnown(snapshot)
            }
            state = .transcribing(requestID: id, since: now)

        default:
            break
        }
    }

    private mutating func deferUntilDocumentIsKnown(_ snapshot: SessionSnapshot) {
        if documentID == nil { deferredSnapshot = snapshot }
    }

    private mutating func deliver(_ result: DictationResult) -> [KeyboardDictationEffect] {
        let id = result.requestID
        guard id == state.requestID, id != lastInsertedRequestID else { return [] }
        let consumed = KeyboardDictationEffect.discardResult(requestID: id)
        if let message = result.errorMessage {
            state = .error(message: message)
            return [consumed]
        }
        guard origin?.permits(id, in: documentID) == true else {
            let effects = abandon(id) + [consumed]
            state = .error(message: KeyboardDictationMessages.notInserted)
            return effects
        }
        state = .idle
        guard let text = result.text, !text.isEmpty else { return [consumed] }
        lastInsertedRequestID = id
        return [.insert(text: text, requestID: id), consumed]
    }
}
