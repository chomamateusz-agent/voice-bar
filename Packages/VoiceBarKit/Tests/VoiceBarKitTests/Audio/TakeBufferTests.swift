import Testing
@testable import VoiceBarKit

struct TakeBufferTests {
    @Test func samplesAreKeptOnlyWhileCapturing() {
        let buffer = TakeBuffer()
        #expect(!buffer.append([1, 2]))
        buffer.begin()
        #expect(buffer.isCapturing)
        #expect(buffer.append([3, 4]))
        #expect(buffer.append([5]))
        #expect(buffer.finish() == [3, 4, 5])
        #expect(!buffer.isCapturing)
        #expect(!buffer.append([6]))
        #expect(buffer.finish().isEmpty)
    }

    @Test func resetClearsCapturingFlagAndPendingSamples() {
        let buffer = TakeBuffer()
        buffer.begin()
        buffer.append([1, 2, 3])
        buffer.reset()
        #expect(!buffer.isCapturing)
        #expect(!buffer.append([4]))
        #expect(buffer.finish().isEmpty)
    }

    @Test func durationTracksOnlyThePendingTake() {
        let buffer = TakeBuffer()
        #expect(buffer.duration(sampleRate: 16_000) == 0)
        buffer.begin()
        buffer.append(Array(repeating: 1, count: 8_000))
        #expect(buffer.duration(sampleRate: 16_000) == 0.5)
        _ = buffer.finish()
        #expect(buffer.duration(sampleRate: 16_000) == 0)
    }

    @Test func beginningANewTakeDropsSamplesFromThePreviousOne() {
        let buffer = TakeBuffer()
        buffer.begin()
        buffer.append([1, 2])
        buffer.begin()
        buffer.append([3])
        #expect(buffer.finish() == [3])
    }
}
