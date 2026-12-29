# Co kliknąć, żeby wydać VoiceBar

Lista obejmuje **wyłącznie kroki, które musi wykonać właściciel osobiście** (jeden krok = jedna czynność). Wszystkie stałe identyfikatory zostały sprawdzone z `Config/Identity.xcconfig` (`IDENTITY_IS_PLACEHOLDER = NO`):

- App Group: `group.pl.coderoad.voicebar`
- App Bundle ID: `pl.coderoad.voicebar`
- Keyboard Extension Bundle ID: `pl.coderoad.voicebar.keyboard`
- Widgets Extension Bundle ID: `pl.coderoad.voicebar.widgets`
- SKU: `voicebar-001`

Wszystkie gotowe teksty do wklejenia (PL/EN, Review Notes, App Privacy, Age Rating, Polityka Prywatności) są w [`docs/app-store-submission.md`](./app-store-submission.md).

*(Potwierdzone jako zbędne — nie ma na liście: notoryzacja iOS nie dotyczy App Store; uprawnienie Accessibility nie istnieje w iOS; ikona `1024×1024` RGB bez kanału alfa jest już w projekcie; Xcode 27.2 / iOS 18.0 spełnia wymagania 2026 i kwietnia 2027; `ITSAppUsesNonExemptEncryption: false` zwalnia z deklaracji szyfrowania, w tym we Francji.)*

---

## Część A — Najkrótsza droga do wewnętrznego TestFlight (bez Beta App Review)

Do wewnętrznego TestFlight **nie są potrzebne** zrzuty ekranu, Polityka Prywatności, opis w App Store, Age Rating ani status EU DSA.

### 1. Zaakceptuj aktualną umowę Apple Developer (jeśli oczekuje)
- **Link:** https://appstoreconnect.apple.com/business
- **Co wpisać / kliknąć:** Zakładka **Agreements** → jeśli przy **Apple Developer Program License Agreement** widnieje przycisk **View and Agree** / **Accept** (zaktualizowana 13.10.2026), zaakceptuj ją. *(Paid Apps Agreement nie jest wymagana dla darmowej aplikacji.)*
- **Jak poznać, że zadziałało:** Status umowy to **Active**, a na górze App Store Connect nie ma banera o brakującej akceptacji umowy.

### 2. Utwórz App Group `group.pl.coderoad.voicebar`
- **Link:** https://developer.apple.com/account/resources/identifiers/list/applicationGroup
- **Co wpisać / kliknąć:** Kliknij **`+`** → wybierz **App Groups** → **Continue** → wpisz:
  - Description: `VoiceBar Shared Group`
  - Identifier: `group.pl.coderoad.voicebar`
  → **Continue** → **Register**.
- **Jak poznać, że zadziałało:** `group.pl.coderoad.voicebar` jest widoczna na liście App Groups.

### 3. Przypisz App Group do App ID aplikacji (`pl.coderoad.voicebar`)
- **Link:** https://developer.apple.com/account/resources/identifiers/list/bundleId
- **Co wpisać / kliknąć:** Otwórz `pl.coderoad.voicebar` → przy **App Groups** kliknij **Configure** → zaznacz `group.pl.coderoad.voicebar` → **Continue** → **Save** → **Confirm**.
- **Jak poznać, że zadziałało:** Po ponownym otwarciu `pl.coderoad.voicebar` przy **App Groups** widać zaznaczoną `group.pl.coderoad.voicebar`.

### 4. Przypisz App Group do App ID klawiatury (`pl.coderoad.voicebar.keyboard`)
- **Link:** https://developer.apple.com/account/resources/identifiers/list/bundleId
- **Co wpisać / kliknąć:** Otwórz `pl.coderoad.voicebar.keyboard` → przy **App Groups** kliknij **Configure** → zaznacz `group.pl.coderoad.voicebar` → **Continue** → **Save** → **Confirm**.
- **Jak poznać, że zadziałało:** W szczegółach `pl.coderoad.voicebar.keyboard` w sekcji **App Groups** jest zaznaczona `group.pl.coderoad.voicebar`.

