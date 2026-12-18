import Foundation
import Testing
@testable import VoiceBarKit

struct WAVEncoderTests {
    private func uint16(_ data: Data, at offset: Int) -> UInt16 {
        UInt16(data[offset]) | UInt16(data[offset + 1]) << 8
    }

    private func uint32(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(uint16(data, at: offset)) | UInt32(uint16(data, at: offset + 2)) << 16
    }

    @Test func canonicalHeaderAndSignedLittleEndianSamples() {
        let data = WAVEncoder.encode(samples: [0, 1, -1, .min, .max])
        #expect(data.count == 54)
        #expect(String(decoding: data[0..<4], as: UTF8.self) == "RIFF")
        #expect(uint32(data, at: 4) == 46)
        #expect(String(decoding: data[8..<12], as: UTF8.self) == "WAVE")
        #expect(String(decoding: data[12..<16], as: UTF8.self) == "fmt ")
        #expect(uint32(data, at: 16) == 16)
        #expect(uint16(data, at: 20) == 1)
        #expect(uint16(data, at: 22) == 1)
        #expect(uint32(data, at: 24) == 16_000)
        #expect(uint32(data, at: 28) == 32_000)
        #expect(uint16(data, at: 32) == 2)
        #expect(uint16(data, at: 34) == 16)
        #expect(String(decoding: data[36..<40], as: UTF8.self) == "data")
        #expect(uint32(data, at: 40) == 10)
        #expect(Array(data[44...]) == [0, 0, 1, 0, 255, 255, 0, 128, 255, 127])
    }

    @Test func stereoHeaderAndDurationUseFramesNotSampleCount() {
        let samples = [Int16](repeating: 0, count: 96_000)
        let payload = AudioPayload.wav(samples: samples, sampleRate: 48_000, channels: 2)
        #expect(payload.duration == 1)
        #expect(payload.fileName == "audio.wav")
        #expect(payload.mimeType == "audio/wav")
        #expect(uint16(payload.data, at: 22) == 2)
        #expect(uint32(payload.data, at: 24) == 48_000)
        #expect(uint32(payload.data, at: 28) == 192_000)
        #expect(uint16(payload.data, at: 32) == 4)
        #expect(uint32(payload.data, at: 40) == 192_000)
    }

    @Test func emptyAudioStillHasCanonicalHeader() {
        let data = WAVEncoder.encode(samples: [])
        #expect(data.count == 44)
        #expect(uint32(data, at: 4) == 36)
        #expect(uint32(data, at: 40) == 0)
        #expect(AudioPayload.wav(samples: []).duration == 0)
    }

    @Test func floatsClampToPCMRangeAndHandleNonFiniteSamples() {
        let samples: [Float] = [-2, -1, -0.5, 0, 0.5, 1, 2, .nan, -.infinity, .infinity]
        let data = WAVEncoder.encode(floatSamples: samples)
        let decoded = stride(from: 44, to: data.count, by: 2).map { Int16(bitPattern: uint16(data, at: $0)) }
        #expect(decoded == [.min, .min, -16_384, 0, 16_383, .max, .max, 0, .min, .max])
        let payload = AudioPayload.wav(floatSamples: samples, sampleRate: 10, channels: 2)
        #expect(payload.duration == 0.5)
        #expect(payload.data == WAVEncoder.encode(floatSamples: samples, sampleRate: 10, channels: 2))
    }

    @Test func tenMinuteTakeEncodesInOneBulkPassWithExactPayload() {
        let sampleCount = 10 * 60 * 16_000
        let samples = [Int16](unsafeUninitializedCapacity: sampleCount) { buffer, count in
            for index in 0..<sampleCount { buffer[index] = Int16(truncatingIfNeeded: index &* 7919) }
            count = sampleCount
        }
        let clock = ContinuousClock()
        var data = Data()
        let elapsed = clock.measure { data = WAVEncoder.encode(samples: samples) }

        #expect(elapsed < .seconds(1))
        #expect(data.count == 44 + sampleCount * 2)
        #expect(uint32(data, at: 4) == UInt32(36 + sampleCount * 2))
        #expect(uint32(data, at: 40) == UInt32(sampleCount * 2))
        #expect(Data(data[44...]) == samples.map(\.littleEndian).withUnsafeBytes { Data($0) })
    }
}
