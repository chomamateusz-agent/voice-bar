# VoiceBar

Minimal iOS dictation keyboard (keyboard extension + host app with a background audio session).
Spec: `docs/spec-v1.md`. Release/signing: `docs/release.md`. Run-state: `.claude/state.md`.

## Rules

- SIL-1 local product: public repo, merge on green; no backend of our own.
- Identity (bundle IDs, App Group, Keychain group, team) lives only in `Config/Identity.xcconfig`.
- API keys only in the shared Keychain; never in UserDefaults, App Group files or logs.
- The keyboard extension never records audio and never calls the network.
- Code comments: zero by default; only a non-obvious WHY.
- Implementation on git worktrees (`~/repositories/voice-bar--worktrees/<branch>`), PRs to `main`.
- `make test` (clean Simulator build + unit tests) is green before every merge.
- UI changes are verified on the iOS Simulator with T3 `device_*` tools.
- Signing and TestFlight upload only on `mac-pro-m1`; development hosts need no certificates.
