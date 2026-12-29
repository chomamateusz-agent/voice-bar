import Foundation
import os

public final class TakeBuffer: Sendable {
    private struct State {
        var isCapturing = false
        var samples: [Int16] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    public init() {}

    public var isCapturing: Bool {
        state.withLock { $0.isCapturing }
    }

    public func duration(sampleRate: Double) -> TimeInterval {
        state.withLock { Double($0.samples.count) } / sampleRate
    }

    public func begin() {
        state.withLock { $0 = State(isCapturing: true) }
    }

    @discardableResult
    public func append(_ samples: [Int16]) -> Bool {
        state.withLock { state in
            if state.isCapturing { state.samples.append(contentsOf: samples) }
            return state.isCapturing
        }
    }

    public func finish() -> [Int16] {
        state.withLock { state in
            let samples = state.samples
            state = State()
            return samples
        }
    }

    public func reset() {
        state.withLock { $0 = State() }
    }
}