### 5. Przypisz App Group do App ID widżetu (`pl.coderoad.voicebar.widgets`)
- **Link:** https://developer.apple.com/account/resources/identifiers/list/bundleId
- **Co wpisać / kliknąć:** Otwórz `pl.coderoad.voicebar.widgets` → przy **App Groups** kliknij **Configure** → zaznacz `group.pl.coderoad.voicebar` → **Continue** → **Save** → **Confirm**.
- **Jak poznać, że zadziałało:** Wszystkie trzy App ID mają przypisaną `group.pl.coderoad.voicebar`.

### 6. Utwórz rekord aplikacji VoiceBar w App Store Connect
- **Link:** https://appstoreconnect.apple.com/apps
- **Co wpisać / kliknąć:** Kliknij **`+`** → **New App** → wypełnij:
  - Platforms: zaznacz tylko **iOS**
  - Name: `VoiceBar` *(jeśli zajęte w języku polskim: `VoiceBar — Dyktowanie`)*
  - Primary Language: **Polish**
  - Bundle ID: wybierz `pl.coderoad.voicebar`
  - SKU: `voicebar-001` *(niezmienialne po utworzeniu)*
  - User Access: **Full Access**
  → kliknij **Create**.
- **Jak poznać, że zadziałało:** Otwiera się strona **VoiceBar** ze statusem **Prepare for Submission**, a w **General → App Information** widnieją SKU `voicebar-001` oraz nadany `Apple ID`.

> **Przekazanie do agenta (po kroku 6):** Daj znać koordynatorowi, że App Group i rekord aplikacji są gotowe. Agent na `mac-pro-m1` wygeneruje 3 profile (`agent-signing.ts`), sprawdzi podpisane archiwum (`make archive-check`) i wyśle pierwszy build (`make testflight`).

### 7. Utwórz wewnętrzną grupę TestFlight i dodaj siebie jako testera
- **Link:** https://appstoreconnect.apple.com/apps *(otwórz **VoiceBar** → zakładka **TestFlight**)*
- **Co wpisać / kliknąć:** W lewym panelu przy **Internal Testing** kliknij **`+`** → Name: `Wewnętrzne` → zaznacz **Enable automatic distribution** → **Create** → kliknij **Invite Testers** (lub **`+`** przy Testers) → zaznacz swoje konto App Store Connect → **Add**.
- **Jak poznać, że zadziałało:** Twoje konto pojawia się na liście grupy; gdy build wysłany z `mac-pro-m1` przejdzie ze statusu *Processing* na *Ready to Test* (bez pytania o szyfrowanie), VoiceBar pojawia się w aplikacji **TestFlight** na Twoim iPhonie.

### 8. Zweryfikuj aplikację na fizycznym iPhonie (z prawdziwym kluczem API)
- **Link:** aplikacja **TestFlight** na iPhonie *(zaproszenie przychodzi też mailem po kroku 7)*
- **Co sprawdzić:**
  1. Dyktowanie z prawdziwym kluczem API, wstawienie wyniku i Cofnij.
  2. Powrót z aplikacji do tego samego pola oraz zmiana pola w trakcie (np. Temat → Treść w Mailu).
  3. Połączenie telefoniczne, Siri i przełączenie słuchawek w trakcie nagrywania — czy przerwane nagranie trafia do Historii i daje się ponowić (również start nowego nagrania podczas przerwania).
  4. Przycisk „Otwórz VoiceBar” bez włączonego Pełnego dostępu.
  5. VoiceOver i duża czcionka w Ustawieniach oraz na klawiaturze.
  6. Zamknięcie aplikacji w trakcie wysyłania: po ponownym otwarciu nagranie ma być w Historii.
  7. Live Activity: jeden wpis, właściwy stan, otwieranie aplikacji po dotknięciu.
  8. Onboarding: kroki 1–2 zmieniają się na „Gotowe” po włączeniu klawiatury i pełnego dostępu.
