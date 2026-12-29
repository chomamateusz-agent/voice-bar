# VoiceBar v1 — specification

A minimal iOS dictation keyboard. The keyboard is a low bar with a big microphone button; the
host app keeps an audio session alive in the background, transcribes through the user's own
cloud provider keys and hands the text back to the keyboard. No QWERTY in v1: one tap on
"Klawiatura" switches to the system Polish keyboard.

UI language: Polish. Code, identifiers, commits: English.

## 1. Identity and platform (non-secret, fixed for v1)

| item | value |
| --- | --- |
| Team ID | `7YZRN7B3UC` (AMAZING COMPANY SP Z O O) |
| App bundle ID | `pl.coderoad.voicebar` |
| Keyboard extension | `pl.coderoad.voicebar.keyboard` |
| Widget / Live Activity extension | `pl.coderoad.voicebar.widgets` |
| App Group | `group.pl.coderoad.voicebar` |
| Shared Keychain access group | `$(AppIdentifierPrefix)pl.coderoad.voicebar.shared` |
| URL scheme | `voicebar://` |
| Display name | `VoiceBar` |
| Deployment target | iOS 18.0 |
| Toolchain | Xcode 27.2, iOS SDK 27.2, Swift 6 language mode, strict concurrency |
| Project generator | XcodeGen (`project.yml`); the `.xcodeproj` is generated, never committed |

All identity values live only in `Config/Identity.xcconfig` (with `IDENTITY_IS_PLACEHOLDER = YES`
until the owner confirms the bundle ID before the first TestFlight upload). Everything else reads
them from there; a unit test keeps the Swift constants equal to the xcconfig.

Signing in the repo: automatic signing, `DEVELOPMENT_TEAM = 7YZRN7B3UC`. Simulator builds and
tests use `CODE_SIGNING_ALLOWED=NO` or ad-hoc simulator signing and need no certificate. Archive,
signing and TestFlight upload run only on `mac-pro-m1` (see `docs/release.md`).

## 2. Targets

- `VoiceBarKit` — local Swift package (or framework target) shared by all targets: provider
  clients, settings model, Keychain store, IPC (App Group + Darwin notifications), session state
  machine, history store. Pure logic, unit-tested; no UIKit in the core types.
- `VoiceBar` — host app (SwiftUI): onboarding, settings, history, background audio session,
  transcription pipeline, Live Activity.
- `VoiceBarKeyboard` — `UIInputViewController` extension, `RequestsOpenAccess = YES`.
- `VoiceBarWidgets` — ActivityKit Live Activity + Dynamic Island UI.
- `VoiceBarKitTests` (unit), `VoiceBarUITests` (onboarding + settings smoke on Simulator).

## 3. Keyboard (`UIInputViewController`)

- Low bar: custom `heightConstraint` around 80–110 pt above the home-indicator safe area, so it
  covers as little of the screen as possible. Height is a setting (compact / normal).
- Big microphone button: start/stop, state (idle / connecting / recording / transcribing / error),
  elapsed timer and a live audio level meter.
- Helper actions: Backspace (with key repeat), Enter (`\n`), Undo last insertion (deletes exactly
  the characters the last insertion added, if the cursor context still ends with them).
- The dictation bar has a clear "Klawiatura" button calling `advanceToNextInputMode()`; the globe key is shown only when
  `needsInputModeSwitchKey` is true.
- Without Full Access (`hasFullAccess == false`) a basic bar provides space, repeating backspace, return and
  the globe when needed, with a short Polish Full Access hint and a button to open the host app.
- Keyboards cannot record audio. The keyboard never touches the microphone or the network.

## 4. Recording without leaving the current app (VoiceInk model)

- The host app holds an `AVAudioSession` (`.playAndRecord` or `.record`, mixWithOthers where
  sensible) with `UIBackgroundModes: audio`; once started in the foreground it stays alive in the
  background until the idle timeout (setting, default 5 min) ends it to save battery.
- A Live Activity / Dynamic Island shows the session state (ready / recording / transcribing) and
  the remaining idle time; ending the session ends the activity.
- IPC keyboard ↔ app: App Group container (small JSON state + result files written atomically)
  and Darwin notifications through `CFNotificationCenterGetDarwinNotifyCenter` (`start`, `stop`,
  `cancel` from the keyboard; `state`, `level`, `result` from the app). Each request carries an id;
  results are matched by id so a stale result never lands in the wrong field.
