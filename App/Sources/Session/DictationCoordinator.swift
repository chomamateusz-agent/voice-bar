import AVFAudio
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
    private(set) var failedTakeRevision = 0

    let settingsStore: SettingsStore
    let secrets: any SecretStore
    let history: HistoryStore?
    let failedTakes: FailedTakeStore?

    private let ipc: HostIPCServer?
    private let liveActivity = LiveActivityController()
    @ObservationIgnored private var machine: SessionMachine
    @ObservationIgnored private var capture: AudioCapture?
    @ObservationIgnored private var observation: DarwinNotifier.Observation?
    @ObservationIgnored private var heartbeatTask: Task<Void, Never>?
    @ObservationIgnored private var idleTask: Task<Void, Never>?
    @ObservationIgnored private var transcriptionTask: Task<Void, Never>?
    @ObservationIgnored private var takeLimitTask: Task<Void, Never>?
    @ObservationIgnored private var audioObservers: [any NSObjectProtocol] = []
    @ObservationIgnored private var isInterrupted = false
    @ObservationIgnored private var lastLevelPublish = Date.distantPast
    @ObservationIgnored private var commandGate = CommandGate()

    nonisolated private static let logger = Logger(subsystem: AppIdentity.appBundleID, category: "session")
    private static let minimumTakeDuration: TimeInterval = 0.3
    private static let maximumTakeDuration: TimeInterval = 10 * 60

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
        failedTakes = try? FailedTakeStore(directory: URL.applicationSupportDirectory.appending(path: "failed-take", directoryHint: .isDirectory))
        machine = SessionMachine(idleTimeout: settingsStore.load().idleTimeout.timeInterval)
        observation = DarwinNotifier.shared.observe([.start, .stop, .cancel]) { [weak self] _ in
            Task { @MainActor in self?.handlePendingCommand() }
        }
        try? ipc?.publish(SessionSnapshot.inactive(at: .now))
        liveActivity.endOrphanedActivities()
        purgeExpiredFailedTake()
        observeAudioSession()
    }

    var isActive: Bool { machine.isActive }

    func appDidBecomeActive() {
        liveActivity.update(with: machine.snapshot)
        purgeExpiredFailedTake()
    }

    func startSession() {
        machine.idleTimeout = settingsStore.load().idleTimeout.timeInterval
        send(.activate(at: .now))
    }

    func endSession() {
        send(.deactivate(at: .now))
    }

    func idleTimeoutDidChange() {
        send(.idleTimeoutChanged(settingsStore.load().idleTimeout.timeInterval, at: .now))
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
        guard let command = commandGate.accept(ipc?.pendingCommand(), expecting: requestID, at: .now) else { return }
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
        case .startCapture(let requestID):
            guard (capture?.running == true && !isInterrupted) || beginAudioSession() else { return }
            beginTake(for: requestID)
        case .stopCaptureAndTranscribe(let requestID):
            cancelTakeLimit()
            let samples = capture?.finishTake() ?? []
            level = 0
            transcribe(samples: samples, requestID: requestID)
        case .discardCapture:
            cancelTakeLimit()
            capture?.discardTake()
            level = 0
        case .preserveCapture(let requestID):
            cancelTakeLimit()
            let samples = capture?.finishTake() ?? []
            level = 0
            preserve(samples: samples, requestID: requestID)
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

    @discardableResult
    private func beginAudioSession() -> Bool {
        startHeartbeat()
        if AudioCapture.permissionUndetermined {
            Task { [weak self] in
                let granted = await AudioCapture.requestPermission()
                self?.microphonePermissionResolved(granted: granted)
            }
            return false
        }
        let capture = capture ?? AudioCapture { [weak self] value in
            Task { @MainActor in self?.receiveLevel(value) }
        }
        self.capture = capture
        do {
            if isInterrupted { try capture.restart() } else { try capture.start() }
            isInterrupted = false
            return true
        } catch {
            send(.recordingFailed(message: error.userMessage, at: .now))
            return false
        }
    }

    private func microphonePermissionResolved(granted: Bool) {
        guard machine.isActive else { return }
        guard granted else {
            send(.recordingFailed(message: AudioCaptureError.permissionDenied.userMessage, at: .now))
            return
        }
        guard beginAudioSession(), case .recording(let requestID, _) = machine.state, capture?.isCapturing != true else { return }
        beginTake(for: requestID)
    }

    private func beginTake(for requestID: UUID) {
        capture?.beginTake()
        scheduleTakeLimit(for: requestID)
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default
        audioObservers = [
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] notification in
                guard let type = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                    .flatMap(AVAudioSession.InterruptionType.init(rawValue:)) else { return }
                MainActor.assumeIsolated { self?.audioInterrupted(began: type == .began) }
            },
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.audioConfigurationChanged() }
            },
            center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.restartAudio(discardingEngine: true) }
            },
        ]
    }

    private func audioConfigurationChanged() {
        guard !isInterrupted, capture?.isStarted == true else { return }
        restartAudio(discardingEngine: false)
    }

    private func audioInterrupted(began: Bool) {
        isInterrupted = began
        guard machine.isActive else { return }
        if began {
            failRecordingIfNeeded(.interrupted)
        } else {
            restartAudio(discardingEngine: false)
        }
    }

    private func restartAudio(discardingEngine: Bool) {
        guard machine.isActive else { return }
        if discardingEngine {
            failRecordingIfNeeded(.interrupted)
            capture?.stop()
            capture = nil
            beginAudioSession()
            return
        }
        do {
            try capture?.restart()
        } catch {
            reportCaptureFailure(error)
        }
    }

    private func failRecordingIfNeeded(_ error: AudioCaptureError) {
        guard case .recording = machine.state else { return }
        reportCaptureFailure(error)
    }

    private func reportCaptureFailure(_ error: AudioCaptureError) {
        let keepsTake = failedTakes != nil && (capture?.takeDuration ?? 0) >= Self.minimumTakeDuration
        let message = keepsTake ? AudioCaptureError.interruptedWithTake : error.userMessage
        send(.recordingFailed(message: message, at: .now))
    }

    private func scheduleTakeLimit(for requestID: UUID) {
        takeLimitTask?.cancel()
        takeLimitTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.maximumTakeDuration))
            guard !Task.isCancelled else { return }
            self?.send(.command(KeyboardCommand(requestID: requestID, kind: .stop, issuedAt: .now), at: .now))
        }
    }

    private func cancelTakeLimit() {
        takeLimitTask?.cancel()
        takeLimitTask = nil
    }

    private func purgeExpiredFailedTake() {
        let failedTakes = failedTakes
        Task { await Self.offMainActor { _ = try? failedTakes?.latestMetadata() } }
    }

    private func tearDown() {
        cancelTakeLimit()
        isInterrupted = false
        capture?.stop()
        level = 0
        heartbeatTask?.cancel()
        heartbeatTask = nil
        idleTask?.cancel()
        idleTask = nil
        transcriptionTask?.cancel()
        transcriptionTask = nil
        liveActivity.end()
        purgeExpiredFailedTake()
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
        let sampleRate = Int(AudioCapture.sampleRate)
        guard Double(samples.count) / Double(sampleRate) >= Self.minimumTakeDuration else {
            send(.transcriptionFailed(requestID: requestID, message: TranscriptionError.audioUnavailable.userMessage, at: .now))
            return
        }
        let settings = settingsStore.load()
        let provider = settings.transcriptionProvider
        let model = settings.transcriptionModel(for: provider)
        let secrets = secrets
        let failedTakes = failedTakes
        let recordedAt = Date.now
        let backgroundTime = BackgroundTime(name: "transcribe-take")
        transcriptionTask = Task { [weak self] in
            defer { backgroundTime.end() }
            let payload = await Self.offMainActor { AudioPayload.wav(samples: samples, sampleRate: sampleRate) }
            let outcome = await Self.run(payload: payload, provider: provider, model: model, settings: settings, secrets: secrets)
            guard !Task.isCancelled else { return }
            if case .failure(let error) = outcome, error != .cancelled {
                let metadata = FailedTakeMetadata(
                    requestID: requestID,
                    createdAt: recordedAt,
                    provider: provider,
                    model: model,
                    language: settings.language,
                    duration: payload.duration
                )
                await Self.offMainActor { try? failedTakes?.save(audio: payload.data, metadata: metadata) }
                guard !Task.isCancelled else { return }
            }
            self?.failedTakeRevision += 1
            self?.finish(outcome, requestID: requestID, provider: provider, model: model, language: settings.language)
        }
    }

    private func preserve(samples: [Int16], requestID: UUID) {
        let sampleRate = Int(AudioCapture.sampleRate)
        guard let failedTakes, Double(samples.count) / Double(sampleRate) >= Self.minimumTakeDuration else { return }
        let settings = settingsStore.load()
        let provider = settings.transcriptionProvider
        let model = settings.transcriptionModel(for: provider)
        let recordedAt = Date.now
        let backgroundTime = BackgroundTime(name: "preserve-take")
        Task {
            await Self.offMainActor {
                let payload = AudioPayload.wav(samples: samples, sampleRate: sampleRate)
                let metadata = FailedTakeMetadata(
                    requestID: requestID,
                    createdAt: recordedAt,
                    provider: provider,
                    model: model,
                    language: settings.language,
                    duration: payload.duration
                )
                do {
                    try failedTakes.save(audio: payload.data, metadata: metadata)
                } catch {
                    Self.logger.error("Preserving an interrupted take failed: \(error.localizedDescription, privacy: .public)")
                }
            }
            failedTakeRevision += 1
            backgroundTime.end()
        }
    }

    private func finish(
        _ outcome: DictationOutcome,
        requestID: UUID,
        provider: ProviderID,
        model: String,
        language: TranscriptionLanguage
    ) {
        transcriptionTask = nil
        switch outcome {
        case .success(let text, let rawText, let enhanced):
            record(text: text, rawText: rawText, enhanced: enhanced, provider: provider, model: model, language: language)
            send(.transcriptionFinished(requestID: requestID, text: text, at: .now))
        case .failure(let error):
            send(.transcriptionFailed(requestID: requestID, message: error.userMessage, at: .now))
        }
    }

    func retryFailedTake(requestID: UUID, provider: ProviderID, model: String) async -> DictationOutcome {
        let backgroundTime = BackgroundTime(name: "retry-take")
        defer { backgroundTime.end() }
        let failedTakes = failedTakes
        guard let take = await Self.offMainActor({ (try? failedTakes?.latest()) ?? nil }),
              take.metadata.requestID == requestID else { return .failure(.audioUnavailable) }
        var settings = settingsStore.load()
        settings.language = take.metadata.language
        let payload = AudioPayload(data: take.audio, duration: take.metadata.duration)
        let outcome = await Self.run(payload: payload, provider: provider, model: model, settings: settings, secrets: secrets)
        if case .success(let text, let rawText, let enhanced) = outcome {
            record(text: text, rawText: rawText, enhanced: enhanced, provider: provider, model: model, language: settings.language)
            await Self.offMainActor { try? failedTakes?.clear(requestID: take.metadata.requestID) }
        }
        return outcome
    }

    @concurrent
    nonisolated private static func offMainActor<Value: Sendable>(_ work: @Sendable () -> Value) async -> Value {
        work()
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
