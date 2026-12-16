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
- [x] 1 Szkielet: PR #1 scalony, merge `613faddbd395366fa047473a1db2d232d95532a3`; bramka M1 `make test` PASS na `007f9b2`, CI zielone.
- [x] 2 VoiceBarKit: PR #2 scalony, merge `4834b40630777fcf5e29f9635e988f58862f1284`; bramka M1 PASS na `3757b81` (106 testów / 16 zestawów, `** TEST SUCCEEDED **`).
- [x] 3 Klawiatura + aplikacja: PR #3 scalony, merge `5c7dabc1b84603e70246e0186987b3832ab7539d`; CI zielone na `36c8d8f` (druga próba; pierwsza bez hostowanego runnera).
- [x] 4 Symulator (device_*): 10 zrzutów w `docs/screens/` (`f4e07d5`), poprawki `34bc1fd` (przyciski klucza API), `7c809e1` (układ klawiatury); M1 `make test` na `f4e07d5`: 106 testów / 16 zestawów, TEST SUCCEEDED. Po `3a85ee9` (logowanie błędu `Activity.request`, ponowienie przy powrocie na pierwszy plan) bramka M1 na `3a85ee9`: 124 testy / 17 zestawów, `** TEST SUCCEEDED **`; Live Activity widoczna w Dynamic Island (ekran główny) i na ekranie blokady, zrzuty `da1d323`. Nietestowane: transkrypcja z prawdziwym kluczem, wstawienie/undo wyniku, pełna historia.
- [x] 5 Przegląd końcowy: Opus 5.5 (`wf_977aabe9-a53`, 14 uwag) + gpt-6.1-sol (`wf_61c5edec-9fb`, 13 uwag + manifest prywatności). Jedna runda poprawek (`2dde413`, `fe5b7f8`, `3a85ee9`): przyjęte wszystkie poza GPT #8 (świadomie, decyzja 23); XCUITest odłożone (decyzja 29). Bramka M6 `make test` na `main` `5c7dabc`: `✔ Test run with 124 tests in 17 suites passed`, `** TEST SUCCEEDED **`.

## Stan M6 od 2026-12-16 19:38

- Licencja Xcode zaakceptowana przez właściciela, first launch gotowy; runtime iOS 27.2 (24B8117, 24B91016s), iPhone 18 Pro `006BADF0-2A5D-4F55-AA0B-D42EFC98EF3F`. Bramki `make test` i Symulator działają na M6.
- Gotowe do podpisanego archiwum na M1; czeka tylko na potwierdzenie bundle ID przez właściciela.
- Worktree M6: brak (poza tym stanem do scalenia).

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
13. U1: opcjonalna redakcja klucza API w błędach `HTTPClient`. Cofnięcie: „cofnij redakcję HTTPClient”.
14. U2: status enhancement `.passthrough` / `.enhanced` / `.fallback(błąd)`; błędy enhancement bez tekstu dostawcy (ochrona klucza). Cofnięcie: „cofnij status enhancement”, „cofnij pomijanie szczegółów enhancement”.
15. U3: nieudane nagranie i metadane w jednej atomowej kopercie JSON; magazyny plików rzucają błędy zamiast nadpisywać uszkodzoną historię; modele zapisywane jako obiekt JSON po nazwie dostawcy. Cofnięcie: „cofnij kopertę nieudanego nagrania”, „cofnij rzucające magazyny”, „cofnij kodowanie modeli”.
16. Edycja `.claude/state.md` przez U2 pominięta przy scalaniu (plik koordynatora); decyzje przeniesione tutaj. Cofnięcie: „cofnij pominięcie state.md U2”.