- **Jak poznać, że zadziałało:** Dyktowanie działa stabilnie w realnych aplikacjach, przerwane nagranie nie ginie, a lista ewentualnych poprawek przed App Store jest zamknięta.

---

## Część B — Wydanie w App Store

Wykonuj po pozytywnym teście w TestFlight oraz podjęciu decyzji z sekcji **Decyzje przed App Store** poniżej.

### 9. Opublikuj Politykę Prywatności i stronę Wsparcia (Support URL)
- **Link:** własny hosting / domena (docelowe adresy `https://...`)
- **Co wpisać / kliknąć:** Opublikuj wypełnione teksty Polityki Prywatności (PL i EN z `docs/app-store-submission.md` §4, z uzupełnionymi danymi administratora i kontaktem) pod publicznym adresem `https://...` oraz stronę Support URL zawierającą prawdziwe dane kontaktowe (e-mail, dane podmiotu wymagane prawem lokalnym). Przekaż adres Polityki Prywatności koordynatorowi, aby agent dodał link w `SettingsView` (wymóg Guideline 5.1.1(i)) i wysłał finalny build do App Store Connect.
- **Jak poznać, że zadziałało:** Oba adresy otwierają się w oknie incognito bez logowania (HTTP 200), a nowy build z linkiem do Polityki Prywatności w Ustawieniach jest widoczny w TestFlight.

### 10. Potwierdź status przedsiębiorcy EU DSA (Trader Status)
- **Link:** https://appstoreconnect.apple.com/business
- **Co wpisać / kliknąć:** Zakładka **Agreements** → sekcja **Compliance** → przy **Digital Services Act** kliknij **Complete Compliance Requirements** *(pomiń, jeśli konto organizacji ma już zweryfikowany status)* → wybierz **This is a trader account** → potwierdź adres D-U-N-S, wpisz publiczny telefon i e-mail do publikacji w UE, potwierdź oba kodem 2FA i załącz dokument rejestrowy spółki, jeśli Apple o niego poprosi → **Confirm**. Następnie w **VoiceBar → General → App Compliance** sprawdź status DSA dla VoiceBar.
- **Jak poznać, że zadziałało:** W **Business → Agreements → Compliance** oraz w **VoiceBar → App Compliance** nie ma komunikatu o brakującym statusie DSA ani o wstrzymaniu dystrybucji w UE.

### 11. Uzupełnij App Information (Nazwa, Podtytuł, Kategorie, Content Rights)
- **Link:** https://appstoreconnect.apple.com/apps *(otwórz **VoiceBar** → **General → App Information**)*
- **Co wpisać / kliknąć:**
  - Lokalizacja **Polish**: Name `VoiceBar`, Subtitle `Klawiatura do dyktowania AI`.
  - Dodaj lokalizację **English (U.S.)**: Name `VoiceBar`, Subtitle `BYOK Voice Dictation Keyboard`.
  - **Category**: Primary = `Productivity`, Secondary = `Utilities`.
  - **Content Rights → Set Up Content Rights Information**: wybierz **No, it does not contain, show, or access third-party content** → **Done**.
  - Kliknij **Save**.
- **Jak poznać, że zadziałało:** Strona zapisuje się bez ostrzeżeń walidacji; widoczne są obie lokalizacje, kategorie i ustawione Content Rights.

