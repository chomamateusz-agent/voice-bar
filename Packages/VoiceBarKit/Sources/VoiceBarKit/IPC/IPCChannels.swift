import Foundation

public protocol IPCPosting: Sendable {
    func post(_ notification: IPCNotification)
}

extension DarwinNotifier: IPCPosting {}

public struct KeyboardIPCClient: Sendable {
    public let store: AppGroupStore
    private let poster: any IPCPosting

    public init(store: AppGroupStore, poster: any IPCPosting = DarwinNotifier.shared) {
        self.store = store
        self.poster = poster
    }

    public func send(_ command: KeyboardCommand) throws {
        try store.write(command, to: .command)
        poster.post(command.kind.notification)
    }

    public func snapshot() -> SessionSnapshot? {
        store.read(SessionSnapshot.self, from: .snapshot)
    }

    public func heartbeat() -> Heartbeat? {
        store.read(Heartbeat.self, from: .heartbeat)
    }

    public func level() -> AudioLevel? {
        store.read(AudioLevel.self, from: .level)
    }

    public func result() -> DictationResult? {
        store.read(DictationResult.self, from: .result)
    }

    public func discardResult(for requestID: UUID) {
        guard result()?.requestID == requestID else { return }
        store.remove(.result)
    }

    public func origin() -> DictationOrigin? {
        store.read(DictationOrigin.self, from: .origin)
    }

    public func record(_ origin: DictationOrigin) throws {
        try store.write(origin, to: .origin)
    }

    public func isHostAlive(at now: Date) -> Bool {
        guard let heartbeat = heartbeat(), let snapshot = snapshot() else { return false }
        return snapshot.phase != .inactive && heartbeat.isAlive(at: now)
    }

    public func reportStatus(_ status: KeyboardStatus) throws {
        try store.write(status, to: .keyboardStatus)
        poster.post(.keyboardStatus)
    }
}

public struct HostIPCServer: Sendable {
    public let store: AppGroupStore
    private let poster: any IPCPosting

    public init(store: AppGroupStore, poster: any IPCPosting = DarwinNotifier.shared) {
        self.store = store
        self.poster = poster
    }

    public func pendingCommand() -> KeyboardCommand? {
        store.read(KeyboardCommand.self, from: .command)
    }

    public func publish(_ snapshot: SessionSnapshot) throws {
        try store.write(snapshot, to: .snapshot)
        poster.post(.state)
    }

    public func publish(_ level: AudioLevel) throws {
        try store.write(level, to: .level)
        poster.post(.level)
    }

    public func publish(_ result: DictationResult) throws {
        try store.write(result, to: .result)
        poster.post(.result)
    }

    public func beat(at date: Date) throws {
        try store.write(Heartbeat(date: date), to: .heartbeat)
    }

    public func keyboardStatus() -> KeyboardStatus? {
        store.read(KeyboardStatus.self, from: .keyboardStatus)
    }

    public func clearKeyboardStatus() {
        store.remove(.keyboardStatus)
    }
}
