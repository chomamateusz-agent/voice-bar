# Simulator verification — 2026-12-16

Primary device: iPhone 18 Pro, iOS 27.2, Simulator UDID `05E22260-D37F-4AA4-8D82-4F85B4B74734`. The app and extensions were built with ad-hoc Simulator signing. No signing certificates or production API keys were used.

## Observed results

- `onboarding.png`: initial setup, before adding the keyboard. Microphone permission was granted through the system alert. After adding the keyboard and enabling Full Access, reopening setup showed steps 1–3 complete. Starting a session and manually typing into the test field marked step 4 complete; this does not verify transcription.
- `home.png`: inactive session and missing-key guidance. Starting a session showed the ready state and a five-minute countdown. Backgrounding and returning preserved the ready session. Ending the session restored the inactive state.
- `settings.png`: provider, model, language and masked API key controls.
- `settings-test-error.png`: a deliberately invalid OpenAI key was saved to the shared Keychain, then rejected with a clear Polish error. The saved status remained intact after testing. Saving an empty field removed the test key; the final status was missing key. No Keychain entitlement error occurred.
- `history.png`: empty history state. Successful transcription and populated history were not tested because no valid provider key was supplied.
- `keyboard-no-full-access.png`: the keyboard displayed Full Access guidance and an open-host action, without a microphone.
- `keyboard-bar.png`: normal-height keyboard after Full Access. A single backspace removed one character; holding it for 1.2 seconds repeated deletion. Return inserted a newline. The keyboard-switch control selected the next system keyboard.
- `keyboard-compact.png`: compact-height layout after the readability fix.
- `keyboard-recording.png`: tapping the keyboard microphone started recording in the host, with a red stop control, cancel control and running timer. Ending the host session stopped recording. The input level remained zero in this Simulator run. Cancellation was not independently confirmed.
- `live-activity-dynamic-island.png`: passing re-check on commit `3a85ee98cd90df5ebb980f3047f11c89b5dc03b5`, on the primary iPhone 18 Pro with iOS 27.2. A ready session was started in the app, then the app was backgrounded to the Home screen. The compact Dynamic Island displayed a blue microphone and the remaining session time. The T3-bound screenshot command used `--pixel-density 3 --screen-mask black` to include the simulator-composited Dynamic Island; an unmasked capture omitted that layer even while SpringBoard accessibility reported the activity.
- `live-activity-lock-screen.png`: passing re-check of the same session on the Lock Screen, after accepting the system's “Allow Live Activities from VoiceBar?” prompt. The activity displayed “Gotowy do dyktowania” and “Sesja wygaśnie za …”. This screenshot used the T3-bound XCTest runner capture. ActivityKit logged an active activity, widget rendering batches succeeded, and no `Requesting Live Activity failed: …` or `Live Activities are disabled` message appeared in the five-minute diagnostic window. No `VoiceBarWidgets*.ips` crash report from the last hour was present. The session was explicitly ended in the app and the inactive state was verified.

## Reproduced defects and fixes

1. Automatic SwiftUI Form button handling dispatched multiple actions within an API key row: saving also opened the provider link and tested the key; testing could save an empty draft and remove the saved key. Applying the borderless button style to the row isolated the actions. Saving, testing rejection and explicit removal were retested separately.
2. The keyboard switch label wrapped inside a word and the idle guidance was truncated at the tested width. Moving microphone controls above the status, reserving horizontal space for the keyboard switch and reducing the microphone diameter and status font kept the normal, compact and recording layouts readable.

## Verification boundaries

No crash or persistent application hang was observed in the exercised flows. Live Activity passed the ready-session Dynamic Island and Lock Screen re-check on iOS 27.2; recording-state presentation and other OS versions were not rechecked. Cloud transcription, insertion/undo after a successful provider response, and populated history remain untested. Both Simulator sessions were left inactive; the deliberately invalid API key was removed. UI actions and screenshots used the T3-bound device command throughout.

The app's default provider was not changed. The primary Simulator's keyboard height was left compact after its layout check; this is a local test preference, not a repository default.

## Reversible decisions

- Isolate API key row buttons. Revert phrase: `revert API key row button isolation`; revert the corresponding fix commit.
- Use a vertical microphone/status layout with a 48-point microphone. Revert phrase: `revert compact keyboard layout`; revert the corresponding fix commit.
- Replace the earlier negative Live Activity capture with passing Home-screen and Lock-screen evidence from the exact rechecked commit. Revert phrase: `revert Live Activity evidence refresh`; revert the screenshot/documentation commit.
- Allow Live Activities through the Simulator's system prompt for this verification. Revert phrase: `reset Simulator Live Activity permission`; disable Live Activities for VoiceBar in the Simulator's app settings.
