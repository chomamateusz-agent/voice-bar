import Foundation

public enum KeyboardVerification: Equatable, Sendable {
    case unverified
    case verified(lastSeen: Date)
    case stale(lastSeen: Date)

    public static let defaultRecentWindow: TimeInterval = 5 * 60
    public static let defaultFutureTolerance: TimeInterval = 60

    public var isVerified: Bool {
        if case .verified = self { return true }
        return false
    }

    public static func evaluate(
        _ status: KeyboardStatus?,
        observedSince: Date,
        now: Date,
        recentWindow: TimeInterval = defaultRecentWindow,
        futureTolerance: TimeInterval = defaultFutureTolerance
    ) -> KeyboardVerification {
        guard let status, status.hasFullAccess else { return .unverified }
        guard status.lastSeen <= now.addingTimeInterval(futureTolerance) else { return .unverified }
        let earliestAccepted = observedSince.addingTimeInterval(-recentWindow)
        if status.lastSeen >= earliestAccepted {
            return .verified(lastSeen: status.lastSeen)
        }
        return .stale(lastSeen: status.lastSeen)
    }
}

public enum OnboardingStep: Int, CaseIterable, Hashable, Sendable {
    case addKeyboard = 1
    case enableFullAccess = 2
    case allowMicrophone = 3
    case tryDictation = 4
}

public enum OnboardingStepState: Equatable, Sendable {
    case done
    case pending
    case unverified
    case needsRecheck
    case skipped
}

public struct OnboardingChecklist: Equatable, Sendable {
    public let keyboardVerification: KeyboardVerification
    public let microphoneAllowed: Bool
    public let testCompleted: Bool
    public let skipped: Set<OnboardingStep>

    public init(
        keyboardVerification: KeyboardVerification,
        microphoneAllowed: Bool,
        testCompleted: Bool,
        skipped: Set<OnboardingStep> = []
    ) {
        self.keyboardVerification = keyboardVerification
        self.microphoneAllowed = microphoneAllowed
        self.testCompleted = testCompleted
        self.skipped = skipped
    }

    public func state(for step: OnboardingStep) -> OnboardingStepState {
        switch step {
        case .addKeyboard, .enableFullAccess:
            if keyboardVerification.isVerified { return .done }
            if skipped.contains(step) { return .skipped }
            if case .stale = keyboardVerification { return .needsRecheck }
            return .unverified
        case .allowMicrophone:
            if microphoneAllowed { return .done }
            return skipped.contains(step) ? .skipped : .pending
        case .tryDictation:
            if testCompleted { return .done }
            return skipped.contains(step) ? .skipped : .pending
        }
    }

    public var allCompleted: Bool {
        OnboardingStep.allCases.allSatisfy { state(for: $0) == .done }
    }

    public var canFinish: Bool { true }
}
