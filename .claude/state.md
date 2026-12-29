# VoiceBar — stan prac

Koordynator: wątek na `mac-pro-m1`. Wykonawca: `mac-mini-m6` (`environmentId 90f944a9-fbfb-4b44-89c6-c88bb8d3c418`).

## STATUS (2026-12-29, 18:18)

Kod jest gotowy do pierwszego builda TestFlight. Wszystkie PR-y z kodem są w `main` (`6f95a42`), scalone za zgodą właściciela przekazaną przez koordynatora. Nic nie wysłano do TestFlight ani App Store.

| PR | Merge | Commit PR-a | Co robi |
|---|---|---|---|
| [#7](https://github.com/chomamateusz-agent/voice-bar/pull/7) | `f6419b5` | `bb2a222` | poprawki P0/P1 przed TestFlight |
| [#9](https://github.com/chomamateusz-agent/voice-bar/pull/9) | `894710b` | `0a88b13` | zgoda na wysyłanie nagrań i tekstu, osobna dla każdego dostawcy |
| [#8](https://github.com/chomamateusz-agent/voice-bar/pull/8) | `9d42556` | `1003341` | podstawowe klawisze bez pełnego dostępu |
| [#11](https://github.com/chomamateusz-agent/voice-bar/pull/11) | `200fd1d` | `70b234d` | układ klawiszy i kasowanie, które nie chciało się zatrzymać |
| [#13](https://github.com/chomamateusz-agent/voice-bar/pull/13) | `ddbbcb8` | `7e98497` | żaden wynik nie ginie po cichu i nie trafia do złego pola |
| [#14](https://github.com/chomamateusz-agent/voice-bar/pull/14) | `63471d8` | `4ec2d5b` | przerwane nagranie zostaje w Historii |
| [#15](https://github.com/chomamateusz-agent/voice-bar/pull/15) | `1e4f4dc` | `08e8d6f` | stan prac po nocy |
| [#16](https://github.com/chomamateusz-agent/voice-bar/pull/16) | `9c68446` | `c113c1c` | lista kroków wydania i teksty do App Store |
| [#17](https://github.com/chomamateusz-agent/voice-bar/pull/17) | `eea1514` | `510b1a6` | widoczna ikona „Nagraj”, uczciwy onboarding, manifesty prywatności |
| [#18](https://github.com/chomamateusz-agent/voice-bar/pull/18) | `eab9fdf` | `c36d9d1` | nagranie zapisane przed wysłaniem, czytelny limit Gemini, kolejność Live Activity |
| [#19](https://github.com/chomamateusz-agent/voice-bar/pull/19) | `6f95a42` | `8cb4b1f` | szerszy obszar dotyku „Ponów z innym modelem”, czerwona ikona kosza |

- `make test` na `8cb4b1f` (M6): kod wyjścia 0, 199 testów w 24 zestawach. `main` (`6f95a42`) ma identyczną zawartość (drzewo `3f657649`).
- #18: napisali Neon i Opus, sprawdził Neon w osobnej sesji. Najpierw BLOCK za dwa wyścigi, po poprawkach PASS dla `c36d9d1`. Test anulowania łapie błąd w starym kodzie w 19 z 20 pełnych przebiegów, w nowym w 0 z 20 (uruchamiany sam przez `--filter` niczego nie wykrywa).
- Recenzje: #9, #11, #13 i #14 mają PASS od Astry i Neona. #16 i #17 napisał Neon, a sprawdził Opus; #17 ma też PASS od drugiego Neona. #19 napisał Opus, PASS od Neona i od drugiego Opusa na M6. W #7 i #8 recenzje znalazły błędy, które naprawiają #13 i #11.
- Symulator (iPhone 17, iOS 27.2): aplikacja startuje, wszystkie ekrany się otwierają. Podłożone nagranie „w trakcie wysyłania” wraca po restarcie do Historii dokładnie raz i daje się usunąć. Live Activity: jeden wpis, sprawdzony tylko stan błędu, bo M6 nie ma mikrofonu.
- `make test` pomija `VoiceBarUITests`. Aplikacja i klawiatura nie mają własnych testów jednostkowych; testowany jest pakiet `VoiceBarKit`.
- CI na GitHubie: część jobów GitHub anulował z braku wolnych runnerów `xcode-27`, więc dowodem są testy na M6.
- M6: testów nie uruchamiać z dysku FLEET1 (cache Xcode urósł do 37 GB, a test zawisł na pytaniu macOS o dostęp Symulatora do dysku wymiennego). Worktree i DerivedData trzymać na SSD.

## CZEKA NA MATEUSZA

Pełna lista „Co kliknąć, żeby wydać VoiceBar”, z linkami i tekstami do wklejenia: [`docs/release-steps-pl.md`](../docs/release-steps-pl.md).

### Teraz: droga do TestFlight
1. Zaakceptować umowę Apple Developer, jeśli czeka: https://appstoreconnect.apple.com/business
2. Utworzyć App Group `group.pl.coderoad.voicebar`: https://developer.apple.com/account/resources/identifiers/list/applicationGroup
3. Przypisać ją do trzech App ID (`pl.coderoad.voicebar`, `.keyboard`, `.widgets`): https://developer.apple.com/account/resources/identifiers/list/bundleId
4. Utworzyć aplikację VoiceBar, SKU `voicebar-001`: https://appstoreconnect.apple.com/apps
5. Dać znać agentowi i potwierdzić wysyłkę. Agent na M1 zrobi profile, `make archive-check` i `make testflight`.
6. Dodać siebie do wewnętrznej grupy TestFlight.

### Sprawdzić na iPhonie
7. Dyktowanie z prawdziwym kluczem API, wstawienie tekstu i cofnięcie.
8. Powrót z aplikacji do tego samego pola oraz zmiana pola w trakcie (np. Temat i Treść w Mailu).
9. Telefon, Siri i zmiana słuchawek w trakcie nagrywania: nagranie ma zostać w Historii i dać się ponowić. Także nowe nagranie, gdy przerwanie jeszcze trwa.
10. Zamknięcie aplikacji w trakcie wysyłania: po ponownym otwarciu nagranie ma być w Historii.
11. Live Activity: jeden wpis, właściwy stan, otwieranie aplikacji po dotknięciu, ikona zatrzymania podczas nagrywania.
12. Onboarding: kroki 1–2 zmieniają się na „Gotowe” po włączeniu klawiatury i pełnego dostępu.
13. „Otwórz VoiceBar” bez pełnego dostępu. Recenzja podejrzewa, że przycisk nie zadziała.
14. VoiceOver i duża czcionka w Ustawieniach oraz na klawiaturze.

### Decyzje przed App Store
Wszystkie 10 z rekomendacjami jest na końcu [`docs/release-steps-pl.md`](../docs/release-steps-pl.md). Zmian w kodzie wymagają cztery:
15. **Polityka prywatności:** podać adres. Agent doda link w Ustawieniach (5.1.1(i)).
16. **Mikrofon w tle:** rekomendacja: zmienić opis uprawnienia, bo mikrofon jest włączony przez całą sesję. Zatrzymywanie go między dyktowaniami odpada, bo iOS uśpiłby aplikację.
17. **Otwieranie aplikacji z klawiatury:** rekomendacja: zostawić na TestFlight, a przed App Store zastąpić instrukcją (4.4.1, 2.5.1).
18. **Deklaracja danych:** rekomendacja: zadeklarować Audio Data i Other User Content także w manifeście prywatności.

### Znane ograniczenia (agent może wziąć bez decyzji)
- Gemini: dokumentacja Google podaje dwa limity, 20 MB i 100 MB. Długie nagranie jest wysyłane, a po odmowie aplikacja radzi ponowić je w Historii u innego dostawcy.
- Odtworzona klawiatura, która nigdy nie pozna identyfikatora pola, nie pokazuje komunikatu o czekającym wyniku. Udany tekst jest w Historii.
- Historia: „Ponów z innym modelem” reaguje na dotyk na pasie ok. 20 z 52 pt wysokości wiersza (`App/Sources/Views/HistoryView.swift`).
- iPad: aplikacja jest tylko na iPhone'a, tryb zgodności nie był sprawdzany.
- Zrzuty do App Store trzeba zrobić od nowa; `docs/screens/` się nie nadaje.

## Owner facts

- Klasa SIL-1 (lokalna aplikacja iOS, klucze API użytkownika w Keychain, bez backendu).
- Repo publiczne `chomamateusz-agent/voice-bar`, licencja FSL-1.1-ALv2 (Amazing Company sp. z o.o.).

## Podział ról

- `mac-mini-m6`: development, testy jednostkowe, build i weryfikacja UI na iOS Simulator. Bez certyfikatów i bez klucza ASC.
- `mac-pro-m1`: podpisane archiwum + wysyłka na TestFlight (cert Apple Distribution 7YZRN7B3UC i klucz API ASC już tu są; wzorzec `make testflight` jak w aeola).
- Sekrety nigdy przez T3/git/czat. Ewentualny podpis na M6 później: procedura w `docs/release.md` (nowy CSR rodzi się na M6).

## Środowisko M1 (2026-12-16)

- macOS 27.0.1, Xcode 27.2 (27B52), iOS SDK 27.2, runtime'y Simulator iOS 26.4 / 27.2.
- xcodegen: jest; fastlane: brak (niepotrzebny — xcodebuild + klucz API ASC).
- Tożsamości: Apple Development (Created via API), Apple Distribution: AMAZING COMPANY SP Z O O (7YZRN7B3UC).

## Fazy

1. [x] Repo + spec (`docs/spec-v1.md`) + zasady (`CLAUDE.md`) + release (`docs/release.md`).
2. [x] M6: klon + projekt T3 `mcp:ebbbf146-23ab-42b2-8ec7-170ac00e8f4a` gotowe; inspekcja środowiska = faza 0 wykonawcy.
3. [x] M6: szkielet (PR #1, CI zielone: kit + app na runnerze xcode-27) XcodeGen (4 targety + testy), `make test` zielone.
4. [x] M6: VoiceBarKit (PR #2) (providery, Keychain, IPC, sesja) + testy.
5. [x] M6: klawiatura, aplikacja-host (sesja audio w tle, Live Activity), ustawienia, onboarding — PR #3 scalony `5c7dabc`.
6. [x] M6: weryfikacja na Symulatorze (11 zrzutów w `docs/screens/`), przegląd Opus 5.5 + gpt-6.1-sol (runda 1, poprawione); `make test` na M6: 124 testy zielone. Raport końcowy wykonawcy 2026-12-16 ~20:20. PR #4 (tylko stan wykonawcy) czeka na runner (rerun 49876620821).
7. [~] M1: pipeline — PR #5 scalony `1d0eed3`, PR #4 scalony `19bf951`. Właściciel potwierdził bundle ID 2026-12-16 (PR #6: flaga NO + podpis tożsamością agenta). Automatyczny podpis kluczem API pada („Authentication failed”), więc podpis jak Inbox Swipe/T3 Code (`agent-signing.json`). App ID zarejestrowane przez API z App Groups: app `48844684CC`, keyboard `Y5D7RZ846Q`, widgets `CRHD88S75J`. Czeka na właściciela: App Group `group.pl.coderoad.voicebar` + przypisanie do 3 ID + rekord aplikacji w ASC (SKU `voicebar-001`). Potem: 3× `agent-signing.ts` (profile), `make archive-check`, `make testflight`.
8. [ ] Raport końcowy dla właściciela (deck) po pierwszym buildzie w TestFlight.

Nieprzetestowane: transkrypcja z prawdziwym kluczem API, wstawianie/cofanie realnego wyniku, wypełniona historia (do sprawdzenia na urządzeniu z TestFlight).

## Decyzje podjęte za Ciebie

1. Bundle ID `pl.coderoad.voicebar` (+ `.keyboard`, `.widgets`), App Group `group.pl.coderoad.voicebar` — konwencja floty (aeola, opencaptions, testflock) zamiast przykładowego `com.amazingcompany.voicebar`. Do pierwszego uploadu w xcconfig flaga placeholder. Cofnięcie: „cofnij bundle ID” → `com.amazingcompany.voicebar`.
2. Podpis i TestFlight tylko z M1; M6 bez certyfikatów w v1. Cofnięcie: „cofnij podpis tylko na M1” → procedura z `docs/release.md`.
3. Deployment target iOS 18.0, Swift 6, XcodeGen, bez fastlane. Cofnięcie: „cofnij iOS 18” (np. iOS 26).
4. Domyślny provider ElevenLabs `scribe_v2`, AI Enhancement domyślnie wyłączony, timeout sesji w tle 5 min. Cofnięcie: „cofnij domyślne ustawienia”.
5. Licencja skopiowana 1:1 z testflock (FSL-1.1-ALv2, Copyright 2026 Amazing Company sp. z o.o.). Cofnięcie: „cofnij licencję”.
6. Xcode na M6 skopiowany z M1 po tailnecie (bez Apple ID). Cofnięcie: „cofnij kopię Xcode”.
7. Udział `/xcode-share` (już zdjęty). Cofnięcie: „cofnij xcode-share”.
8. Wykonawca: decyzje 17–34 w `.claude/state/m6-executor.md` (m.in. PR #4 nie scalony bez CI — „scal PR #4 bez CI”).
9. Pozostałości na M1 (`voice-bar--worktrees/phase-3-simulator*`, `/tmp/voicebar-p4`, bez niewypchniętych commitów) przeniesione do Kosza. Cofnięcie: „przywróć z Kosza phase-3-simulator”.
10. Wysyłka: eksport + weryfikacja podpisu IPA (app + 2 rozszerzenia w App Group) + `altool`, jak w aeola. Cofnięcie: „cofnij pipeline TestFlight” (zamknąć PR #5).
12. Podpis TestFlight tożsamością agenta (wspólna z Inbox Swipe/T3 Code) zamiast automatycznego podpisu Xcode. Cofnięcie: „cofnij podpis agenta” (zamknąć PR #6 w tej części).
13. Rejestracja 3 App ID przez API (usuwalne, dopóki nie ma rekordu aplikacji). Cofnięcie: „usuń App ID VoiceBar”.
11. Samokontrola wyłączona: fala na M6 zakończona, zostały tylko oczekiwanie na właściciela i obserwowane PR-y. Cofnięcie: „samokontrola co 60”.

## Uruchomienia

- 2026-12-16 17:52: wykonawca na M6, Opus 5.5 @high, task `node:delegated-task:command%3Amcp%3Aaefc30ab-f3f0-49df-8ed1-09a192435743%3Aremote-delegate%3Aa5820278-e308-4581-b6b2-3fb5a39162d8`, wątek M6 `mcp:launch:462778e3f7e59ff3de748ed4427a8a651fae672cb602aeec3889023a44493185`. Fazy 0–5 z briefu; raport wraca do wątku na M1.

## Samokontrola

- `scheduledTaskId`: `scheduled-task:d1168ff6-0446-4e7b-bb1d-08e3ec61d111`, wątek M1 `mcp:launch:46c11bdc3191884cb43664d3501b29469eb84bc305199896f0a57cbe058ff858`, WYŁĄCZONA 2026-12-16 ~20:30 (fala zakończona).

## Blokady / obejścia

- 2026-12-16 18:10: M6 nie ma Xcode (tylko CLT). Obejście bez Apple ID: M1 serwuje tar `/Applications/Xcode.app` (27.2, 3,7 GB) po tailnecie (`bun claude-tmp/xcode-share/serve.ts`, port 9417, ~90 min); M6 rozpakowuje i używa `DEVELOPER_DIR` bez `xcode-select`. Do czasu działającego Xcode na M6 bramki `make test` idą na M1 przez delegate_task (bez podpisu). Ewentualna jedna komenda sudo (licencja/first launch) → właściciel.
- 2026-12-16 18:40: Xcode 27.2 (27B52) rozpakowany na M6 w /Applications (codesign OK). Udział `/xcode-share` zdjęty z Serve na M1, serwer zatrzymany, katalog usunięty. Czeka na właściciela: jedna komenda sudo na M6 (xcode-select + licencja + first launch); potem wykonawca sam pobiera platformę iOS.
- 2026-12-16 19:39: właściciel uruchomił sudo na M6; first launch OK (`checkFirstLaunchStatus` 0). Blokada zdjęta. M6 pobiera platformę iOS. PR #3 (faza 3): bramka M1 zielona (124 testy), Live Activity zweryfikowana; CI czekało na runner, ponowione.
- 2026-12-16 ~19:55: runtime iOS 27.2 zainstalowany na M6, iPhone 18 Pro (006BADF0-2A5D-4F55-AA0B-D42EFC98EF3F) uruchomiony. Bramki `make test` i Symulator od teraz na M6.