- Heartbeat: the app updates a timestamp in the App Group; when the keyboard sees no live session
  (no heartbeat within ~2 s after `start`), it falls back to opening `voicebar://record` through the
  responder-chain `openURL` route, the app starts the session and recording, and the user returns
  to the previous app with the system back link. Only this fallback leaves the current app.
- The keyboard inserts the final text with `textDocumentProxy.insertText`, adding a leading space
  when the preceding character is a letter or punctuation without a trailing space.

## 5. Transcription providers (all mandatory in v1)

Behind one protocol (`TranscriptionProvider`: id, models, `transcribe(audio:language:) async throws
-> Transcript`, `testConnection()`), each with a mock-backed unit test of request building and
response/error parsing:

- ElevenLabs Speech-to-Text: `scribe_v2`, `scribe_v1` (default provider; Polish is its strength).
- OpenAI: `gpt-4o-transcribe`, `gpt-4o-mini-transcribe`, `whisper-1`.
- Groq: `whisper-large-v3-turbo`, `whisper-large-v3`.
- Deepgram: `nova-3`.
- Google Gemini: audio transcription through `generateContent` with inline audio (model list
  configurable; ship a current Flash model as default).

Model IDs and endpoints are volatile: verify each against the provider's current public API docs
while implementing, and record the check date in `docs/providers.md`. Model lists live in one
table in code so they are easy to update.

Optional AI Enhancement step (off by default): sends the transcript to a chosen LLM (OpenAI,
Groq, Gemini) with a Polish clean-up prompt (punctuation, casing, filler words; never changes
meaning) and falls back to the raw transcript on error or timeout.

Audio: record 16 kHz mono (AAC/m4a or WAV as each API prefers). A finished recording is written
temporarily to a backup-excluded, file-protected in-flight store before the first provider request,
so a crash or termination during upload does not lose it, and is erased as soon as the request
succeeds or is cancelled. On failure it becomes the kept take; a take left in flight by a terminated
app becomes the kept take at the next launch. Only the single latest failed or interrupted take
(call, Siri, lost audio input) is kept for retry in History, and a successful dictation never removes
it. It is deleted when its own retry succeeds, when the user removes it in History, when a newer
failed take replaces it, or once it is 24 h old: expired audio is never offered for retry and is
erased at the next launch, return to the foreground or session end.

## 6. Secrets

API keys live only in the shared Keychain access group (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`),
never in UserDefaults, the App Group files, logs, crash reports or analytics. The keyboard does not
need the keys. Logging uses `os.Logger` with `privacy: .private` for any user text.

## 7. Settings (host app, v1)

- Provider and model; language (default Polski `pl`, plus Auto-detect).
- API key per provider, masked input, "Testuj połączenie" with a clear result.
- Consent per provider, off by default: recordings and text are sent to a provider only after the
  user allows it; revocable at any time (App Review 5.1.2(i)).
- AI Enhancement on/off, provider/model.
- Keyboard bar: height, haptics, auto space, Enter behaviour.
- Background session idle timeout (1 / 5 / 15 / 30 min).
- History of recent dictations (last 50, local only): copy, retry with another model, delete, clear.

## 8. Onboarding (first launch, Polish, step by step)

Live status checks (re-evaluated on `scenePhase` active) and direct links to iOS Settings via
`UIApplication.openSettingsURLString`:

1. Add the VoiceBar keyboard (confirmed only by the keyboard's own App Group status, which needs
   Full Access; until then the step reads "Niepotwierdzone").
2. Enable Full Access (the keyboard writes `hasFullAccess` into the App Group).
3. Allow the microphone (`AVAudioApplication.requestRecordPermission`).
4. Start the background session and dictate into a test field.

Every step shows done/pending; the user can skip and return from Settings.

## 9. Quality gates

- Code comments: zero by default; only a non-obvious WHY (global `code-comments` rule).
- Unit tests: provider clients with mocked `URLProtocol`, IPC/session state machine, Keychain
  store (against a test access group or an in-memory fake behind the same protocol), settings and
  identity consistency.
- `make test` = clean Simulator build + all unit tests, green before every merge.
- UI verification on the iOS Simulator through T3 `device_*` tools: onboarding, settings, the
  keyboard bar in a text field (Notes or the app's own test field).
- Code review (Opus 5.5 + gpt-6.1-sol) before any TestFlight build.
