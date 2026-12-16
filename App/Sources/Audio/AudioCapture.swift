import AVFAudio
import Foundation
import os

enum AudioCaptureError: Error, Equatable {
    case permissionDenied
    case noInput
    case converterUnavailable
    case engineFailed(String)
    case interrupted

    var userMessage: String {
        switch self {
        case .permissionDenied: "Brak dostępu do mikrofonu. Włącz go w Ustawieniach iOS."
        case .noInput: "Nie znaleziono mikrofonu."
        case .converterUnavailable: "Nie udało się przygotować nagrywania."
        case .engineFailed(let detail): "Nie udało się uruchomić nagrywania (\(detail))."
        case .interrupted: "Nagrywanie zostało przerwane przez system."
        }
    }
}

final class AudioCapture: @unchecked Sendable {
    static let sampleRate: Double = 16_000

    private struct Buffer {
        var isCapturing = false
        var samples: [Int16] = []
    }

    private let engine = AVAudioEngine()
    private let buffer = OSAllocatedUnfairLock(initialState: Buffer())
    private let outputFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: AudioCapture.sampleRate, channels: 1, interleaved: true)!
    private let onLevel: @Sendable (Float) -> Void
    private var isRunning = false

    init(onLevel: @escaping @Sendable (Float) -> Void) {
        self.onLevel = onLevel
    }

    static var hasPermission: Bool {
        AVAudioApplication.shared.recordPermission == .granted
    }

    static var permissionUndetermined: Bool {
        AVAudioApplication.shared.recordPermission == .undetermined
    }

    static func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start() throws(AudioCaptureError) {
        if isRunning, engine.isRunning { return }
        if isRunning { stopEngine() }
        guard Self.hasPermission else { throw .permissionDenied }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers, .allowBluetoothHFP, .defaultToSpeaker])
            try session.setPreferredSampleRate(Self.sampleRate)
            try session.setActive(true)
        } catch {
            throw .engineFailed(error.localizedDescription)
        }

        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.channelCount > 0, inputFormat.sampleRate > 0 else { throw .noInput }
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else { throw .converterUnavailable }

        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] pcm, _ in
            self?.process(pcm, converter: converter)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw .engineFailed(error.localizedDescription)
        }
        isRunning = true
    }

    func restart() throws(AudioCaptureError) {
        guard isRunning else { return }
        stopEngine()
        try start()
    }

    func stop() {
        guard isRunning else { return }
        stopEngine()
        buffer.withLock { $0 = Buffer() }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func stopEngine() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
    }

    var running: Bool { isRunning && engine.isRunning }

    func beginTake() {
        buffer.withLock { $0 = Buffer(isCapturing: true, samples: []) }
    }

    func finishTake() -> [Int16] {
        buffer.withLock { state in
            let samples = state.samples
            state = Buffer()
            return samples
        }
    }

    func discardTake() {
        buffer.withLock { $0 = Buffer() }
    }

    private func process(_ pcm: AVAudioPCMBuffer, converter: AVAudioConverter) {
        let ratio = outputFormat.sampleRate / pcm.format.sampleRate
        let capacity = AVAudioFrameCount(Double(pcm.frameLength) * ratio) + 32
        guard let converted = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else { return }

        let consumed = OSAllocatedUnfairLock(initialState: false)
        var conversionError: NSError?
        converter.convert(to: converted, error: &conversionError) { _, status in
            let alreadyConsumed = consumed.withLock { flag in
                defer { flag = true }
                return flag
            }
            if alreadyConsumed {
                status.pointee = .noDataNow
                return nil
            }
            status.pointee = .haveData
            return pcm
        }
        guard conversionError == nil, let channel = converted.int16ChannelData?[0] else { return }

        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(converted.frameLength)))
        let isCapturing = buffer.withLock { state in
            if state.isCapturing { state.samples.append(contentsOf: samples) }
            return state.isCapturing
        }
        if isCapturing { onLevel(Self.level(of: samples)) }
    }

    static func level(of samples: [Int16]) -> Float {
        guard !samples.isEmpty else { return 0 }
        let sumOfSquares = samples.reduce(Float(0)) { partial, sample in
            let value = Float(sample) / Float(Int16.max)
            return partial + value * value
        }
        let rms = (sumOfSquares / Float(samples.count)).squareRoot()
        let decibels = 20 * log10(max(rms, 0.000_01))
        return min(max((decibels + 50) / 50, 0), 1)
    }
}
