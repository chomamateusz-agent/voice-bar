import Foundation

public enum WAVEncoder {
    public static func encode(samples: [Int16], sampleRate: Int = 16_000, channels: Int = 1) -> Data {
        precondition(channels > 0 && channels <= Int(UInt16.max) / 2)
        precondition(sampleRate > 0 && sampleRate <= Int(UInt32.max) / (channels * 2))
        precondition(samples.count.isMultiple(of: channels))
        precondition(samples.count <= (Int(UInt32.max) - 36) / 2)
        let dataSize = UInt32(samples.count * 2)
        var result = Data(capacity: 44 + Int(dataSize))
        result.append(contentsOf: "RIFF".utf8)
        append(UInt32(36) + dataSize, to: &result)
        result.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16), to: &result)
        append(UInt16(1), to: &result)
        append(UInt16(channels), to: &result)
        append(UInt32(sampleRate), to: &result)
        append(UInt32(sampleRate * channels * 2), to: &result)
        append(UInt16(channels * 2), to: &result)
        append(UInt16(16), to: &result)
        result.append(contentsOf: "data".utf8)
        append(dataSize, to: &result)
        appendLittleEndian(samples, to: &result)
        return result
    }

    public static func encode(floatSamples: [Float], sampleRate: Int = 16_000, channels: Int = 1) -> Data {
        encode(samples: floatSamples.map(pcmSample), sampleRate: sampleRate, channels: channels)
    }

    private static func pcmSample(_ value: Float) -> Int16 {
        guard !value.isNaN else { return 0 }
        let clamped = min(1, max(-1, value))
        return Int16(clamped * (clamped < 0 ? 32_768 : 32_767))
    }

    private static func appendLittleEndian(_ samples: [Int16], to data: inout Data) {
        #if _endian(little)
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        #else
        samples.map(\.littleEndian).withUnsafeBytes { data.append(contentsOf: $0) }
        #endif
    }

    private static func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndian = value.littleEndian
        withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
    }
}

public extension AudioPayload {
    static func wav(samples: [Int16], sampleRate: Int = 16_000, channels: Int = 1) -> AudioPayload {
        let data = WAVEncoder.encode(samples: samples, sampleRate: sampleRate, channels: channels)
        return AudioPayload(data: data, duration: Double(samples.count) / Double(sampleRate) / Double(channels))
    }

    static func wav(floatSamples: [Float], sampleRate: Int = 16_000, channels: Int = 1) -> AudioPayload {
        let data = WAVEncoder.encode(floatSamples: floatSamples, sampleRate: sampleRate, channels: channels)
        return AudioPayload(data: data, duration: Double(floatSamples.count) / Double(sampleRate) / Double(channels))
    }
}
