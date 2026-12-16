import Foundation
import Observation
import os
import VoiceBarKit

enum DictationOutcome: Sendable {
    case success(text: String, rawText: String, enhanced: Bool)
    case failure(TranscriptionError)
}

@MainActor
@Observable
final class DictationCoordinator {
    private(set) var state: SessionState = .inactive
    private(set) var level: Float = 0
    private(set) var lastResult: DictationResult?

    let settingsStore: SettingsStore
    let secrets: any SecretStore
    let history: HistoryStore?
    let failedTakes: FailedTakeStore?

    @ObservationIgnored private let ipc: HostIPCServer?
    @ObservationIgnored private let liveActivity = LiveActivityController()
    @ObservationIgnored private var machine: SessionMachine
    @ObservationIgnored private var capture: AudioCapture?
    @ObservationIgnored private var observation: DarwinNotifier.Observation?
    @ObservationIgnored private var heartbeatTask: Task<Void, Never>?
    @ObservationIgnored private var idleTask: Task<Void, Never>?
    @ObservationIgnored private var transcriptionTask: Task<Void, Never>?
    @ObservationIgnored private var lastLevelPublish = Date.distantPast
    @ObservationIgnored private var handledCommandID: UUID?

    private static let logger = Logger(subsystem: AppIdentity.appBundleID, category: "session")
    private static let minimumTakeDuration: TimeInterval = 0.3
    private static let staleCommandAge: TimeInterval = 15

