# VoiceBar — App Store Submission & Release Readiness

Verified against official Apple Developer pages (`developer.apple.com`) on **2026-12-29** and against repository `main` (`63471d8e13a809df6c2352edc8dff78a5cd30fda`).

> **Scope note:** VoiceBar is an iPhone-only iOS dictation keyboard (`VoiceBar` host app + `VoiceBarKeyboard` extension + `VoiceBarWidgets` Live Activity extension, `VoiceBarKit` local Swift package with zero third-party SDKs). There is no VoiceBar backend; recordings and optional AI text-cleanup requests go directly from the user's device to the cloud provider chosen by the user with their own API key (BYOK). Parallel technical fixes currently in progress on another branch are intentionally omitted from the gap table below.

---

## 1. Verified Apple Requirements (checked 2026-12-29)

### 1.1 Age Rating Questionnaire & the January 12, 2027 Deadline

- **Claim verified:** **TRUE**, with an important nuance for brand-new apps.
- **What is required and by when:**
  - Starting **November 16, 2026**, App Store Connect added two new content descriptors to the Age Rating questionnaire:
    1. **Shared Location** (*Capabilities*): *"Sharing of real-world location with another person or group"* (current or ongoing, live or background, precise or approximate).
    2. **Dating and Relationships** (*Mature Themes*): *"Features that enable dating or relationship connections between real people and/or a virtual companion that engages a user in sexual or romantic content."*
  - Developers must declare these when submitting an app update or editing the age rating questionnaire, and **all apps must have these declarations completed by January 12, 2027**.
  - **Rating impact:**
    - *Dating and Relationships* forces a minimum **18+** global rating (**A18** in Brazil, **19+** in Korea, **18+** in Vietnam).
    - *Shared Location* keeps **4+** globally (**All** in Korea, **00+** in Vietnam), but triggers **A16** in Brazil (unless an official lower rating is granted by Brazil's MJSP).
- **Does it affect a new app that has not been submitted yet?**
  - **Only as part of normal first-submission setup — not as a separate urgent January 12, 2027 break.** Because both descriptors have been live in the App Store Connect questionnaire since November 16, 2026, completing **Age Ratings** for a brand-new app before App Store submission automatically covers them. For an unpublished or TestFlight-only app, nothing breaks on January 12, 2027; the deadline exists to catch already-published apps that have not been updated since November 16, 2026.
  - **UNCONFIRMED:** Apple's November 2, 2026 announcement does not state the exact automated enforcement penalty if an existing published app misses January 12, 2027 (for the earlier January 31, 2026 age-rating overhaul, Apple stated that missing responses cause *"an interruption when submitting your app updates in App Store Connect"*).
- **Answers fitting VoiceBar:** **No / None** for every descriptor (including **Shared Location: No** and **Dating and Relationships: No**), and **Not Applicable** for Age Categories / Override → global rating **4+** (Brazil: **AL**, Korea: **All**, Vietnam: **00+**; OS earlier than 26: **4+**).
- **Apple sources (read 2026-12-29):**
  - [Upcoming: New age rating content descriptors in App Store Connect](https://developer.apple.com/news/?id=yxkh08us) (published 2026-11-02)
  - [Age ratings values and definitions](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/)
  - [Set an app age rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/)
  - [Upcoming Requirements](https://developer.apple.com/support/upcoming-requirements/)

### 1.2 Minimum Xcode, iOS SDK, and Deployment Target

| Requirement | Apple minimum (verified 2026-12-29) | VoiceBar (`project.yml` & M1 host) | Status |
| --- | --- | --- | --- |
| Current SDK / Xcode (since 2026-04-28) | Xcode 26+, iOS 26 SDK+ | Xcode 27.2 (`27B52`), iOS 27.2 SDK | **PASS** |
| Current deployment target (since 2026-09-09) | iOS 13.0+ | iOS 18.0 | **PASS** |
| Upcoming SDK (effective April 2027) | Xcode 27+, iOS 27 SDK+ | Xcode 27.2, iOS 27.2 SDK | **PASS** |
| Upcoming deployment target (effective April 2027) | iOS 15.0+ | iOS 18.0 | **PASS** |
| Upcoming iPhone Duo screenshots (effective April 2027) | Required for submissions using iOS 27.1 SDK+ starting April 2027 | Built with iOS 27.2 SDK; no iPhone Duo screenshots yet | **OK before April 2027; required from April 2027** |

- **Apple sources (read 2026-12-29):**
  - [Upcoming Requirements](https://developer.apple.com/support/upcoming-requirements/)
  - [Submitting Apps to the App Store](https://developer.apple.com/app-store/submitting/)
  - [Prepare and submit your apps for iPhone Duo](https://developer.apple.com/news/?id=kkphp5qo) (published 2026-10-05)

### 1.3 App Store Connect Requirements for a New iPhone App

- **Program License Agreement prerequisite:** The Account Holder must sign the latest Apple Developer Program License Agreement in **Business → Agreements** before adding a new app record (Apple published an updated agreement on 2026-10-13). The Paid Apps Agreement is only needed if charging for the app; Free apps do not require it.
  - Sources (read 2026-12-29): [Add a new app](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/), [Updated Apple Developer Program License Agreement](https://developer.apple.com/news/?id=17mwd36z), [Set a price](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price/).
- **Privacy Policy URL:**
  - Required in **App Store Connect → App Privacy** (localizable).
  - **Also required inside the app itself** under App Review Guideline **5.1.1(i)**: must be easily accessible in-app and must explicitly identify what data is collected, how it is collected and used, confirm third-party protection standards, and explain retention/deletion and consent revocation.
  - **Current code gap:** `App/Sources/Views/SettingsView.swift` links to each external provider's privacy policy, but has **no link to VoiceBar's own privacy policy**.
  - Sources (read 2026-12-29): [App Review Guidelines §5.1.1(i)](https://developer.apple.com/app-store/review/guidelines/), [Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/).
- **Support URL (required, localizable):** Must include `https://` and lead to actual contact information (legal address, email address, telephone number, as required by local law) so users can reach the developer for issues and feedback. No placeholder or 404 pages (Guideline 2.1(a)). Marketing URL is optional.
  - Source (read 2026-12-29): [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/).
- **App Privacy Answers (Privacy Nutrition Label):**
  - Required and must be **Published** in **App Privacy**.
  - Apple defines *"Collect"* as transmitting data off the device in a way that allows you and/or your third-party partners to access it longer than needed to service the request in real time. Optional disclosure requires *all four* criteria, including that collection is *infrequent and not part of the app's primary functionality* — which does **not** apply to voice dictation in a dictation app.
  - VoiceBar has no backend and links zero third-party SDKs; however, the app hard-codes five cloud provider APIs and transmits voice recordings (and optionally transcript text for AI cleanup) off-device, and some providers (e.g. ElevenLabs, the default provider, per `docs/providers.md`) have request logging enabled by default unless the user has enterprise zero-retention.
  - **Recommendation (owner decision):** Declare **Audio Data** (and **Other User Content** for optional AI text enhancement) as **Used for App Functionality**, **Not Linked to User**, **Not Used for Tracking**, and mirror `NSPrivacyCollectedDataTypeAudioData` (and `NSPrivacyCollectedDataTypeOtherUserContent` if declared) in `App/Resources/PrivacyInfo.xcprivacy`. Keep `Keyboard/Sources/PrivacyInfo.xcprivacy` `NSPrivacyCollectedDataTypes` empty because the keyboard extension never records audio and never calls the network.
  - Sources (read 2026-12-29): [App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/), [Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/), [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files), [NSPrivacyCollectedDataType](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacycollecteddatatypes/nsprivacycollecteddatatype).
- **Export Compliance (including France):**
  - VoiceBar uses **only** Apple OS built-in cryptography (`URLSession` HTTPS/TLS and `Security` Keychain; zero third-party/custom encryption libraries).
  - `project.yml` already sets `ITSAppUsesNonExemptEncryption: false` in `App/Generated/Info.plist`.
  - Per Apple's official encryption table, when *"Your app uses encryption limited to that within the Apple operating system"*, **no documentation is required in App Store Connect** — **no French ANSSI encryption declaration upload is required**, even when distributing in France.
  - Owner legal note: Apple states developers remain responsible for verifying U.S. EAR rules (including whether an annual BIS self-classification report applies to exempt encryption) and applicable French ANSSI rules if non-OS encryption is ever added.
  - Sources (read 2026-12-29): [Export compliance documentation for encryption](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/), [Overview of export compliance](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/), [Complying with Encryption Export Regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations), [ITSAppUsesNonExemptEncryption](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption).
- **EU Digital Services Act (DSA) Trader Status:**
  - Mandatory declaration for all apps on the App Store (even if not distributed in the EU); without verified trader status, apps are withheld or removed across all 27 EU territories.
  - Because the Apple Developer account is an organization with commercial legal status (`Amazing Company sp. z o.o.`), Apple's guidance notes that having legal status associated with business activity generally indicates **Trader** status (informational only; not legal advice).
  - For Organizations, the D-U-N-S address is populated automatically; Account Holder or Admin enters and 2FA-verifies a public **phone number** and **email address** (displayed on EU App Store product pages) and uploads business verification documents if not already verified at the account level.
  - Source (read 2026-12-29): [Manage EU Digital Services Act trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/).
- **Price, Availability, Content Rights, and Platform Opt-Outs:**
  - **Price:** Required (`Free` recommended for BYOK v1).
  - **Availability:** Required (`All Countries or Regions` or selected territories; note China mainland requires MIIT ICP filing for covered apps, so unchecking China mainland avoids ICP blocks if no filing exists; France can stay enabled).
  - **Apple Silicon Mac & Apple Vision Pro opt-out:** By default, Apple publishes compatible iOS apps automatically on Apple Silicon Macs and Apple Vision Pro unless you deselect both checkboxes in **Pricing and Availability**. VoiceBar is an iPhone-only keyboard extension never tested on macOS or visionOS — **opt out of both**.
  - **Content Rights:** Select *"No, it does not contain, show, or access third-party content"*.
  - **License Agreement:** Apple's Standard EULA (default).
  - Sources (read 2026-12-29): [Set a price](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price/), [Manage availability](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store/), [Apple Silicon Mac availability](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-macs-with-apple-silicon/), [Apple Vision Pro availability](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-of-iphone-and-ipad-apps-on-apple-vision-pro/), [App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/).
- **Categories:**
  - **Primary Category (required):** `Productivity` — Apple explicitly lists *"audio dictation"* as an example under Productivity.
  - **Secondary Category (optional):** `Utilities` (or `Business`, which also lists *"dictation"*).
  - Source (read 2026-12-29): [Choosing a category](https://developer.apple.com/app-store/categories/).
- **Copyright (required):** Format `YYYY Entity Name` (Apple inserts `©` automatically), e.g. `2026 Amazing Company sp. z o.o.` (matching `LICENSE.md`).
  - Source (read 2026-12-29): [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/).
- **Review Contact & How Reviewers Test an App Requiring a Provider API Key:**
  - **Contact:** Name, email, and phone number in international format with `+` country code (numbers-only is rejected).
  - **Sign-in required:** Unchecked (VoiceBar has no account system).
  - **Testing with a provider API key (Guideline 2.1(a)):** App Review must be able to test core dictation end-to-end without signing up for a third-party vendor. If reviewers cannot transcribe, Apple rejects under **2.1 App Completeness**.
    - **Recommended approach:** Create a **dedicated, spend-capped temporary API key** ($2–$5 hard budget limit, e.g. Groq or OpenAI) solely for App Review, paste it **only in App Review Information → Notes** (never in git or the binary) with English step-by-step instructions translating the Polish UI labels, set **Version Release** to **Manual**, and **revoke the key immediately** once approved. Optionally attach a 30–60 s screen recording from a physical iPhone showing keyboard dictation and Live Activity.
    - **Alternative (not recommended for v1):** Built-in demo mode requires prior Apple approval per Guideline 2.1(a) and extra engineering work.
  - Sources (read 2026-12-29): [App Review Guidelines §2.1(a)](https://developer.apple.com/app-store/review/guidelines/), [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/).

### 1.4 Screenshots and App Icon

- **App Store Connect Screenshot Specifications (verified 2026-12-29):**
  - Formats: `.jpeg`, `.jpg`, or `.png`; **1 to 10 screenshots** per display size; **alpha channels and transparencies are forbidden**.
  - Required iPhone slots on Apple's specification page:
    - Top summary requires at least one screenshot for **iPhone with Dynamic Island (medium display)**: `1179 × 2556` px or `1206 × 2622` px (portrait; or landscape swapped).
    - Specification table also marks **iPhone with Face ID (large display)** (`1284 × 2778` or `1242 × 2688`) as *"Required if app runs on iPhone and screenshots for iPhone with Dynamic Island (large display) aren't provided"* — where **iPhone with Dynamic Island (large display)** accepts **`1320 × 2868`**, **`1290 × 2796`**, or **`1260 × 2736`** px (portrait).
    - **Practical rule:** Upload a clean portrait set at **1320 × 2868** (large Dynamic Island) **and** **1206 × 2622** (medium Dynamic Island) so both documented rules are satisfied regardless of ASC slot enforcement.
    - **iPad screenshots:** Not required (`TARGETED_DEVICE_FAMILY = "1"`, iPhone only).
    - **iPhone Duo screenshots:** Not required today; **required starting April 2027** for apps built with iOS 27.1 SDK or later (`1398 × 2034` outer + `2007 × 2853` inner).
  - **Audit of `docs/screens/`:** **Cannot be used as an App Store submission set.**
    - 9 of 11 files (`home.png`, `onboarding.png`, `settings.png`, `settings-test-error.png`, `history.png`, `keyboard-bar.png`, `keyboard-compact.png`, `keyboard-no-full-access.png`, `keyboard-recording.png`) are **`402 × 874` px** (1× logical points, not 3× pixels) and **color type 6 (RGBA — has alpha channel)** → rejected by App Store Connect on both dimensions and alpha channel.
    - Only 2 files (`live-activity-dynamic-island.png`, `live-activity-lock-screen.png`) are **`1206 × 2622` px, RGB (no alpha)**, which matches the medium Dynamic Island slot only (not large Dynamic Island) and shows only Home/Lock Screen Live Activity rather than the app and keyboard in use (Guideline 2.3.3). Several other captures show empty/missing-key/error states.
    - Fresh 3× RGB (no-alpha) screenshots showing the app in use (with active keyboard, populated history, settings, Live Activity) must be captured before App Store submission.
  - Sources (read 2026-12-29): [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/), [App Review Guidelines §2.3.3](https://developer.apple.com/app-store/review/guidelines/).
- **App Icon Audit (verified 2026-12-29):**
  - **PASS:** `App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` is **`1024 × 1024` px, 8-bit RGB (`color_type = 2`), no alpha channel, no `tRNS` transparency chunk** (87,047 bytes), configured as universal iOS `1024x1024` in `Contents.json` and referenced via `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. Visual check confirms a square, unmasked artwork (white microphone + bar on red-orange gradient).
  - Optional future polish (non-blocking): Apple's HIG recommends layered Icon Composer files for custom Liquid Glass / dark / tinted variants, while explicitly confirming non-layered PNGs remain supported.
  - Sources (read 2026-12-29): [App icons (HIG)](https://developer.apple.com/design/human-interface-guidelines/app-icons), [Add an app icon](https://developer.apple.com/help/app-store-connect/manage-app-information/add-an-app-icon/).

### 1.5 Permissions, Extensions, and Confirmed Non-Applicable Items

- **Microphone (`NSMicrophoneUsageDescription`):**
  - Present in `project.yml` (`App/Generated/Info.plist`): `"VoiceBar nagrywa Twój głos tylko podczas dyktowania, żeby zamienić go na tekst u wybranego dostawcy."`
  - **Code/Guideline mismatch (owner decision):** `App/Sources/Audio/AudioCapture.swift` keeps `AVAudioEngine` running continuously for the entire background session idle window (1–30 min, default 5 min), not only during an active recording take. Under Guidelines **2.5.4**, **2.5.14**, and **5.1.1(ii)**, update the purpose string and UI to state that the microphone stays active while the dictation session is open. Stopping capture between takes is not a drop-in alternative: the running audio session is what keeps the host app alive in the background (`docs/spec-v1.md`), so without it iOS would suspend the app and the keyboard could not start a dictation.
  - Sources (read 2026-12-29): [NSMicrophoneUsageDescription](https://developer.apple.com/documentation/bundleresources/information-property-list/nsmicrophoneusagedescription), [App Review Guidelines §2.5.14 & §5.1.1(ii)](https://developer.apple.com/app-store/review/guidelines/).
- **Full Access (`RequestsOpenAccess`):**
  - `RequestsOpenAccess: true` in `project.yml` (`Keyboard/Generated/Info.plist`) is justified because Apple's custom keyboard sandbox makes the shared App Group container read-only without Full Access, and VoiceBarKeyboard writes IPC commands/status to `group.pl.coderoad.voicebar`. The keyboard itself never records audio and never makes network calls, and without Full Access it remains functional (`BasicInputBarView`: space, repeating backspace, return, globe when needed).
  - **Remaining Guideline 4.4.1 & 2.5.1 risks (owner decisions):**
    1. `Keyboard/Sources/KeyboardViewController.swift` opens the host app via responder-chain `NSSelectorFromString("openURL:options:completionHandler:")` + `unsafeBitCast`. Guideline **4.4.1** explicitly states keyboard extensions *"must not: Launch other apps besides Settings"*, and calling an undocumented extension selector risks rejection under **2.5.1**.
    2. VoiceBarKeyboard provides no letter/digit keys (only dictation controls + space/backspace/return/undo/switcher); Guideline **4.4.1** says keyboards must *"Provide keyboard input functionality (such as typed characters)"* and remain functional without Full Access — reviewers may question the lack of letters/digits.
  - Sources (read 2026-12-29): [Configuring open access for a custom keyboard](https://developer.apple.com/documentation/uikit/configuring-open-access-for-a-custom-keyboard), [App Review Guidelines §4.4.1 & §2.5.1](https://developer.apple.com/app-store/review/guidelines/).
- **Background Audio (`UIBackgroundModes: audio`):**
  - Configured in `project.yml` (`App/Generated/Info.plist`). Valid under Guideline **2.5.4** when strictly tied to active audio recording/dictation sessions with clear visual indication (Live Activity / Dynamic Island + iOS orange microphone indicator) and bounded idle auto-timeout. Must be clearly explained in Review Notes.
  - Sources (read 2026-12-29): [UIBackgroundModes](https://developer.apple.com/documentation/bundleresources/information-property-list/uibackgroundmodes), [Configuring background execution modes](https://developer.apple.com/documentation/xcode/configuring-background-execution-modes), [App Review Guidelines §2.5.4](https://developer.apple.com/app-store/review/guidelines/).
- **Privacy Manifest Required Reason APIs (`PrivacyInfo.xcprivacy`):**
  - `App/Resources/PrivacyInfo.xcprivacy` declares `NSPrivacyAccessedAPICategoryUserDefaults` with reason `1C8F.1` (App Group shared `UserDefaults`), `Keyboard/Sources/PrivacyInfo.xcprivacy` with `1C8F.1` and `CA92.1` (the extension's own `UserDefaults`); the widget uses no Required Reason API. Grep of the Swift sources shows no other Required Reason API categories (file timestamps, disk space, system boot time).
  - Sources (read 2026-12-29): [Describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api), [NSPrivacyAccessedAPITypeReasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons).
- **Notarization — CONFIRMED NOT APPLICABLE:**
  - Developer ID Notarization (`notarytool` / `stapler`) applies **only to macOS software distributed outside the Mac App Store**.
  - App Store Connect's iOS **Notarization** workflow applies **only to EU alternative distribution** (alternative marketplaces / web distribution outside the App Store). Standard iOS App Store distribution uses App Review, not Notarization. **Zero notarization steps required.**
  - Sources (read 2026-12-29): [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [Submit for Notarization (alternative distribution)](https://developer.apple.com/help/app-store-connect/managing-alternative-distribution/submit-for-notarization/).
- **Accessibility permission — CONFIRMED NOT APPLICABLE:**
  - macOS Accessibility TCC permission (`AXIsProcessTrustedWithOptions` in `ApplicationServices`) does not exist on iOS. VoiceBar is iOS-only and inserts text through the standard UIKit `UIInputViewController.textDocumentProxy` API. **Zero Accessibility permission steps required.** (App Store Connect's *Accessibility Nutrition Label* for advertising VoiceOver / Larger Text support is optional.)
  - Sources (read 2026-12-29): [AXIsProcessTrustedWithOptions](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions), [Submitting Apps to the App Store](https://developer.apple.com/app-store/submitting/).

### 1.6 TestFlight: Internal Testing vs External Testing

| Aspect | Internal Testing (shortest path) | External Testing |
| --- | --- | --- |
| Who can test | Up to **100** App Store Connect users (Account Holder, Admin, App Manager, Developer, Marketing; excludes Managed Apple Accounts on reserved domains) | Up to **10,000** external testers via email or Public Link (optional device/OS criteria) |
| Beta App Review | **Not required** — available immediately after build processing | **Required** for the first build of each new version (must comply with App Review Guidelines; max 6 submissions / 24 h) |
| Prerequisites | Latest PLA signed; App Group assigned to 3 App IDs; ASC app record created; signed build uploaded; internal group created | Internal group created first; **Test Information** filled (Beta App Description, Feedback Email, Contact Info, Review Notes with temporary API key); **What to Test** per build; Beta App Review approval |
| Export compliance | Handled automatically by `ITSAppUsesNonExemptEncryption: false` | Handled automatically by `ITSAppUsesNonExemptEncryption: false` |
| Store metadata / screenshots / DSA / Privacy Policy | **Not required** | Privacy Policy & Guideline compliance checked during Beta App Review (screenshots optional) |
| Build lifetime | 90 days | 90 days |

- **Apple sources (read 2026-12-29):**
  - [TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
  - [Add internal testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)
  - [Invite external testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/)
  - [Provide test information](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/)
  - [Provide export compliance information for beta builds](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds/)

### 1.7 Upload Path Audit (`docs/release.md` & `scripts/appstore-upload.sh`)

Static inspection of `docs/release.md`, `scripts/appstore-upload.sh`, `Makefile`, `Config/*`, and `project.yml` (not executed):

- **Verified ready in repository:**
  - `Config/Identity.xcconfig` matches all known identifiers: `IDENTITY_IS_PLACEHOLDER = NO`, `VB_APP_BUNDLE_ID = pl.coderoad.voicebar`, `VB_KEYBOARD_BUNDLE_ID = pl.coderoad.voicebar.keyboard`, `VB_WIDGETS_BUNDLE_ID = pl.coderoad.voicebar.widgets`, `VB_APP_GROUP = group.pl.coderoad.voicebar`, `VB_KEYCHAIN_GROUP_SUFFIX = pl.coderoad.voicebar.shared`.
  - `Config/Version.xcconfig` is at `MARKETING_VERSION = 1.0.0`, `CURRENT_PROJECT_VERSION = 1` (valid for the first upload; run `make bump` before every subsequent upload).
  - `xcrun altool --upload-package "$ipa" --api-key "$ASC_KEY_ID" --api-issuer "$ASC_ISSUER_ID" --p8-file-path "$key_path"` matches `altool 27.10.4` syntax shipped with Xcode 27.2.
  - Script guards: refuses if env vars are missing, API key has overly broad permissions (`chmod 600` required) or sits in repo/served folder, `--confirm` mismatches `VB_APP_BUNDLE_ID`, `TEAM_ID` mismatches `VB_TEAM_ID`, or any of the 3 provisioning profiles is missing; unlocks and cleanly removes the temporary signing keychain on exit; verifies `codesign --verify --strict` and `com.apple.security.application-groups:0` on `VoiceBar.app`, `VoiceBarKeyboard.appex`, and `VoiceBarWidgets.appex`.
- **Missing prerequisites blocking first `make archive-check` / `make testflight`:**
  1. **Owner (Apple Developer Portal):** Create App Group `group.pl.coderoad.voicebar` and assign it to all three registered App IDs (`pl.coderoad.voicebar`, `pl.coderoad.voicebar.keyboard`, `pl.coderoad.voicebar.widgets`). Profiles must be generated *after* this assignment so the entitlement is baked into each `.mobileprovision`.
  2. **Owner (App Store Connect):** Ensure the latest Program License Agreement is signed and create the app record (`pl.coderoad.voicebar`, SKU `voicebar-001`, **Full Access** so the ASC API key can upload). `altool --upload-package` fails if no app record exists.
  3. **Agent on `mac-pro-m1` (after owner steps 1–2):** Run `agent-signing.ts` three times (once per bundle ID) to create and record the 3 App Store provisioning profiles in `~/.appstoreconnect/agent-signing.json`, then run `make archive-check` and `make testflight`.
- **Non-blocking script/docs caveats:**
  - `docs/release.md` relies on a sibling repository script (`~/repositories/inbox-swipe/ios/InboxSwipe/scripts/agent-signing.ts`) and `bun` being present on `mac-pro-m1`.
  - `require_signed_with_group` checks `com.apple.security.application-groups:0` on all 3 bundles, but does not explicitly assert `keychain-access-groups` on `VoiceBar.app` (Xcode embeds it from `VoiceBar.entitlements`).
  - `altool --upload-package` omits `--wait`, so server-side validation errors (e.g., build-number collision, privacy manifest issues) only surface asynchronously in App Store Connect / email unless checked via `xcrun altool --build-status`.
  - **UNCONFIRMED from this host:** Live validity/expiration of `~/.appstoreconnect/asc.env`, the `.p8` key, `~/.appstoreconnect/agent-signing.json`, and the Apple Distribution certificate on `mac-pro-m1` (not checked per rules).

---

## 2. Gap Table (What Separates VoiceBar from Release)

*(Excludes the 6 engineering fixes being handled in parallel on another branch.)*

| Requirement | Gate | Current State (`main` `63471d8`) | Who Does It |
| --- | --- | --- | --- |
| Latest Apple Developer PLA signed | TestFlight & App Store | **UNCONFIRMED** (Apple updated PLA on 2026-10-13) | Owner |
| App Group `group.pl.coderoad.voicebar` created & assigned to 3 App IDs | TestFlight & App Store | Missing in Apple Developer Portal | Owner |
| App record in App Store Connect (`pl.coderoad.voicebar`, SKU `voicebar-001`) | TestFlight & App Store | Missing in App Store Connect | Owner |
| 3 App Store provisioning profiles on `mac-pro-m1` (`agent-signing.ts`) | TestFlight & App Store | Blocked on App Group assignment | Agent (`mac-pro-m1`) |
| Signed archive verification (`make archive-check`) & upload (`make testflight`) | TestFlight & App Store | Blocked on profiles & ASC app record | Agent (`mac-pro-m1`) |
| Internal TestFlight group & tester added | TestFlight (internal) | Blocked on ASC app record | Owner |
| Physical iPhone verification (real API key, dictation/undo, field switching, interruptions, no-Full-Access button, VoiceOver/Dynamic Type) | App Store | Not yet run (requires TestFlight build on physical iPhone) | Owner |
| Public Privacy Policy URL & Support URL hosted (live `https://`, real contact info) | App Store | Missing | Owner |
| In-app link to VoiceBar's own Privacy Policy (Guideline 5.1.1(i)) | App Store | Missing in `SettingsView.swift` (only external provider policies linked) | Agent (after owner provides URL) |
| Background microphone engine vs `NSMicrophoneUsageDescription` alignment (2.5.4 / 2.5.14) | App Store | Decision pending (`AudioCapture` runs continuously during idle window while purpose string says "only while dictating") | Owner decision → Agent if code/string changed |
| Keyboard `openURL` responder-chain workaround (4.4.1 / 2.5.1) | App Store | Decision pending (`KeyboardViewController.openHostApp` uses private-style selector via responder chain) | Owner decision → Agent if removed |
| No letters/digits on keyboard (4.4.1) | App Store | Decision pending (space/backspace/return/globe only without Full Access; dictation bar with Full Access) | Owner decision → Agent only if adding keys |
| App Privacy label + `App/Resources/PrivacyInfo.xcprivacy` `NSPrivacyCollectedDataTypes` alignment | App Store | `NSPrivacyCollectedDataTypes` is empty; ASC App Privacy not yet filled/published | Owner decision + ASC entry; Agent updates `App/Resources/PrivacyInfo.xcprivacy` if declaring Audio Data |
| EU DSA Trader Status verified | App Store (EU) | **UNCONFIRMED** at account level; not set for VoiceBar | Owner |
| Age Rating questionnaire completed (incl. `Shared Location` & `Dating and Relationships`) | App Store | Not set yet in ASC | Owner |
| App Store metadata (Name, Subtitle, Description, Keywords, Categories, Copyright, Content Rights, Price, Availability, Mac/Vision Pro opt-out) | App Store | Drafts ready below; not entered in ASC | Owner |
| Fresh App Store screenshots (`1320×2868` & `1206×2622`, RGB no alpha, app in use) | App Store | `docs/screens/` unusable (9 are `402×874` RGBA; 2 are Lock/Home Live Activity only) | Agent (Simulator when build slot free) or Owner (physical iPhone) |
| Temporary spend-capped API key for App Review + Review Notes & Contact | App Store | Not created / not entered in ASC | Owner |
| Xcode 27.2 / iOS 27.2 SDK / iOS 18.0 deployment target | TestFlight & App Store | **Done** — meets both 2026 and April 2027 minimums | — |
| App Icon (`1024×1024` RGB PNG, no alpha) | TestFlight & App Store | **Done** — verified in `App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` | — |
| Export Compliance (`ITSAppUsesNonExemptEncryption: false`, OS encryption only, incl. France) | TestFlight & App Store | **Done** — no ASC documentation or French ANSSI upload required | — |
| Per-provider data-sharing consent + provider privacy links (5.1.2(i)) | App Store | **Done** on `main` (`SettingsView.swift`, off by default, revocable) | — |
| Notarization & Accessibility permission | N/A | **Confirmed not applicable** to iOS App Store apps | — |

---

## 3. Ready-to-Paste App Store Metadata Drafts

Every character and UTF-8 byte count below was measured directly against Apple's limits ([App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/), [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)).

### 3.1 App Name & Subtitle

| Field | Polish (Primary) | English (U.S.) | Apple Limit |
| --- | --- | --- | --- |
| **App Name** | `VoiceBar` *(8 / 30 chars)* | `VoiceBar` *(8 / 30 chars)* | 2–30 chars |
| **Fallback Name** *(only if `VoiceBar` is taken)* | `VoiceBar — Dyktowanie` *(21 / 30 chars)* | `VoiceBar Dictation` *(18 / 30 chars)* | 2–30 chars |
| **Subtitle** | `Klawiatura do dyktowania AI` *(27 / 30 chars)* | `BYOK Voice Dictation Keyboard` *(29 / 30 chars)* | ≤ 30 chars |

### 3.2 Promotional Text *(optional, editable without a new build)*

- **Polish** *(140 / 170 chars)*:
  ```text
  Dyktuj w dowolnej aplikacji na iPhonie z własnym kluczem API. Pięciu dostawców transkrypcji, opcjonalna korekta AI, bez konta i pośredników.
  ```
- **English (U.S.)** *(134 / 170 chars)*:
  ```text
  Dictate in any iPhone app using your own API key. Five transcription providers, optional AI text cleanup, no account and no middlemen.
  ```

### 3.3 Description

- **Polish** *(2,042 / 4,000 chars)*:
  ```text
  VoiceBar to minimalistyczna klawiatura do dyktowania na iPhone'a. Zamiast pełnej klawiatury wyświetla niski pasek z dużym przyciskiem mikrofonu, dzięki czemu widzisz tekst, w którym piszesz. Jednym dotknięciem przełączysz się z powrotem na klawiaturę systemową.

  WŁASNY KLUCZ API — BEZ KONTA I BEZ POŚREDNIKÓW
  VoiceBar nie ma własnych serwerów ani subskrypcji. Nagrania głosu trafiają bezpośrednio z Twojego iPhone'a do dostawcy, którego sam wybierzesz, przy użyciu Twojego własnego klucza API:
  • ElevenLabs (m.in. Scribe v2, Scribe v3)
  • OpenAI (modele GPT Transcribe)
  • Groq (Whisper Large v3 Turbo, Whisper Large v3)
  • Deepgram (Nova-3)
  • Google Gemini (Gemini Transcribe 1, Gemini 3.8 Flash, Gemini 4 Hydrogen)

  WYBÓR JĘZYKA I OPCJONALNA KOREKTA AI
  • Język transkrypcji: polski, angielski lub automatyczne wykrywanie.
  • Opcjonalne ulepszanie tekstu przez AI (domyślnie wyłączone): poprawia interpunkcję, wielkie litery i usuwa wypełniacze za pomocą OpenAI, Groq lub Google Gemini. W razie błędu zachowuje surowy wynik transkrypcji.

  WYGODNE DYKTOWANIE W KAŻDEJ APLIKACJI
  • Sesja w tle z konfigurowalnym limitem bezczynności (1, 5, 15 lub 30 minut) oraz podglądem stanu w Live Activity i Dynamic Island.
  • Klawiatura z wyborem wysokości (standardowa lub niska), miernikiem poziomu głosu, licznikiem czasu, szybkim cofaniem ostatniego wstawienia, powtarzalnym Backspace, Enterem i przyciskiem „Klawiatura”.
  • Bez Pełnego dostępu klawiatura udostępnia podstawowe klawisze (Spacja, Backspace, Enter).

  PRYWATNOŚĆ POD TWOJĄ KONTROLĄ
  • Klucze API są zapisywane wyłącznie w pęku kluczy iOS (Keychain) na Twoim urządzeniu.
  • Osobna, domyślnie wyłączona zgoda na wysyłanie danych dla każdego dostawcy — możesz ją wycofać w dowolnym momencie.
  • Lokalna historia ostatnich 50 dyktowań (wykluczona z kopii zapasowych) oraz tymczasowe zachowanie ostatniego nieudanego lub przerwanego nagrania do 24 godzin w celu ponowienia.
  • Wymaga własnego konta i klucza API u wybranego dostawcy transkrypcji (koszty użycia API rozliczasz bezpośrednio z dostawcą).
  ```

- **English (U.S.)** *(1,906 / 4,000 chars)*:
  ```text
  VoiceBar is a minimalist dictation keyboard for iPhone. Instead of covering half the screen, it shows a low bar with a large microphone button so you can keep reading what you are writing, with one-tap switching back to your system keyboard.

  Note: The app interface is currently in Polish. Speech-to-text supports Polish, English, and automatic language detection.

  BRING YOUR OWN API KEY — NO ACCOUNT, NO MIDDLEMEN
  VoiceBar operates no backend servers and charges no subscription. Recordings go straight from your iPhone to the provider you choose using your own API key:
  • ElevenLabs (Scribe v2, Scribe v3)
  • OpenAI (GPT Transcribe models)
  • Groq (Whisper Large v3 Turbo, Whisper Large v3)
  • Deepgram (Nova-3)
  • Google Gemini (Gemini Transcribe 1, Gemini 3.8 Flash, Gemini 4 Hydrogen)

  LANGUAGES & OPTIONAL AI CLEANUP
  • Dictate in Polish, English, or auto-detect.
  • Optional AI text enhancement (off by default) cleans up punctuation, capitalization, and filler words via OpenAI, Groq, or Google Gemini, falling back to the raw transcript on error.

  DESIGNED FOR FAST DICTATION IN ANY APP
  • Background audio session with configurable idle timeout (1, 5, 15, or 30 minutes) and status visibility on Live Activity and Dynamic Island.
  • Compact or standard bar height, live audio meter, timer, undo last insertion, repeating Backspace, Return, and a one-tap keyboard switcher.
  • Without Full Access, the keyboard provides a basic key bar (Space, Backspace, Return).

  PRIVACY & LOCAL CONTROL
  • API keys are stored exclusively in the iOS Keychain on your device.
  • Separate per-provider sharing consent (off by default, revocable anytime).
  • Local history of the last 50 dictations (excluded from backups) and automatic 24-hour local retention of only the latest failed or interrupted recording for retry.
  • Requires your own API key from a supported provider (API usage is billed directly by your provider).
  ```

### 3.4 Keywords *(max 100 UTF-8 bytes; no company/other app names; no words duplicated from Name/Subtitle; every term > 2 chars)*

- **Polish** *(85 chars / **86 UTF-8 bytes** / 100 bytes limit)*:
  ```text
  dyktuj,mowa,tekst,transkrypcja,głos,mikrofon,notatki,pisanie,polski,nagrywanie,lektor
  ```
- **English (U.S.)** *(89 chars / **89 UTF-8 bytes** / 100 bytes limit)*:
  ```text
  speech,text,transcription,microphone,notes,typing,polish,recording,audio,handsfree,prompt
  ```

### 3.5 What's New in This Version *(unavailable on v1.0.0 in ASC; required starting v1.0.1+, and ready to reuse for TestFlight "What to Test")*

- **Polish** *(239 / 4,000 chars)*:
  ```text
  Pierwsze wydanie VoiceBar: minimalistyczny pasek klawiatury do dyktowania, obsługa 5 dostawców transkrypcji (własny klucz API), opcjonalne ulepszanie tekstu przez AI, sesja w tle z Live Activity oraz lokalna historia ostatnich 50 dyktowań.
  ```
- **English (U.S.)** *(227 / 4,000 chars)*:
  ```text
  Initial release of VoiceBar: minimal dictation keyboard bar, 5 transcription providers with your own API keys, optional AI text cleanup, background audio session with Live Activity, and local history of your last 50 dictations.
  ```

### 3.6 App Review Information — Notes *(English, max 4,000 bytes; draft is 2,726 chars / 2,756 UTF-8 bytes)*

Replace `<PROVIDER_NAME>` (e.g. `Groq` or `OpenAI`) and `<TEMP_REVIEW_API_KEY>` in App Store Connect only — **never commit a real API key to git**.

```text
VoiceBar is a Bring-Your-Own-Key (BYOK) iOS dictation keyboard. There is no user login and no VoiceBar backend; audio goes directly from the device to the transcription provider chosen by the user.

UI LANGUAGE NOTE
The app UI is currently in Polish; speech-to-text supports Polish, English, and auto-detect. English translations of button labels are shown in parentheses below.

TEMPORARY API KEY FOR APP REVIEW
To let you test end-to-end transcription without creating a third-party account, please use this temporary, spend-capped API key (it will be revoked after review):
- Provider: <PROVIDER_NAME>
- API Key: <TEMP_REVIEW_API_KEY>

STEP-BY-STEP TESTING GUIDE
1. Open VoiceBar. On the onboarding screen ("Witaj w VoiceBar"), you may complete steps 1–3 or tap "Pomiń" (Skip) to configure the API key first.
2. Open the "Ustawienia" (Settings) tab:
   - Under "Transkrypcja" (Transcription): set "Dostawca" (Provider) to <PROVIDER_NAME>, and "Język" (Language) to "Angielski" (English) or "Wykrywaj automatycznie" (Auto-detect).
   - Under "Dostawcy i klucze API" (Providers & API keys) → <PROVIDER_NAME>:
     a) Paste the temporary API key into the masked field and tap "Zapisz" (Save).
     b) Toggle ON "Zezwalam na wysyłanie moich nagrań i tekstu do <PROVIDER_NAME>" (Explicit consent — off by default per Guideline 5.1.2(i)).
     c) Optionally tap "Testuj połączenie" (Test connection) to verify ("Połączenie działa").
3. Enable the custom keyboard in iOS Settings → General → Keyboard → Keyboards → Add New Keyboard → VoiceBar.
   - Without "Allow Full Access", switch to VoiceBar in any text field (e.g. Notes or VoiceBar's "Test klawiatury" field) to verify the basic functional bar (Space, repeating Backspace, Return, Globe).
   - Enable "Allow Full Access" in iOS Settings (required only so the keyboard extension can write IPC state/commands to the shared App Group container; the keyboard extension never records audio and makes zero network requests).
4. In VoiceBar → "Dyktowanie" (Dictation), tap "Rozpocznij sesję" (Start session) and allow microphone access. A Live Activity / Dynamic Island shows the active session and idle timeout countdown.
5. Switch to Apple Notes (or use the test field on the Dictation tab), select the VoiceBar keyboard, tap the microphone button to dictate a sentence, tap Stop to transcribe and insert text, and test Undo ("Cofnij") and "Klawiatura" (switch back to system keyboard).
6. Background audio justification (Guideline 2.5.4): UIBackgroundModes=audio keeps the dictation session alive while the user dictates from the keyboard extension in other apps, with a visible Live Activity / Dynamic Island and automatic idle shutdown (configurable 1–30 min, default 5 min).
```

### 3.7 App Privacy Answers (App Store Connect → App Privacy)

**Recommended selection** *(transparent, matches Guideline 5.1.1 / 5.1.2 and providers such as ElevenLabs with default server-side logging)*:

1. *"Do you or your third-party partners collect data from this app?"* → **Yes, we collect data from this app**
2. Select **Data Types**:
   - **User Content → Audio Data** *(voice recordings sent directly to the user-selected transcription provider)*
   - **User Content → Other User Content** *(transcript text sent to the user-selected AI provider only if the user turns on optional AI Text Enhancement)*
   - All other data types (Contact Info, Health & Fitness, Financial Info, Location, Sensitive Info, Contacts, Browsing/Search History, Identifiers, Purchases, Usage Data, Diagnostics, Surroundings, Body, Other Data): **Unchecked**
3. For **Audio Data** and **Other User Content**, answer identically:
   - Purpose: **App Functionality** only (all other purposes unchecked)
   - Linked to the user's identity? → **No**
   - Used for tracking purposes? → **No**
4. Click **Publish** in the top-right corner.
5. **Code sync:** Update `App/Resources/PrivacyInfo.xcprivacy` `NSPrivacyCollectedDataTypes` to match (`NSPrivacyCollectedDataTypeAudioData` and `NSPrivacyCollectedDataTypeOtherUserContent`, `Linked = false`, `Tracking = false`, purpose `NSPrivacyCollectedDataTypePurposeAppFunctionality`). Keep `Keyboard/Sources/PrivacyInfo.xcprivacy` `NSPrivacyCollectedDataTypes` empty.

> **Alternative if owner chooses "No, we do not collect data from this app":** Defensible only on the strict BYOK argument that VoiceBar has no backend and bundles zero third-party SDKs, and that user-configured API providers are external services chosen directly by the user. Carries higher risk of an App Review pushback because voice audio is sent off-device to hard-coded vendor endpoints as the app's primary feature.

### 3.8 Age Rating Questionnaire Answers (App Store Connect → App Information → Age Ratings)

| Section | Item | Answer |
| --- | --- | --- |
| **In-App Controls** | Parental Controls | No |
| **In-App Controls** | Age Assurance | No |
| **Capabilities** | Unrestricted Web Access | No *(external links open Safari, no embedded browser)* |
| **Capabilities** | User-Generated Content | No |
| **Capabilities** | Social Media | No |
| **Capabilities** | Social Media Disabled for Users Under 13 | No |
| **Capabilities** | Messaging and Chat | No |
| **Capabilities** | **Shared Location** *(new 2026-11-16 / deadline 2027-01-12)* | **No** |
| **Capabilities** | Advertising | No |
| **Mature Themes** | Profanity or Crude Humor | None |
| **Mature Themes** | Horror/Fear Themes | None |
| **Mature Themes** | Alcohol, Tobacco, or Drug Use or References | None |
| **Mature Themes** | **Dating and Relationships** *(new 2026-11-16 / deadline 2027-01-12)* | **No** |
| **Medical or Wellness** | Medical or Treatment Information | None |
| **Medical or Wellness** | Health or Wellness Topics | None |
| **Sexuality or Nudity** | Mature or Suggestive Themes | None |
| **Sexuality or Nudity** | Sexual Content or Nudity | None |
| **Sexuality or Nudity** | Graphic Sexual Content and Nudity | None |
| **Violence** | Cartoon or Fantasy Violence | None |
| **Violence** | Realistic Violence | None |
| **Violence** | Prolonged Graphic or Sadistic Realistic Violence | None |
| **Violence** | Guns or Other Weapons | None |
| **Chance-Based Activities** | Gambling | No |
| **Chance-Based Activities** | Simulated Gambling | None |
| **Chance-Based Activities** | Contests | None |
| **Chance-Based Activities** | Loot Boxes | No |
| **Age Categories and Override** | Made for Kids / Override to Higher Age Rating | **Not Applicable** |
| **Result** | Calculated rating | **4+** global (**AL** Brazil, **All** Korea, **00+** Vietnam) |

---

## 4. Draft Privacy Policy Text (Polish & English)

Publish at `<PRIVACY_POLICY_URL>` after filling in the placeholders (`<DATA_CONTROLLER_NAME>`, `<LEGAL_ADDRESS>`, `<CONTACT_EMAIL>`, `<EFFECTIVE_DATE>`), then link the same URL in both App Store Connect and `SettingsView.swift`.

### 4.1 Polityka Prywatności — VoiceBar (PL)

```markdown
# Polityka Prywatności aplikacji VoiceBar

Data wejścia w życie: <EFFECTIVE_DATE>

Administratorem aplikacji VoiceBar jest <DATA_CONTROLLER_NAME>, <LEGAL_ADDRESS>, kontakt: <CONTACT_EMAIL> („my”).

## 1. Brak własnego serwera i brak konta użytkownika
VoiceBar jest lokalną aplikacją iOS typu „Bring Your Own Key” (BYOK). Nie prowadzimy własnego backendu, nie wymagamy zakładania konta, nie wyświetlamy reklam i nie korzystamy z zewnętrznych pakietów analitycznych ani narzędzi śledzących (tracking). Nie zbieramy, nie otrzymujemy ani nie przechowujemy Twoich nagrań głosu, transkrypcji ani kluczy API na naszych serwerach.

## 2. Jakie dane przetwarza aplikacja i w jaki sposób
- **Nagrania głosu (Audio Data):** Gdy rozpoczniesz dyktowanie, aplikacja VoiceBar nagrywa dźwięk z mikrofonu (16 kHz mono WAV) w pamięci urządzenia; po zakończeniu nagrywania zapisuje je tymczasowo w lokalnym katalogu wykluczonym z kopii zapasowych (z ochroną plików iOS) jeszcze przed wysłaniem żądania — aby awaria lub zamknięcie aplikacji podczas wysyłania nie spowodowały utraty nagrania — i wysyła je bezpośrednio z Twojego iPhone'a po szyfrowanym połączeniu HTTPS do wybranego przez Ciebie dostawcy transkrypcji, przy użyciu Twojego własnego klucza API. Po udanej transkrypcji lub anulowaniu plik jest natychmiast usuwany. W trakcie sesji dyktowania mikrofon pozostaje włączony także między dyktowaniami, aż do zakończenia sesji lub upływu limitu bezczynności; dźwięk spoza dyktowania jest od razu odrzucany, nie jest zapisywany ani wysyłany. Rozszerzenie klawiatury VoiceBar nigdy nie uzyskuje dostępu do mikrofonu ani do sieci.
- **Tekst transkrypcji (opcjonalne ulepszanie AI):** Jeśli dobrowolnie włączysz funkcję „Ulepszanie tekstu przez AI” (domyślnie wyłączoną), rozpoznany tekst jest wysyłany bezpośrednio z urządzenia do wybranego przez Ciebie dostawcy AI w celu korekty interpunkcji i usunięcia wypełniaczy.
- **Klucze API:** Wpisane klucze API są przechowywane wyłącznie lokalnie w pęku kluczy iOS (Keychain, z ochroną tylko na tym urządzeniu) i nigdy nie są zapisywane w plikach App Group, UserDefaults ani logach. Podczas użycia przycisku „Testuj połączenie” aplikacja wysyła do wybranego dostawcy wyłącznie klucz API.
- **Ustawienia i historia dyktowań:** Ustawienia aplikacji są zapisywane lokalnie w współdzielonym obszarze App Group. Historia ostatnich maksymalnie 50 dyktowań (tekst, znacznik czasu, wybrany dostawca, model i język) jest zapisywana wyłącznie lokalnie na urządzeniu w katalogu wykluczonym z kopii zapasowych.

## 3. Udostępnianie danych zewnętrznym dostawcom i zgoda
Nagrania głosu oraz tekst są wysyłane do zewnętrznego dostawcy **wyłącznie po udzieleniu wyraźnej, osobnej zgody dla danego dostawcy** w Ustawieniach aplikacji (zgoda jest domyślnie wyłączona). Obsługiwani dostawcy i ich polityki prywatności:
- ElevenLabs: https://elevenlabs.io/privacy-policy
- OpenAI: https://openai.com/policies/privacy-policy/
- Groq: https://groq.com/privacy-policy
- Deepgram: https://deepgram.com/privacy
- Google Gemini: https://policies.google.com/privacy

Wybrany dostawca przetwarza przesłane dane jako odrębny podmiot na podstawie umowy powiązanej z Twoim kluczem API oraz swojej polityki prywatności, w tym w zakresie retencji i ochrony danych. Zanim włączysz zgodę dla danego dostawcy, zapoznaj się z jego zasadami prywatności i ustawieniami retencji.

## 4. Dostęp pełny klawiatury (Full Access)
Klawiatura VoiceBar prosi o „Pełny dostęp” wyłącznie po to, aby wymieniać komunikaty sterujące i wyniki dyktowania z główną aplikacją VoiceBar poprzez lokalny kontener App Group na tym samym urządzeniu. Rozszerzenie klawiatury nie łączy się z internetem i nie przesyła wpisywanych znaków na żadne serwery.

## 5. Przechowywanie i usuwanie danych oraz wycofanie zgody
- **Udane i anulowane nagrania audio:** zapisywane tymczasowo przed wysłaniem żądania i usuwane natychmiast po zakończeniu transkrypcji lub anulowaniu.
- **Nieudane, przerwane lub niezakończone nagranie:** wyłącznie ostatnie takie nagranie pozostaje lokalnie na urządzeniu (katalog wykluczony z kopii zapasowych, ochrona plików iOS) i można je ponowić w zakładce Historia przez 24 godziny. Plik jest automatycznie usuwany po udanym ponowieniu, ręcznym usunięciu w zakładce Historia, zastąpieniu nowszym nieudanym nagraniem lub przy pierwszym użyciu aplikacji po upływie 24 godzin.
- **Usuwanie historii i kluczy:** pojedyncze wpisy lub całą Historię usuniesz w zakładce Historia; klucz API usuniesz w Ustawieniach, zapisując puste pole; odinstalowanie aplikacji usuwa historię, ustawienia i zachowane nagranie, ale iOS może pozostawić klucze API w pęku kluczy, dlatego przed odinstalowaniem usuń je w Ustawieniach.
- **Wycofanie zgody:** zgodę dla dowolnego dostawcy możesz wycofać w każdej chwili przełącznikiem w Ustawieniach (natychmiast blokuje dalsze wysyłanie nagrań i tekstu do tego dostawcy), a dostęp do mikrofonu lub Pełny dostęp klawiatury — w Ustawieniach systemu iOS. W sprawach danych przetworzonych już przez wybranego dostawcę API realizuj prawa bezpośrednio u tego dostawcy.

## 6. Kontakt
W sprawach dotyczących prywatności skontaktuj się z nami pod adresem: <CONTACT_EMAIL>.
```

### 4.2 Privacy Policy — VoiceBar (EN)

```markdown
# VoiceBar Privacy Policy

Effective date: <EFFECTIVE_DATE>

VoiceBar is provided by <DATA_CONTROLLER_NAME>, <LEGAL_ADDRESS>, contact: <CONTACT_EMAIL> ("we", "us").

## 1. No Developer Backend & No User Account
VoiceBar is a local Bring-Your-Own-Key (BYOK) iOS app. We operate no backend servers, require no user account, display no ads, and integrate no third-party analytics or tracking SDKs. We do not collect, receive, or store your voice recordings, transcripts, or API keys on our servers.

## 2. Data Processed by the App
- **Voice recordings (Audio Data):** When you dictate, the VoiceBar host app captures audio from your microphone (16 kHz mono WAV) in device memory; once recording stops, it temporarily writes the finished take to a local, backup-excluded, iOS-file-protected cache before sending the request—so a crash or OS termination during upload does not lose it—and sends it directly from your iPhone over HTTPS to the transcription provider you select, using your own API key. The temporary file is deleted immediately when transcription succeeds or is cancelled. During a dictation session the microphone stays on between dictations, until the session ends or the idle timeout passes; audio outside a dictation is discarded at once and is neither stored nor sent. The VoiceBar keyboard extension never accesses the microphone and never makes network requests.
- **Transcript text (optional AI enhancement):** If you turn on optional AI Text Enhancement (off by default), the recognized text is sent directly from your device to your chosen AI provider to fix punctuation and remove filler words.
- **API keys:** API keys are stored solely on your device in the iOS Keychain (device-only accessibility) and are never written to App Group files, UserDefaults, or logs. Tapping "Test connection" sends only your API key to the selected provider.
- **Settings and local history:** App preferences are stored locally in the shared App Group container. A local history of up to the last 50 dictations (text, timestamp, provider, model, and language) is stored on your device only, excluded from device backups.

## 3. Sharing with Third-Party Providers & Explicit Consent
Audio recordings and text are transmitted to a third-party provider **only after you enable explicit per-provider consent** in Settings (off by default). Supported providers and their privacy policies:
- ElevenLabs: https://elevenlabs.io/privacy-policy
- OpenAI: https://openai.com/policies/privacy-policy/
- Groq: https://groq.com/privacy-policy
- Deepgram: https://deepgram.com/privacy
- Google Gemini: https://policies.google.com/privacy

Each provider processes your requests directly under the terms, data-protection standards, and retention settings associated with your own API account and their privacy policy. Please review your chosen provider's privacy policy and retention settings before enabling consent.

## 4. Custom Keyboard Full Access
VoiceBar Keyboard requests "Allow Full Access" solely to exchange local dictation commands and results with the VoiceBar host app through the on-device App Group container. The keyboard extension never connects to the internet and never transmits keystrokes to any server.

## 5. Data Retention, Deletion, and Revoking Consent
- **Successful and cancelled audio recordings:** cached temporarily on-device before sending and deleted immediately when transcription succeeds or is cancelled.
- **Failed, interrupted, or crashed recordings:** only the single most recent such recording remains locally on-device (excluded from backups, iOS file protection enabled) and can be retried in History for 24 hours. It is deleted automatically upon a successful retry, manual deletion in History, replacement by a newer failed take, or the first time the app is used after 24 hours.
- **Deleting local data:** delete individual items or clear all entries in the History tab; remove any API key in Settings by saving an empty field; uninstalling VoiceBar removes the history, settings, and any kept recording, but iOS may leave API keys in the Keychain, so remove them in Settings before uninstalling.
- **Revoking consent:** turn off consent for any provider at any time in Settings to immediately stop sending audio and text to that provider, or revoke Microphone / Full Access in iOS Settings. To request deletion of data already processed by your chosen API provider, contact that provider directly.

## 6. Contact
For privacy questions, contact us at <CONTACT_EMAIL>.
```
