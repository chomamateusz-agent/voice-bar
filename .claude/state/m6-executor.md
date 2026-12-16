# VoiceBar v1 — wykonawca na mac-mini-m6

Wątek M6: `mcp:launch:462778e3f7e59ff3de748ed4427a8a651fae672cb602aeec3889023a44493185` (sesja Claude `2f5a52e9-3c56-4562-b0f9-b650ac01e2e2`), Opus 5.5 @high. Raport idzie do koordynatora na M1.

## Faza 0 — środowisko M6 (2026-12-16)

- macOS 27.0 (26A425), 12 rdzeni, 32 GB RAM, 117 GB wolnego.
- Swift 6.4.4 (Command Line Tools), xcodegen 2.49.1 (brew), `gh` jako chomamateusz-agent (HTTPS).
- Xcode 27.2 (27B52) skopiowany z M1 do `/Applications/Xcode.app`, `codesign -v` OK, używany przez `DEVELOPER_DIR` (Makefile).
- BLOKER (właściciel, sudo): licencja Xcode niezaakceptowana, więc `xcodebuild`/`simctl` nie działają. Komenda dla właściciela w Terminalu na M6:
  `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -license accept && sudo xcodebuild -runFirstLaunch`
  Potem wykonawca sam: `xcodebuild -downloadPlatform iOS`.
- Do tego czasu: `swift test` (VoiceBarKit) na CLT na M6; bramki `make test` na M1 przez `delegate_task`.

## Fazy

- [x] 0 Środowisko (wyżej).
- [~] 1 Szkielet: branch `phase-1-skeleton`.
- [~] 2 VoiceBarKit: branch `phase-2-kit` (rdzeń: providery OpenAI/Groq, IPC, maszyny stanów, 48 testów zielonych); jednostki gpt-6.1-sol U1–U3 w toku (run `wf_c04a2845-d67`).
- [ ] 3 Klawiatura + aplikacja.
- [ ] 4 Symulator (device_*), zrzuty w `docs/screens/`.
- [ ] 5 Przegląd końcowy (Opus 5.5 + gpt-6.1-sol).

## Decyzje podjęte za Ciebie

1. VoiceBarKit jako pakiet SwiftPM z Swift Testing (testy działają też bez Xcode). Cofnięcie: „cofnij SwiftPM” → target frameworka.
2. Xcode skopiowany z M1 i wybierany przez `DEVELOPER_DIR`. Cofnięcie: „cofnij Xcode z M1” → instalacja przez właściciela.
3. Nagrania WAV 16 kHz mono dla wszystkich dostawców. Cofnięcie: „cofnij WAV” → AAC/m4a.
4. Domyślny model Gemini `gemini-transcribe-1` (dedykowany do transkrypcji) zamiast modelu Flash. Cofnięcie: „cofnij domyślny Gemini” → `gemini-3.8-flash`.
5. ElevenLabs: domyślnie `scribe_v2`, dodany `scribe_v3`, `scribe_v1` z oznaczeniem wycofywania. Cofnięcie: „cofnij scribe_v3”.
6. OpenAI: domyślnie `gpt-4o-transcribe` (wyłączenie 2027-02-26), dodany `gpt-transcribe`. Cofnięcie: „cofnij gpt-transcribe”.
7. AI Enhancement: `gpt-6-luna` / `openai/gpt-oss-20b` / `gemini-3.8-flash`. Cofnięcie: „cofnij modele enhancement”.
8. „Ponów innym modelem” w historii tylko dla ostatniego nieudanego nagrania (audio nie jest przechowywane dłużej — zgodnie ze specyfikacją). Cofnięcie: „cofnij retry tylko dla nieudanych”.
9. Podpis w buildach na Symulator: ad-hoc (`CODE_SIGN_IDENTITY=-`), żeby entitlements trafiły do aplikacji. Cofnięcie: „cofnij podpis ad-hoc” → `CODE_SIGNING_ALLOWED=NO`.
10. Pasek klawiatury w UIKit (klawisz globusa, powtarzanie Backspace). Cofnięcie: „cofnij UIKit” → SwiftUI w `UIHostingController`.
11. CI na runnerze GitHub `xcode-27` (jedyny z Xcode 27.2). Cofnięcie: „cofnij CI”.
12. Stan wykonawcy w tym pliku, `.claude/state.md` należy do koordynatora.

## Uruchomienia

- `wf_c04a2845-d67` — faza 2, jednostki U1 (providery ElevenLabs/Deepgram/Gemini + `docs/providers.md`), U2 (AI Enhancement), U3 (Keychain, ustawienia, historia, nieudane nagranie, WAV); gpt-6.1-sol @high; worktree `phase-2-u1-providers`, `phase-2-u2-enhancement`, `phase-2-u3-storage`.