### 12. Wypełnij kwestionariusz Age Rating (w tym nowe deskryptory z 16.11.2026)
- **Link:** https://appstoreconnect.apple.com/apps *(otwórz **VoiceBar** → **General → App Information → Age Ratings**)*
- **Co wpisać / kliknąć:** Kliknij **Set Up Age Ratings** → we wszystkich krokach wybierz **No / None** (w tym **Shared Location: No** oraz **Dating and Relationships: No**) → w **Age Categories and Override** wybierz **Not Applicable** → kliknij **Save**.
- **Jak poznać, że zadziałało:** W sekcji **Age Ratings** wyświetla się **4+** globalnie (Brazylia: **AL**, Korea: **All**, Wietnam: **00+**) bez brakujących pytań.

### 13. Uzupełnij i opublikuj App Privacy (Privacy Policy URL + etykieta danych)
- **Link:** https://appstoreconnect.apple.com/apps *(otwórz **VoiceBar** → **App Privacy** w lewym menu)*
- **Co wpisać / kliknąć:**
  - Przy **Privacy Policy** kliknij **Edit** → wklej opublikowany URL polityki prywatności (dla PL i EN) → **Save**.
  - Kliknij **Get Started** → zgodnie z rekomendacją (patrz Decyzja 5): **Yes, we collect data from this app** → zaznacz **Audio Data** i **Other User Content** → **Save** → dla obu typów ustaw: cel = **App Functionality**, powiązane z użytkownikiem = **No**, śledzenie = **No** → **Save**.
  - Kliknij **Publish** w prawym górnym rogu i potwierdź.
- **Jak poznać, że zadziałało:** Znika przycisk **Get Started**, w **Product Page Preview** pojawia się etykieta **Data Not Linked to You** (*Audio Data*, *Other User Content*), a status zmian jest opublikowany.

### 14. Ustaw cenę, dostępność krajową i wyłącz Apple Silicon Mac / Apple Vision Pro
- **Link:** https://appstoreconnect.apple.com/apps *(otwórz **VoiceBar** → **Monetization → Pricing and Availability**)*
- **Co wpisać / kliknąć:**
  - **Price Schedule → Add Pricing**: Base Country = `Poland`, Price = `Free (0.00)` → **Next** → **Confirm**.
  - **App Availability → Set Up Availability**: wybierz kraje (np. **All Countries or Regions** lub **Specific Countries or Regions** bez `China mainland`, jeśli brak ICP; `France` zostaw zaznaczoną — brak wymogu deklaracji ANSSI) → **Next** → **Confirm**.
  - **iPhone and iPad Apps on Apple Silicon Mac**: odznacz **Make this app available**.
  - **iPhone and iPad Apps on Apple Vision Pro**: odznacz **Make this app available on Apple Vision Pro**.
  - Kliknij **Save**.
- **Jak poznać, że zadziałało:** Cena to **Free**, wybrane kraje są zapisane, a oba pola dostępności dla Mac i Vision Pro są odznaczone.

### 15. Wgraj świeże zrzuty ekranu i wypełnij kartę wersji 1.0.0
- **Link:** https://appstoreconnect.apple.com/apps *(otwórz **VoiceBar** → **Distribution → iOS App 1.0 Prepare for Submission**)*
- **Co wpisać / kliknąć:**
  - **Screenshots** (dla PL i EN): wgraj 3–5 świeżych zrzutów aplikacji w użyciu (**RGB PNG/JPG bez kanału alfa** — nie wgrywaj plików z `docs/screens/`) w rozmiarze **iPhone with Dynamic Island (large display)**: `1320 × 2868` px (lub `1290 × 2796` / `1260 × 2736`) oraz **iPhone with Dynamic Island (medium display)**: `1206 × 2622` px (lub `1179 × 2556`). *(Uwaga: przy zgłoszeniu od kwietnia 2027 potrzebne będą także zrzuty iPhone Duo.)*
  - **Promotional Text** (opcjonalnie), **Description**, **Keywords**, **Support URL**: wklej gotowe teksty z `docs/app-store-submission.md` §3 osobno dla **Polish** i **English (U.S.)**.
  - **Copyright**: `2026 Amazing Company sp. z o.o.`
  - **Build**: kliknij **`+`** i wybierz finalny build z TestFlight (ten z linkiem do Polityki Prywatności i wdrożonymi decyzjami).
  - **Version Release**: wybierz **Manually release this version**.
  - Kliknij **Save**.
