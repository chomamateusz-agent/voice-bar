import Testing
@testable import VoiceBarKit

@Suite struct KeyboardLayoutTests {
    @Test func fullAccessKeepsDictationBarWithoutBanner() {
        let layout = KeyboardLayout(hasFullAccess: true, needsInputModeSwitchKey: false)
        #expect(layout.allowsDictation)
        #expect(!layout.showsFullAccessBanner)
    }

    @Test func withoutFullAccessOffersBasicInputAndBanner() {
        let layout = KeyboardLayout(hasFullAccess: false, needsInputModeSwitchKey: false)
        #expect(!layout.allowsDictation)
        #expect(layout.showsFullAccessBanner)
        #expect(layout.basicKeys == [.space, .backspace, .returnKey])
    }

    @Test func nextKeyboardKeyFollowsInputModeSwitchRequirement() {
        #expect(KeyboardLayout(hasFullAccess: false, needsInputModeSwitchKey: true).basicKeys.first == .nextKeyboard)
        #expect(!KeyboardLayout(hasFullAccess: false, needsInputModeSwitchKey: false).basicKeys.contains(.nextKeyboard))
    }

    @Test func basicKeysEditText() {
        #expect(KeyboardKey.space.textAction == .insert(" "))
        #expect(KeyboardKey.returnKey.textAction == .insert("\n"))
        #expect(KeyboardKey.backspace.textAction == .deleteBackward)
        #expect(KeyboardKey.nextKeyboard.textAction == nil)
    }

    @Test func everyLayoutCanTypeWithoutFullAccess() {
        for needsSwitchKey in [true, false] {
            let actions = KeyboardLayout(hasFullAccess: false, needsInputModeSwitchKey: needsSwitchKey).basicKeys.compactMap(\.textAction)
            #expect(actions.contains(.insert(" ")))
            #expect(actions.contains(.deleteBackward))
            #expect(actions.contains(.insert("\n")))
        }
    }
}
