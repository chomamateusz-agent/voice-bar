import Foundation
import os

public enum DictationOutcome: Equatable, Sendable {
    case success(text: String, rawText: String, enhanced: Bool)
    case failure(TranscriptionError)
}

public struct DictationPipeline: Sendable {
    private static let logger = Logger(subsystem: AppIdentity.appBundleID, category: "pipeline")

    private let secrets: any SecretStore
    private let settingsStore: SettingsStore
    private let session: URLSession

    public init(secrets: any SecretStore, settingsStore: SettingsStore, session: URLSession = .shared) {
        self.secrets = secrets
        self.settingsStore = settingsStore
        self.session = session
    }

    @concurrent
    public func run(
        payload: AudioPayload,
        metadata: FailedTakeMetadata,
        settings: AppSettings,
        inFlight: FailedTakeStore?,
        failedTakes: FailedTakeStore?
    ) async -> DictationOutcome {
        guard !Task.isCancelled else { return .failure(.cancelled) }
        try? inFlight?.save(audio: payload.data, metadata: metadata)
        let outcome = await run(payload: payload, provider: metadata.provider, model: metadata.model, settings: settings)
        var isSettled = true
        if case .failure(let error) = outcome, error != .cancelled, !Task.isCancelled {
            isSettled = (try? failedTakes?.save(audio: payload.data, metadata: metadata)) != nil
        }
        if Task.isCancelled {
            try? failedTakes?.clear(requestID: metadata.requestID)
            isSettled = true
        }
        if isSettled { try? inFlight?.clear(requestID: metadata.requestID) }
        return outcome
    }

    public func run(payload: AudioPayload, provider: ProviderID, model: String, settings: AppSettings) async -> DictationOutcome {
        let transcript: Transcript
        do {
            let client = TranscriptionProviders.make(provider, configuration: try configuration(for: provider, model: model))
            transcript = try await client.transcribe(audio: payload, language: settings.language)
        } catch {
            return .failure(TranscriptionError(wrapping: error))
        }
        let raw = transcript.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return .failure(.emptyTranscript) }
        guard settings.enhancementEnabled else { return .success(text: raw, rawText: raw, enhanced: false) }

        let enhancementProvider = settings.enhancementProvider
        let enhancementModel = settings.enhancementModel(for: enhancementProvider)
        let enhancer = (try? configuration(for: enhancementProvider, model: enhancementModel))
            .flatMap { TextEnhancers.make(enhancementProvider, configuration: $0) }
        let outcome = await EnhancementPipeline(enhancer: enhancer).process(raw, language: settings.language)
        if case .fallback(let error) = outcome.status {
            Self.logger.notice("Enhancement fell back to raw text: \(String(describing: error), privacy: .public)")
        }
        return .success(text: outcome.text, rawText: raw, enhanced: outcome.status == .enhanced)
    }

    // Reads consent from the store, not from the caller's snapshot, so a revocation stops every later request.
    private func configuration(for provider: ProviderID, model: String) throws -> ProviderConfiguration {
        let apiKey = try secrets.apiKey(for: provider, consentedIn: settingsStore.load())
        return ProviderConfiguration(apiKey: apiKey, model: model, session: session)
    }
}

extension TranscriptionError {
    public init(wrapping error: any Error) {
        switch error {
        case let error as TranscriptionError: self = error
        case is CancellationError: self = .cancelled
        case let error as URLError where error.code == .cancelled: self = .cancelled
        case let error as URLError where error.code == .timedOut: self = .timeout
        default: self = .network(error.localizedDescription)
        }
    }
}
