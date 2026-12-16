import ActivityKit
import Foundation

struct VoiceBarActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phase: String
        var idleDeadline: Date
    }
}
