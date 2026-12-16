# Release and signing

## Roles

| host | does | needs |
| --- | --- | --- |
| `mac-mini-m6` | development, `make test`, Simulator UI verification, unsigned archive check | Xcode 27.2, XcodeGen; no certificate, no App Store Connect key |
| `mac-pro-m1` | signed archive, export and TestFlight upload | Apple Distribution cert (team `7YZRN7B3UC`) and the App Store Connect API key, both already on the host |

Secrets (private keys, `.p12`, `.p8`, keychain passwords, tokens) never travel through git, T3
messages or chat. M6 never receives them in v1.

## TestFlight from mac-pro-m1

Same pattern as the other fleet apps: `make testflight` sources `~/.appstoreconnect/asc.env`
(API key id, issuer id, key path, team id) on the release host, archives with automatic signing
through the API key (`-allowProvisioningUpdates -authenticationKey*`), checks that the app and
both extensions in the exported IPA are signed into the App Group, and uploads with `altool`.
`make archive-check` does the same without the upload. `scripts/appstore-upload.sh` refuses
while the identity is a placeholder, when `--confirm` differs from `VB_APP_BUNDLE_ID`, when
`TEAM_ID` differs from `VB_TEAM_ID`, or when the API key is readable by other users or sits in a
served folder or the repository.

First upload:

1. The owner confirms the bundle ID (the app record fixes it for good); then
   `IDENTITY_IS_PLACEHOLDER = NO` in `Config/Identity.xcconfig`.
2. `make archive-check` on M1: automatic signing registers the App IDs for the app, keyboard and
   widgets with the App Group and Keychain sharing capabilities, and the IPA is verified.
3. The owner creates the app record once in App Store Connect (Apps → New App, iOS, bundle ID
   `pl.coderoad.voicebar`); the API cannot create app records.
4. `make testflight` on M1.

Every later upload: `make bump`, merge, then `make testflight`.

## Optional: signing on mac-mini-m6 later

Not needed for v1. If wanted, the owner runs a one-time procedure on M6 at the keyboard or over
Screen Sharing: create a dedicated build keychain there, generate a new Distribution CSR on M6
(the private key is born on M6 and never leaves it), issue the certificate in the Apple Developer
portal, and place a separate App Store Connect API key (`.p8`, chmod 600) under
`~/.appstoreconnect/private_keys/` on M6. Nothing is copied from M1.
