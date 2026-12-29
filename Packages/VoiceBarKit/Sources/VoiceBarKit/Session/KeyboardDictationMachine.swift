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
    public static let notInserted = "Nie wstawiono tekstu. Sprawdź Historię VoiceBar."
}

public struct KeyboardDictationMachine: Sendable {
    public static let ackTimeout: TimeInterval = 2
    public static let connectTimeout: TimeInterval = 15
    public static let silentHostTimeout: TimeInterval = 10
    public static let documentTimeout: TimeInterval = 2

    public private(set) var state: KeyboardDictationState = .idle
    public private(set) var lastInsertedRequestID: UUID?
    public private(set) var abandonedRequestID: UUID?
    public var origin: DictationOrigin?
    public var documentID: UUID?
    private var deferredResultID: UUID?
    private var deferredSince: Date?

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
            return apply(snapshot, hostAlive: hostAlive, at: now)

        case .resultArrived(let result):
            return deliver(result)

        case .disappeared(let now):
            return disappeared(at: now)
        }
    }

    private mutating func disappeared(at now: Date) -> [KeyboardDictationEffect] {
        deferredSince = nil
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
        deferredResultID = nil
        deferredSince = nil
        state = .idle
        guard origin == nil || origin?.requestID == requestID else { return [] }
        let abandoned = DictationOrigin.abandoned(requestID)
        origin = abandoned
        return [.recordOrigin(abandoned)]
    }

    private mutating func fail(_ requestID: UUID, message: String) -> [KeyboardDictationEffect] {
        let effects = abandon(requestID)
        state = .error(message: message)
        return effects
    }

    private func canAdopt(_ requestID: UUID) -> Bool {
        requestID != abandonedRequestID && origin?.permits(requestID, in: documentID) == true
    }

    public var awaitsDocumentID: Bool {
        guard state == .idle || deferredResultID != nil,
              let origin, let awaited = origin.documentID, awaited != documentID, !origin.isAbandoned else { return false }
        return origin.requestID != lastInsertedRequestID && origin.requestID != abandonedRequestID
    }

    private mutating func micTapped(newID: UUID, at now: Date) -> [KeyboardDictationEffect] {
        switch state {
        case .idle, .error:
            deferredResultID = nil
            deferredSince = nil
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
        if let id = deferredResultID { return awaitDocument(for: id, at: now) }
        switch state {
        case .connecting(let id, let since, let opened):
            let waited = now.timeIntervalSince(since)
            if waited >= Self.connectTimeout {
                return fail(id, message: KeyboardDictationMessages.hostUnreachable)
                    + [.send(KeyboardCommand(requestID: id, kind: .cancel, issuedAt: now))]
            }
            guard !opened, !hostAlive, waited >= Self.ackTimeout else { return [] }
            state = .connecting(requestID: id, since: since, openedHostApp: true)
            return [.openHostApp(requestID: id)]
        case .recording(let id, _):
            guard !hostAlive else { return [] }
            return fail(id, message: KeyboardDictationMessages.hostStopped)
                + [.send(KeyboardCommand(requestID: id, kind: .stop, issuedAt: now))]
        case .transcribing(let id, _):
            guard !hostAlive else { return [] }
            return fail(id, message: KeyboardDictationMessages.hostStopped)
        case .idle, .error:
            return []
        }
    }

    private mutating func awaitDocument(for requestID: UUID, at now: Date) -> [KeyboardDictationEffect] {
        guard documentID == nil else {
            deferredResultID = nil
            deferredSince = nil
            return []
        }
        let since = deferredSince ?? now
        deferredSince = since
        guard now.timeIntervalSince(since) >= Self.documentTimeout else { return [] }
        return fail(requestID, message: KeyboardDictationMessages.notInserted) + [.discardResult(requestID: requestID)]
    }

    private mutating func apply(_ snapshot: SessionSnapshot, hostAlive: Bool, at now: Date) -> [KeyboardDictationEffect] {
        let ownID = state.requestID
        let matches = snapshot.requestID != nil && snapshot.requestID == ownID

        switch (snapshot.phase, state) {
        case (.recording, .connecting) where matches:
            state = .recording(requestID: ownID!, startedAt: snapshot.recordingStartedAt ?? now)

        case (.transcribing, .connecting) where matches, (.transcribing, .recording) where matches:
            state = .transcribing(requestID: ownID!, since: now)

        case (.error, _) where matches:
            return fail(ownID!, message: snapshot.errorMessage ?? KeyboardDictationMessages.hostStopped)

        case (.inactive, .recording(let id, _)), (.inactive, .transcribing(let id, _)):
            guard deferredResultID == nil else { return [] }
            return fail(id, message: KeyboardDictationMessages.sessionEnded)

        case (.ready, .recording) where matches, (.ready, .transcribing) where matches:
            state = .idle

        case (.recording, .idle) where hostAlive:
            guard let id = snapshot.requestID, canAdopt(id) else { return [] }
            state = .recording(requestID: id, startedAt: snapshot.recordingStartedAt ?? now)

        case (.transcribing, .idle) where hostAlive:
            guard let id = snapshot.requestID, id != lastInsertedRequestID, canAdopt(id) else { return [] }
            state = .transcribing(requestID: id, since: now)

        default:
            break
        }
        return []
    }

    private mutating func deliver(_ result: DictationResult) -> [KeyboardDictationEffect] {
        let id = result.requestID
        guard id == state.requestID || (state == .idle && canAdopt(id)), id != lastInsertedRequestID else { return [] }
        let consumed = KeyboardDictationEffect.discardResult(requestID: id)
        if let message = result.errorMessage {
            return fail(id, message: message) + [consumed]
        }
        if documentID == nil, let origin, origin.requestID == id, !origin.isAbandoned, origin.documentID != nil {
            deferredResultID = id
            return []
        }
        guard origin?.permits(id, in: documentID) == true else {
            return fail(id, message: KeyboardDictationMessages.notInserted) + [consumed]
        }
        deferredResultID = nil
        deferredSince = nil
        state = .idle
        guard let text = result.text, !text.isEmpty else { return [consumed] }
        lastInsertedRequestID = id
        return [.insert(text: text, requestID: id), consumed]
    }
}