    init(
        settingsStore: SettingsStore = SettingsStore(),
        secrets: any SecretStore = KeychainSecretStore(accessGroup: AppIdentity.keychainAccessGroup()),
        groupStore: AppGroupStore? = AppGroupStore.shared()
    ) {
        self.settingsStore = settingsStore
        self.secrets = secrets
        ipc = groupStore.map { HostIPCServer(store: $0) }
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppIdentity.appGroup)
            ?? URL.applicationSupportDirectory
        history = try? HistoryStore(directory: container.appending(path: "history", directoryHint: .isDirectory))
        failedTakes = try? FailedTakeStore(directory: container.appending(path: "failed-take", directoryHint: .isDirectory))
        machine = SessionMachine(idleTimeout: settingsStore.load().idleTimeout.timeInterval)
        observation = DarwinNotifier.shared.observe([.start, .stop, .cancel]) { [weak self] _ in
            Task { @MainActor in self?.handlePendingCommand() }
        }
        try? ipc?.publish(SessionSnapshot.inactive(at: .now))
        liveActivity.endOrphanedActivities()
    }

    var isActive: Bool { machine.isActive }

    func startSession() {
        machine.idleTimeout = settingsStore.load().idleTimeout.timeInterval
        send(.activate(at: .now))
    }

    func endSession() {
        send(.deactivate(at: .now))
    }

    func toggleRecording() {
        switch state {
        case .recording(let id, _):
            send(.command(KeyboardCommand(requestID: id, kind: .stop, issuedAt: .now), at: .now))
        case .ready, .error:
            send(.command(KeyboardCommand(requestID: UUID(), kind: .start, issuedAt: .now), at: .now))
        case .inactive:
            startSession()
            send(.command(KeyboardCommand(requestID: UUID(), kind: .start, issuedAt: .now), at: .now))
        case .transcribing:
            break
        }
    }

    func handle(url: URL) -> AppRoute? {
        guard url.scheme == AppIdentity.urlScheme else { return nil }
        switch url.host() {
        case "record":
            let requestID = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "request" }?.value
                .flatMap(UUID.init(uuidString:))
            if !machine.isActive { startSession() }
            handlePendingCommand(expecting: requestID)
            return .home
        case "settings":
            return .settings
        default:
            return .home
        }
    }

    func keyboardStatus() -> KeyboardStatus? {
        ipc?.keyboardStatus()
    }

    func handlePendingCommand(expecting requestID: UUID? = nil) {
        guard let command = ipc?.pendingCommand(), command.requestID != handledCommandID else { return }
        if let requestID, command.requestID != requestID { return }
        guard Date.now.timeIntervalSince(command.issuedAt) < Self.staleCommandAge else { return }
        handledCommandID = command.requestID
        if command.kind == .start, !machine.isActive { startSession() }
        send(.command(command, at: .now))
    }

    private func send(_ event: SessionEvent) {
        let effects = machine.handle(event)
        state = machine.state
        for effect in effects { perform(effect) }
        publishState()
    }

    private func publishState() {
        let snapshot = machine.snapshot
        do {
            try ipc?.publish(snapshot)
        } catch {
            Self.logger.error("Publishing session state failed: \(error.localizedDescription, privacy: .public)")
        }
        liveActivity.update(with: snapshot)
    }

    private func perform(_ effect: SessionEffect) {
        switch effect {
        case .startSession:
            beginAudioSession()
        case .startCapture:
            if capture?.running != true { beginAudioSession() }
            capture?.beginTake()
        case .stopCaptureAndTranscribe(let requestID):
            let samples = capture?.finishTake() ?? []
            level = 0
            transcribe(samples: samples, requestID: requestID)
        case .discardCapture:
            capture?.discardTake()
            level = 0
        case .cancelTranscription:
            transcriptionTask?.cancel()
            transcriptionTask = nil
        case .publishResult(let result):
            lastResult = result
            do {
                try ipc?.publish(result)
            } catch {
                Self.logger.error("Publishing result failed: \(error.localizedDescription, privacy: .public)")
            }
        case .scheduleIdleTimer(let deadline):
            scheduleIdleTimer(deadline)
        case .endSession:
            tearDown()
        }
    }

    private func beginAudioSession() {
        let capture = capture ?? AudioCapture { [weak self] value in
            Task { @MainActor in self?.receiveLevel(value) }
        }
        self.capture = capture
        do {
            try capture.start()
            startHeartbeat()
        } catch {
            send(.recordingFailed(message: error.userMessage, at: .now))
        }
    }

    private func tearDown() {
        capture?.stop()
        level = 0
        heartbeatTask?.cancel()
        heartbeatTask = nil
        idleTask?.cancel()
        idleTask = nil
        transcriptionTask?.cancel()
        transcriptionTask = nil
        liveActivity.end()
    }

    private func startHeartbeat() {
        guard heartbeatTask == nil else { return }
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.beat()
                try? await Task.sleep(for: .seconds(Heartbeat.interval))
            }
        }
    }

    private func beat() {
        try? ipc?.beat(at: .now)
    }

    private func scheduleIdleTimer(_ deadline: Date) {
        idleTask?.cancel()
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.send(.idleTimerFired(at: .now))
        }
    }

    private func receiveLevel(_ value: Float) {
        guard case .recording(let requestID, _) = machine.state else { return }
        level = value
        let now = Date.now
        guard now.timeIntervalSince(lastLevelPublish) >= 0.1 else { return }
        lastLevelPublish = now
        try? ipc?.publish(AudioLevel(requestID: requestID, level: value, date: now))
    }

    private func transcribe(samples: [Int16], requestID: UUID) {
        let payload = AudioPayload.wav(samples: samples, sampleRate: Int(AudioCapture.sampleRate))
        guard payload.duration >= Self.minimumTakeDuration else {
            send(.transcriptionFailed(requestID: requestID, message: TranscriptionError.audioUnavailable.userMessage, at: .now))
            return
        }
        let settings = settingsStore.load()
        let provider = settings.transcriptionProvider
        let model = settings.transcriptionModel(for: provider)
        let secrets = secrets
        transcriptionTask = Task { [weak self] in
            let outcome = await Self.run(payload: payload, provider: provider, model: model, settings: settings, secrets: secrets)
            guard !Task.isCancelled else { return }
            self?.finish(outcome, requestID: requestID, payload: payload, provider: provider, model: model, language: settings.language)
        }
    }

    private func finish(
        _ outcome: DictationOutcome,
        requestID: UUID,
        payload: AudioPayload,
        provider: ProviderID,
        model: String,
        language: TranscriptionLanguage
    ) {
        transcriptionTask = nil
        switch outcome {
        case .success(let text, let rawText, let enhanced):
            record(text: text, rawText: rawText, enhanced: enhanced, provider: provider, model: model, language: language)
            try? failedTakes?.clear()
            send(.transcriptionFinished(requestID: requestID, text: text, at: .now))
        case .failure(let error):
            if error != .cancelled {
                let metadata = FailedTakeMetadata(
                    requestID: requestID,
                    createdAt: .now,
                    provider: provider,
                    model: model,
                    language: language,
                    duration: payload.duration
                )
                try? failedTakes?.save(audio: payload.data, metadata: metadata)
            }
            send(.transcriptionFailed(requestID: requestID, message: error.userMessage, at: .now))
        }
    }

    func retryFailedTake(provider: ProviderID, model: String) async -> DictationOutcome {
        guard let take = try? failedTakes?.latest() else { return .failure(.audioUnavailable) }
        var settings = settingsStore.load()
        settings.language = take.metadata.language
        let payload = AudioPayload(data: take.audio, duration: take.metadata.duration)
        let outcome = await Self.run(payload: payload, provider: provider, model: model, settings: settings, secrets: secrets)
        if case .success(let text, let rawText, let enhanced) = outcome {
            record(text: text, rawText: rawText, enhanced: enhanced, provider: provider, model: model, language: settings.language)
            try? failedTakes?.clear()
        }
        return outcome
    }

    private func record(text: String, rawText: String, enhanced: Bool, provider: ProviderID, model: String, language: TranscriptionLanguage) {
        let entry = HistoryEntry(
            id: UUID(),
            createdAt: .now,
            text: text,
            rawText: enhanced ? rawText : nil,
            provider: provider,
            model: model,
            language: language,
            enhanced: enhanced
        )
        do {
            try history?.add(entry)
        } catch {
            Self.logger.error("Saving history failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated static func run(
        payload: AudioPayload,
        provider: ProviderID,
        model: String,
        settings: AppSettings,
        secrets: any SecretStore
    ) async -> DictationOutcome {
        let transcript: Transcript
        do {
            guard let apiKey = try secrets.apiKey(for: provider), !apiKey.isEmpty else {
                return .failure(.missingAPIKey(provider))
            }
            let client = TranscriptionProviders.make(provider, configuration: ProviderConfiguration(apiKey: apiKey, model: model))
            transcript = try await client.transcribe(audio: payload, language: settings.language)
        } catch {
            return .failure(TranscriptionError(wrapping: error))
        }
        let raw = transcript.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return .failure(.emptyTranscript) }
        guard settings.enhancementEnabled else { return .success(text: raw, rawText: raw, enhanced: false) }

        let enhancementProvider = settings.enhancementProvider
        let enhancementKey = (try? secrets.apiKey(for: enhancementProvider)) ?? nil
        let enhancer = enhancementKey.flatMap { key in
            TextEnhancers.make(
                enhancementProvider,
                configuration: ProviderConfiguration(apiKey: key, model: settings.enhancementModel(for: enhancementProvider))
            )
        }
        let outcome = await EnhancementPipeline(enhancer: enhancer).process(raw, language: settings.language)
        if case .fallback(let error) = outcome.status {
            logger.notice("Enhancement fell back to raw text: \(String(describing: error), privacy: .public)")
        }
        let enhanced = outcome.status == .enhanced
        return .success(text: outcome.text, rawText: raw, enhanced: enhanced)
    }

    nonisolated static func testConnection(provider: ProviderID, apiKey: String) async -> TranscriptionError? {
        let model = ModelCatalog.defaultTranscriptionModel(for: provider)
        let client = TranscriptionProviders.make(provider, configuration: ProviderConfiguration(apiKey: apiKey, model: model))
        do {
            try await client.testConnection()
            return nil
        } catch {
            return TranscriptionError(wrapping: error)
        }
    }
}

extension TranscriptionError {
    init(wrapping error: any Error) {
        switch error {
        case let error as TranscriptionError: self = error
        case is CancellationError: self = .cancelled
        case let error as URLError where error.code == .cancelled: self = .cancelled
        case let error as URLError where error.code == .timedOut: self = .timeout
        default: self = .network(error.localizedDescription)
        }
    }
}
