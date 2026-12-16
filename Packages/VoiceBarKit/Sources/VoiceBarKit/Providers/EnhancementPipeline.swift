import Foundation

public struct EnhancementOutcome: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case passthrough
        case enhanced
        case fallback(TranscriptionError)
    }

    public let text: String
    public let status: Status

    public init(text: String, status: Status) {
        self.text = text
        self.status = status
    }
}

public struct EnhancementPipeline: Sendable {
    private let enhancer: (any TextEnhancer)?
    private let timeout: TimeInterval

    public init(enhancer: (any TextEnhancer)?, timeout: TimeInterval = 8) {
        precondition(timeout.isFinite && timeout >= 0, "Timeout must be finite and nonnegative")
        self.enhancer = enhancer
        self.timeout = timeout
    }

    public func process(_ transcript: String, language: TranscriptionLanguage) async -> EnhancementOutcome {
        guard let enhancer else {
            return EnhancementOutcome(text: transcript, status: .passthrough)
        }
        guard !Task.isCancelled else {
            return EnhancementOutcome(text: transcript, status: .fallback(.cancelled))
        }
        let result = await withTaskGroup(of: Result<String, TranscriptionError>.self) { group in
            group.addTask {
                do throws(TranscriptionError) {
                    return .success(try await enhancer.enhance(transcript, language: language))
                } catch {
                    return .failure(error)
                }
            }
            group.addTask {
                do {
                    try await Task.sleep(for: .seconds(timeout))
                    return .failure(.timeout)
                } catch {
                    return .failure(.cancelled)
                }
            }
            let first = await group.next() ?? .failure(.cancelled)
            group.cancelAll()
            return first
        }
        guard !Task.isCancelled else {
            return EnhancementOutcome(text: transcript, status: .fallback(.cancelled))
        }
        switch result {
        case .failure(let error):
            return EnhancementOutcome(text: transcript, status: .fallback(error))
        case .success(let output):
            let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else {
                return EnhancementOutcome(text: transcript, status: .fallback(.emptyTranscript))
            }
            guard text.count <= transcript.count * 2 + 40 else {
                return EnhancementOutcome(text: transcript, status: .fallback(.invalidResponse))
            }
            return EnhancementOutcome(text: text, status: .enhanced)
        }
    }
}