- **Jak poznać, że zadziałało:** Zrzuty przechodzą walidację wymiarów/braku kanału alfa, wszystkie pola mieszczą się w limitach, a build jest przypięty do wersji 1.0.0.

### 16. Wygeneruj tymczasowy klucz API dla recenzenta i wypełnij App Review Information
- **Linki:** panel wybranego dostawcy (np. https://console.groq.com/keys lub https://platform.openai.com/api-keys) oraz https://appstoreconnect.apple.com/apps *(**VoiceBar → iOS App 1.0 → App Review Information**)*
- **Co wpisać / kliknąć:**
  - U wybranego dostawcy utwórz osobny klucz API z twardym limitem budżetu (np. $2–$5).
  - W **App Review Information**:
    - Odznacz **Sign-in required**.
    - **Contact Information**: wpisz imię, nazwisko, e-mail i telefon w formacie międzynarodowym ze znakiem `+` (np. `+48...`).
    - **Notes**: wklej angielską notatkę z `docs/app-store-submission.md` §3.6, podmieniając `<PROVIDER_NAME>` i `<TEMP_REVIEW_API_KEY>`. *(Nie zapisuj klucza w git.)*
    - *(Opcjonalnie)* **Attachment**: dodaj 30–60 s nagranie ekranu z fizycznego iPhone'a pokazujące dyktowanie z klawiatury i Live Activity.
  - Kliknij **Save**.
- **Jak poznać, że zadziałało:** Sekcja zapisuje się bez błędu formatu numeru telefonu.

### 17. Wyślij wersję 1.0.0 do App Review
- **Link:** https://appstoreconnect.apple.com/apps *(**VoiceBar → iOS App 1.0**)*
- **Co wpisać / kliknąć:** Kliknij **Add for Review** → sprawdź podsumowanie → kliknij **Submit to App Review**.
- **Jak poznać, że zadziałało:** Status wersji zmienia się na **Waiting for Review**, a na e-mail konta przychodzi potwierdzenie złożenia zgłoszenia.

### 18. Po zatwierdzeniu: unieważnij klucz API recenzenta i opublikuj wersję
- **Linki:** panel dostawcy z kroku 16 oraz https://appstoreconnect.apple.com/apps *(**VoiceBar → iOS App 1.0**)*
- **Co wpisać / kliknąć:** Gdy status zmieni się na **Pending Developer Release**, najpierw **usuń/unieważnij tymczasowy klucz API** u dostawcy, a następnie kliknij **Release This Version** w App Store Connect.
- **Jak poznać, że zadziałało:** Klucz nie działa / zniknął z panelu dostawcy, a status aplikacji w App Store Connect zmienia się na **Ready for Distribution**.

---

## Decyzje przed App Store (krótkie rozstrzygnięcia właściciela)

| # | Decyzja | Ryzyko / kontekst | Rekomendacja |
| --- | --- | --- | --- |
| 1 | **URL Polityki Prywatności i Support URL** | Twardy bloker App Store (Guideline 5.1.1(i), 2.1(a)); brak linku w `SettingsView`. | Opublikować na własnej domenie (PL+EN) i przekazać URL agentowi do wstawienia w `SettingsView`. |
| 2 | **Mikrofon w tle vs opis uprawnienia** | `AudioCapture` utrzymuje aktywny `AVAudioEngine` przez cały czas bezczynności sesji (1–30 min), a `NSMicrophoneUsageDescription` mówi „tylko podczas dyktowania” (ryzyko 2.5.4 / 2.5.14). | Zmienić opis uprawnienia, np.: „VoiceBar używa mikrofonu do dyktowania. W trakcie sesji mikrofon jest włączony także w tle, ale nagrywany i wysyłany jest tylko dźwięk dyktowania.” Zatrzymywanie mikrofonu między dyktowaniami odpada bez zmiany architektury: iOS uśpiłby aplikację i klawiatura nie mogłaby zacząć nagrania. |
| 3 | **Otwieranie aplikacji z klawiatury (`openURL`)** | `KeyboardViewController.openHostApp` używa selektora przez responder chain; Guideline 4.4.1 zabrania klawiaturom uruchamiania innych aplikacji poza Ustawieniami, a prywatny mechanizm grozi odrzuceniem z 2.5.1. | Na TestFlight zostawić i sprawdzić, czy działa. Przed App Store usunąć obejście `openURL` i zastąpić je krótką instrukcją „Otwórz aplikację VoiceBar, aby rozpocząć sesję”. Koszt: jedno ręczne przejście do aplikacji na początku sesji. |
| 4 | **Brak liter i cyfr na klawiaturze** | Guideline 4.4.1 wymaga funkcji wprowadzania tekstu i działania bez Pełnego dostępu; obecnie bez Pełnego dostępu działają Spacja/Backspace/Enter/Globus. | Wysłać v1 bez QWERTY i wyjaśnić w Review Notes dedykowany model paska dyktowania z jednym kliknięciem przełączenia na klawiaturę systemową; prosty układ znaków dodać tylko w razie wyraźnej uwagi App Review. |
| 5 | **Deklaracja App Privacy i `PrivacyInfo.xcprivacy`** | Nagrania audio trafiają bezpośrednio do zewnętrznych API (np. ElevenLabs loguje domyślnie); puste `NSPrivacyCollectedDataTypes` / „Data Not Collected” może zostać zakwestionowane w Review. | Zadeklarować **Audio Data** i **Other User Content** (*App Functionality*, *Not Linked to You*, *Not Used for Tracking*) i zsynchronizować `App/Resources/PrivacyInfo.xcprivacy`. |
| 6 | **Treść zgody na wysyłanie danych (`SettingsView`)** | Zgoda per dostawca, domyślnie wyłączona, z linkami do polityk dostawców — już na `main` (PR #9). | Zaakceptować obecny tekst bez zmian (naszym zdaniem odpowiada wymogom Guideline 5.1.2(i)). |
| 7 | **Status przedsiębiorcy EU DSA** | Spółka `Amazing Company sp. z o.o.` ma status prawny przedsiębiorcy; brak deklaracji blokuje dystrybucję w 27 krajach UE. | Zadeklarować **Trader** na poziomie konta organizacji (w razie wątpliwości prawnych dla darmowej aplikacji skonsultować z doradcą). |
| 8 | **Terytoria (Francja, Chiny) i Mac / Vision Pro** | Domyślnie Apple publikuje aplikację iOS na Apple Silicon Mac i Vision Pro; Francja nie wymaga deklaracji ANSSI dla szyfrowania systemowego; Chiny mogą wymagać ICP. | Wyłączyć **Apple Silicon Mac** i **Apple Vision Pro**; zostawić **Francję** włączoną; odznaczyć **China mainland** na start, jeśli brak zgłoszenia ICP. |
| 9 | **Cena i dostępność nazwy `VoiceBar`** | Płatna aplikacja wymaga umowy Paid Apps; nazwa musi być unikalna w lokalizacji. | **Free** w v1; użyć `VoiceBar`, a gdyby nazwa była zajęta — `VoiceBar — Dyktowanie` (PL) / `VoiceBar Dictation` (EN). |
| 10 | **Klucz API dla recenzenta Apple** | Brak możliwości przetestowania dyktowania grozi odrzuceniem z Guideline 2.1(a). | Utworzyć tymczasowy klucz API z twardym limitem $2–$5 (np. Groq lub OpenAI), podać wyłącznie w *App Review Notes* i unieważnić natychmiast po akceptacji. |
