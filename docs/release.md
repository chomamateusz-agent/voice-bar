# Release and signing

## Roles

| host | does | needs |
| --- | --- | --- |
| `mac-mini-m6` | development, `make test`, Simulator UI verification, unsigned archive check | Xcode 27.2, XcodeGen; no certificate, no App Store Connect key |
| `mac-pro-m1` | signed archive, export and TestFlight upload | Apple Distribution cert (team `7YZRN7B3UC`) and the App Store Connect API key, both already on the host |

Secrets (private keys, `.p12`, `.p8`, keychain passwords, tokens) never travel through git, T3
messages or chat. M6 never receives them in v1.

## TestFlight from mac-pro-m1

`make testflight` sources `~/.appstoreconnect/asc.env` (API key id, issuer id, key path, team
id) on the release host and signs with the agent identity shared by the fleet apps on M1
(Inbox Swipe, T3 Code): an Apple Distribution certificate created through the API, kept in
`~/Library/Keychains/agent-signing.keychain-db`, with one App Store profile per bundle recorded in
`~/.appstoreconnect/agent-signing.json`. Xcode automatic signing with the API key alone fails on
this host ("Authentication failed"), and no Apple ID is signed into Xcode.

The archive is signed manually per target (`VB_APP_PROFILE`, `VB_KEYBOARD_PROFILE`,
`VB_WIDGETS_PROFILE`), exported with the same profiles, checked (app and both extensions signed
into the App Group) and uploaded with `altool`. The agent keychain joins the keychain search list
only for the run. `make archive-check` does the same without the upload.
`scripts/appstore-upload.sh` refuses while the identity is a placeholder, when `--confirm`
differs from `VB_APP_BUNDLE_ID`, when `TEAM_ID` differs from `VB_TEAM_ID`, when a profile is
missing from the agent state, or when the API key is readable by other users or sits in a served
folder or the repository.

App IDs (registered through the API on 2026-12-16, App Groups capability on):

| bundle ID | App Store Connect `bundleIds` id |
| --- | --- |
| `pl.coderoad.voicebar` | `48844684CC` |
| `pl.coderoad.voicebar.keyboard` | `Y5D7RZ846Q` |
| `pl.coderoad.voicebar.widgets` | `CRHD88S75J` |

First upload:

1. The owner confirmed the bundle ID (2026-12-16); `IDENTITY_IS_PLACEHOLDER = NO`.
2. The owner creates the App Group `group.pl.coderoad.voicebar` in the Apple Developer portal and
   assigns it to the three App IDs (the API cannot create or assign App Groups), and creates the
   app record in App Store Connect (the API cannot create app records).
3. Profiles, once per bundle, after step 2 (a profile snapshots the App Group assignment):

   ```sh
   bun ~/repositories/inbox-swipe/ios/InboxSwipe/scripts/agent-signing.ts pl.coderoad.voicebar 48844684CC "VoiceBar App Store (agent)"
   bun ~/repositories/inbox-swipe/ios/InboxSwipe/scripts/agent-signing.ts pl.coderoad.voicebar.keyboard Y5D7RZ846Q "VoiceBar Keyboard App Store (agent)"
   bun ~/repositories/inbox-swipe/ios/InboxSwipe/scripts/agent-signing.ts pl.coderoad.voicebar.widgets CRHD88S75J "VoiceBar Widgets App Store (agent)"
   ```

4. `make archive-check`, then `make testflight` on M1.

Every later upload: `make bump`, merge, then `make testflight`.

## Optional: signing on mac-mini-m6 later

Not needed for v1. If wanted, the owner runs a one-time procedure on M6 at the keyboard or over
Screen Sharing: create a dedicated build keychain there, generate a new Distribution CSR on M6
(the private key is born on M6 and never leaves it), issue the certificate in the Apple Developer
portal, and place a separate App Store Connect API key (`.p8`, chmod 600) under
`~/.appstoreconnect/private_keys/` on M6. Nothing is copied from M1.
