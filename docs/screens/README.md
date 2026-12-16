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
- `live-activity.png`: negative evidence, not a passing Live Activity screenshot. No visible activity appeared in Dynamic Island after starting a ready session, on either the primary device or an additional iPhone 17 Pro running iOS 26.4 (`31A270FA-00DF-4808-8B6C-DE090EF3A28C`). The exact ActivityKit failure cause was not established. The built app declares `NSSupportsLiveActivities` and includes its widget extension.

## Reproduced defects and fixes

1. Automatic SwiftUI Form button handling dispatched multiple actions within an API key row: saving also opened the provider link and tested the key; testing could save an empty draft and remove the saved key. Applying the borderless button style to the row isolated the actions. Saving, testing rejection and explicit removal were retested separately.
2. The keyboard switch label wrapped inside a word and the idle guidance was truncated at the tested width. Moving microphone controls above the status, reserving horizontal space for the keyboard switch and reducing the microphone diameter and status font kept the normal, compact and recording layouts readable.

## Verification boundaries

No crash or persistent application hang was observed in the exercised flows. Live Activity remains unconfirmed and must not be reported as passing. Cloud transcription, insertion/undo after a successful provider response, and populated history remain untested. Both Simulator sessions were left inactive; the deliberately invalid API key was removed. UI actions and screenshots used the T3-bound device command throughout.

The app's default provider was not changed. The primary Simulator's keyboard height was left compact after its layout check; this is a local test preference, not a repository default.

## Reversible decisions

- Isolate API key row buttons. Revert phrase: `revert API key row button isolation`; revert the corresponding fix commit.
- Use a vertical microphone/status layout with a 48-point microphone. Revert phrase: `revert compact keyboard layout`; revert the corresponding fix commit.
- Keep `live-activity.png` as explicitly labeled negative evidence rather than omit the failed visual check. Revert phrase: `remove negative Live Activity screenshot`; remove that image and its documented reference.
