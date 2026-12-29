import Foundation
import Testing
@testable import VoiceBarKit

@Suite struct OnboardingChecklistTests {
    let openedAt = Date(timeIntervalSince1970: 10_000)

    @Test func missingKeyboardStatusStaysUnverifiedAndNeverClaimsDone() {
        let verification = KeyboardVerification.evaluate(nil, observedSince: openedAt, now: openedAt)
        #expect(verification == .unverified)
        let checklist = OnboardingChecklist(
            keyboardVerification: verification,
            microphoneAllowed: true,
            testCompleted: true
        )
        #expect(checklist.state(for: .addKeyboard) == .unverified)
        #expect(checklist.state(for: .enableFullAccess) == .unverified)
        #expect(!checklist.allCompleted)
        #expect(checklist.canFinish)
    }

    @Test func keyboardWithoutFullAccessStaysUnverified() {
        let status = KeyboardStatus(hasFullAccess: false, lastSeen: openedAt)
        let verification = KeyboardVerification.evaluate(status, observedSince: openedAt, now: openedAt)
        #expect(verification == .unverified)
        #expect(!verification.isVerified)
    }

    @Test func freshKeyboardStatusDuringOnboardingVerifiesBothKeyboardSteps() {
        let seenAt = openedAt.addingTimeInterval(15)
        let status = KeyboardStatus(hasFullAccess: true, lastSeen: seenAt)
        let verification = KeyboardVerification.evaluate(status, observedSince: openedAt, now: openedAt.addingTimeInterval(600))
        #expect(verification == .verified(lastSeen: seenAt))
        let checklist = OnboardingChecklist(
            keyboardVerification: verification,
            microphoneAllowed: true,
            testCompleted: true
        )
        #expect(checklist.state(for: .addKeyboard) == .done)
        #expect(checklist.state(for: .enableFullAccess) == .done)
        #expect(checklist.allCompleted)
    }

    @Test func recentlySeenKeyboardBeforeOnboardingStillVerifies() {
        let seenAt = openedAt.addingTimeInterval(-120)
        let status = KeyboardStatus(hasFullAccess: true, lastSeen: seenAt)
        let verification = KeyboardVerification.evaluate(status, observedSince: openedAt, now: openedAt)
        #expect(verification == .verified(lastSeen: seenAt))
    }

    @Test func staleKeyboardStatusRequiresRecheckInsteadOfShowingDone() {
        let oldSeenAt = openedAt.addingTimeInterval(-301)
        let status = KeyboardStatus(hasFullAccess: true, lastSeen: oldSeenAt)
        let verification = KeyboardVerification.evaluate(status, observedSince: openedAt, now: openedAt)
        #expect(verification == .stale(lastSeen: oldSeenAt))
        let checklist = OnboardingChecklist(
            keyboardVerification: verification,
            microphoneAllowed: true,
            testCompleted: true
        )
        #expect(checklist.state(for: .addKeyboard) == .needsRecheck)
        #expect(checklist.state(for: .enableFullAccess) == .needsRecheck)
        #expect(!checklist.allCompleted)
        #expect(checklist.canFinish)
    }

    @Test func farFutureKeyboardTimestampIsNotTrusted() {
        let futureSeenAt = openedAt.addingTimeInterval(120)
        let status = KeyboardStatus(hasFullAccess: true, lastSeen: futureSeenAt)
        let verification = KeyboardVerification.evaluate(status, observedSince: openedAt, now: openedAt)
        #expect(verification == .unverified)
    }

    @Test func skippingUnverifiedStepsAllowsFinishingWithoutClaimingDone() {
        let checklist = OnboardingChecklist(
            keyboardVerification: .unverified,
            microphoneAllowed: true,
            testCompleted: false,
            skipped: [.addKeyboard, .enableFullAccess, .tryDictation]
        )
        #expect(checklist.state(for: .addKeyboard) == .skipped)
        #expect(checklist.state(for: .enableFullAccess) == .skipped)
        #expect(checklist.state(for: .allowMicrophone) == .done)
        #expect(checklist.state(for: .tryDictation) == .skipped)
        #expect(!checklist.allCompleted)
        #expect(checklist.canFinish)
    }

    @Test func verifiedKeyboardOverridesPreviousSkip() {
        let seenAt = openedAt.addingTimeInterval(5)
        let verification = KeyboardVerification.evaluate(
            KeyboardStatus(hasFullAccess: true, lastSeen: seenAt),
            observedSince: openedAt,
            now: seenAt
        )
        let checklist = OnboardingChecklist(
            keyboardVerification: verification,
            microphoneAllowed: false,
            testCompleted: false,
            skipped: [.addKeyboard, .enableFullAccess]
        )
        #expect(checklist.state(for: .addKeyboard) == .done)
        #expect(checklist.state(for: .enableFullAccess) == .done)
        #expect(checklist.state(for: .allowMicrophone) == .pending)
    }
}
