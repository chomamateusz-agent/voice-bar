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
through the API key (`-allowProvisioningUpdates -authenticationKey*`) and uploads.

Before the first upload:

1. The owner confirms the bundle ID (the first upload fixes it for good); then
   `IDENTITY_IS_PLACEHOLDER = NO` in `Config/Identity.xcconfig`.
2. The App Store Connect app record exists for `pl.coderoad.voicebar` (App IDs for the app,
   keyboard and widgets extensions with the App Group and Keychain sharing capabilities are
   created by automatic signing; the app record is created once in App Store Connect).
3. `make bump` raises the build number.

## Optional: signing on mac-mini-m6 later

Not needed for v1. If wanted, the owner runs a one-time procedure on M6 at the keyboard or over
Screen Sharing: create a dedicated build keychain there, generate a new Distribution CSR on M6
(the private key is born on M6 and never leaves it), issue the certificate in the Apple Developer
portal, and place a separate App Store Connect API key (`.p8`, chmod 600) under
`~/.appstoreconnect/private_keys/` on M6. Nothing is copied from M1.
