import Foundation
import Testing
import os
@testable import VoiceBarKit

struct EnhancementPipelineTests {
    private struct StubEnhancer: TextEnhancer {
        let provider: ProviderID = .openAI
        let result: Result<String, TranscriptionError>

        func enhance(_ transcript: String, language: TranscriptionLanguage) async throws(TranscriptionError) -> String {
            try result.get()
        }
    }

    private final class SlowEnhancer: TextEnhancer, Sendable {
        let provider: ProviderID = .openAI
        private let cancellation = OSAllocatedUnfairLock(initialState: false)
        var wasCancelled: Bool { cancellation.withLock { $0 } }

        func enhance(_ transcript: String, language: TranscriptionLanguage) async throws(TranscriptionError) -> String {
            do {
                try await Task.sleep(for: .seconds(60))
                return "Unexpected completion"
            } catch {
                cancellation.withLock { $0 = true }
                throw .cancelled
            }
        }
    }

    private struct EchoEnhancer: TextEnhancer {
        let provider: ProviderID = .groq

        func enhance(_ transcript: String, language: TranscriptionLanguage) async throws(TranscriptionError) -> String {
            "\(transcript) \(language.rawValue)"
        }
    }

    @Test func nilEnhancerPreservesRawText() async {
        let raw = "  yyy hello\n"
        let outcome = await EnhancementPipeline(enhancer: nil).process(raw, language: .auto)
        #expect(outcome == EnhancementOutcome(text: raw, status: .passthrough))
    }

    @Test func successfulEnhancementIsTrimmed() async {
        let enhancer = StubEnhancer(result: .success("  Hello.\n"))
        let outcome = await EnhancementPipeline(enhancer: enhancer).process("hello", language: .english)
        #expect(outcome == EnhancementOutcome(text: "Hello.", status: .enhanced))
    }

    @Test(arguments: TranscriptionLanguage.allCases)
    func forwardsInputAndLanguage(language: TranscriptionLanguage) async {
        let outcome = await EnhancementPipeline(enhancer: EchoEnhancer()).process("raw", language: language)
        #expect(outcome == EnhancementOutcome(text: "raw \(language.rawValue)", status: .enhanced))
    }

    @Test(arguments: [
        TranscriptionError.timeout, .cancelled, .invalidResponse, .missingAPIKey(.openAI),
        .unauthorized(nil), .rateLimited(nil), .invalidRequest(nil), .server(status: 500, message: nil),
        .network("Offline"), .emptyTranscript,
    ])
    func errorsFallBackToUnmodifiedInput(error: TranscriptionError) async {
        let raw = "  yyy raw\n"
        let outcome = await EnhancementPipeline(enhancer: StubEnhancer(result: .failure(error)))
            .process(raw, language: .auto)
        #expect(outcome == EnhancementOutcome(text: raw, status: .fallback(error)))
    }

    @Test func timeoutCancelsTheRequestAndPreservesInput() async {
        let enhancer = SlowEnhancer()
        let clock = ContinuousClock()
        let start = clock.now
        let outcome = await EnhancementPipeline(enhancer: enhancer, timeout: 0.02).process("raw", language: .auto)
        #expect(outcome == EnhancementOutcome(text: "raw", status: .fallback(.timeout)))
        #expect(enhancer.wasCancelled)
        #expect(start.duration(to: clock.now) < .seconds(2))
    }

    @Test func quickSuccessDoesNotWaitForTimeout() async {
        let clock = ContinuousClock()
        let start = clock.now
        let outcome = await EnhancementPipeline(enhancer: StubEnhancer(result: .success("Good.")), timeout: 60)
            .process("good", language: .english)
        #expect(outcome.status == .enhanced)
        #expect(start.duration(to: clock.now) < .seconds(2))
    }

    @Test(arguments: ["", " \n\t "])
    func emptyOutputFallsBack(output: String) async {
        let raw = "  raw\n"
        let outcome = await EnhancementPipeline(enhancer: StubEnhancer(result: .success(output)))
            .process(raw, language: .auto)
        #expect(outcome == EnhancementOutcome(text: raw, status: .fallback(.emptyTranscript)))
    }

    @Test func overlongOutputFallsBack() async {
        let raw = "🙂ą"
        let output = String(repeating: "ą", count: raw.count * 2 + 41)
        let outcome = await EnhancementPipeline(enhancer: StubEnhancer(result: .success(output)))
            .process(raw, language: .polish)
        #expect(outcome == EnhancementOutcome(text: raw, status: .fallback(.invalidResponse)))
    }

    @Test func exactLengthBoundaryIsAccepted() async {
        let raw = "🙂ą"
        let output = String(repeating: "ą", count: raw.count * 2 + 40)
        let outcome = await EnhancementPipeline(enhancer: StubEnhancer(result: .success(output)))
            .process(raw, language: .polish)
        #expect(outcome == EnhancementOutcome(text: output, status: .enhanced))
    }

    @Test func parentCancellationFallsBackAndCancelsRequest() async {
        let enhancer = SlowEnhancer()
        let task = Task {
            await EnhancementPipeline(enhancer: enhancer, timeout: 60).process("raw", language: .auto)
        }
        task.cancel()
        let outcome = await task.value
        #expect(outcome == EnhancementOutcome(text: "raw", status: .fallback(.cancelled)))
    }

    @Test(arguments: [ProviderID.openAI, .groq, .gemini])
    func emptyProviderReplyFallsBack(provider: ProviderID) async {
        let body = provider == .gemini
            ? #"{"candidates":[{"content":{"parts":[{"text":"  "}]}}]}"#
            : #"{"choices":[{"message":{"content":"  "}}]}"#
        let server = MockServer.replying(.json(200, body))
        let enhancer = TextEnhancers.make(provider, configuration: ProviderConfiguration(
            apiKey: "test-key", model: ModelCatalog.defaultEnhancementModel(for: provider), session: server.session
        ))
        let outcome = await EnhancementPipeline(enhancer: enhancer).process(" raw ", language: .auto)
        #expect(outcome == EnhancementOutcome(text: " raw ", status: .fallback(.emptyTranscript)))
    }
}