17. Onboarding jako jeden formularz z 4 sekcjami statusu (jednostka widoków). Cofnięcie: „zamień onboarding na kreator krok po kroku”.
18. Przegląd końcowy równolegle z fazą 4 (poprawki na osobnej gałęzi `phase-3-fixes`). Cofnięcie: „cofnij przegląd równoległy z fazą 4”.
19. Merge PR #3 wstrzymany do końca przejścia na Symulatorze. Cofnięcie: „cofnij wstrzymanie merge PR #3”.
20. Pełne sprawdzanie współbieżności Swift 6 zostaje; Live Activity szukana po id w funkcjach `nonisolated`. Cofnięcie: „cofnij poprawkę izolacji Live Activity” (`git revert 7a14554`).
21. Nowy `start` z innym id zastępuje bieżące nagranie lub transkrypcję (naprawia utratę `cancel` w jednym pliku `command.json`, bez kolejki komend). Cofnięcie: „cofnij zastępowanie przez nowy start”.
22. Maksymalna długość nagrania 10 min, potem automatyczny `stop`. Cofnięcie: „cofnij limit 10 minut”.
23. Klawiatura znika podczas nagrywania → `stop`; wynik trafia tylko do historii, nie do pola. Wynik ukończony, gdy klawiatura była ukryta, nie jest wstawiany po powrocie (uwaga GPT #8 odrzucona celowo). Cofnięcie: „cofnij stop przy zniknięciu klawiatury”.
24. Tekst wstawiany tylko do dokumentu (`documentIdentifier`), w którym zaczęto nagranie. Cofnięcie: „cofnij wiązanie z dokumentem”.
25. Nieudane nagranie w `Application Support` aplikacji (poza App Group), czyszczone po 24 h przy starcie i końcu sesji. Cofnięcie: „cofnij przeniesienie nieudanego nagrania”.
26. Klawiatura bez uprawnienia do grupy Keychain. Cofnięcie: „cofnij Keychain klawiatury”.
27. Manifesty prywatności (UserDefaults: `CA92.1`, `1C8F.1`) w aplikacji, klawiaturze i widżecie. Cofnięcie: „cofnij manifesty prywatności”.
28. Cofnij (undo) akceptuje kontekst obcięty przez system i wstawienie zakończone `\n`. Cofnięcie: „cofnij luźniejsze undo”.
29. Testy UI XCUITest (onboarding, ustawienia) odłożone: §9 specyfikacji wymaga weryfikacji przez `device_*`, zrobionej w fazie 4. Cofnięcie: „dodaj testy XCUITest”.
30. (delegat fazy 4) Przyciski klucza API w wierszu formularza izolowane stylem borderless. Cofnięcie: „cofnij izolację przycisków API” (revert `34bc1fd`).
31. (delegat fazy 4) Kompaktowy układ klawiatury: mikrofon nad statusem, bez łamania „Klawiatura”. Cofnięcie: „cofnij kompaktowy układ klawiatury” (revert `7c809e1`).
32. (delegat fazy 4) Negatywny zrzut Live Activity zachowany jako dowód. Cofnięcie: „usuń negatywny zrzut Live Activity”.
33. Live Activity: błąd żądania logowany (`live-activity`), `lastState` ustawiany dopiero po udanym żądaniu, ponowienie przy `scenePhase == .active`. Cofnięcie: „cofnij ponawianie Live Activity”.
34. (delegat bramki) Zgoda na Live Activity w Symulatorze, negatywny zrzut zastąpiony dwoma pozytywnymi. Cofnięcie: „reset Simulator Live Activity permission” / „revert Live Activity evidence refresh”.

## Uruchomienia

- `wf_c04a2845-d67` — faza 2, jednostki U1 (providery ElevenLabs/Deepgram/Gemini + `docs/providers.md`), U2 (AI Enhancement), U3 (Keychain, ustawienia, historia, nieudane nagranie, WAV); gpt-6.1-sol @high; worktree `phase-2-u1-providers`, `phase-2-u2-enhancement`, `phase-2-u3-storage`. Zakończony: U1 `6d3710b`, U2 `714057a`, U3 `5935877`, wszystkie gpt-6.1-sol.
- Bramki M1 (delegate_task, gpt-6.1-sol): faza 1 PASS; faza 2 FAIL na `44f9958`, ponownie na `3757b81`.
- `wf_e70b7b96-57e` — faza 3, widoki SwiftUI (onboarding, start, ustawienia, historia); gpt-6.1-sol @high; worktree `phase-3-app`.
- `wf_977aabe9-a53` — przegląd Opus 5.5 (claude-opus-5-5), 14 uwag.
- `wf_61c5edec-9fb` — przegląd gpt-6.1-sol, 13 uwag + manifest prywatności.
- Delegat M1 faza 4 (gpt-6.1-sol): `node:delegated-task:command%3Amcp%3Ad47c53f1-3c09-420c-8ec7-999a2cb1901f%3Aremote-delegate%3Aab57f141-1090-4183-9acc-956bc223ed62`.
- Delegat M1 bramka PR #3 + Live Activity (`3a85ee9`): `node:delegated-task:command%3Amcp%3A6bead656-3c83-496d-a352-880b79eb8c50%3Aremote-delegate%3A7da5be44-f368-4c74-8e19-3303f10ee823`.
