import ActivityKit
import Foundation

struct VoiceBarActivityAttributes: ActivityAttributes {
    enum Phase: String, Codable, Hashable, Sendable {
        case ready
        case recording
        case transcribing
        case error

        var title: String {
            switch self {
            case .ready: "Gotowy do dyktowania"
            case .recording: "Nagrywam"
            case .transcribing: "Przetwarzam"
            case .error: "Błąd dyktowania"
            }
        }

        var symbol: String {
            switch self {
            case .ready: "mic"
            case .recording: "mic.fill"
            case .transcribing: "waveform"
            case .error: "exclamationmark.triangle.fill"
            }
        }
    }

    struct ContentState: Codable, Hashable, Sendable {
        var phase: Phase
        var idleDeadline: Date?
        var recordingStartedAt: Date?
    }
}
