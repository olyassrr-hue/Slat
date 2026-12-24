# Stardust Clash

A native iOS 3D arena brawler in the spirit of JoJo's Bizarre Adventure: portrait 9:16, cel-shaded
fighters, Stand on/off, parry clashes, Time Stop, a 3-unit squad swap and hold-to-barrage ORA
combat.

The game is **100% native**: SwiftUI for the HUD, SceneKit + Metal for the 3D scene. There is no
WKWebView, Capacitor, Cordova or web canvas anywhere in the project.

## Repository layout

| Path | Contents |
| --- | --- |
| `src/App/` | SwiftUI app entry (`StardustClashApp.swift`). |
| `src/Game/` | Game logic: combat rules and squad roster (`CombatRules.swift`), Stand on/off, parry gate and Time Stop state (`StandState.swift`), the fight loop, boss AI, combo/SP and squad swap (`GameController.swift`), SceneKit scene, procedural fighters, cel materials and 3D manga decals (`Battlefield.swift`), renderer host (`GameRootView.swift`). |
| `src/HUD/` | Native HUD: Dynamic Island safe-area layout, HP/SP/STAND toggle, boss bar and telegraph, combo counter, joystick, 3-unit squad swap, ORA / TIME STOP / ULTIMATE buttons, manga SFX callouts (`HUDView.swift`, `HUDControls.swift`). |
| `assets/` | Cel shader and Time Stop shader modifiers (`shaders/*.metal`), placeholder figure blueprints (`characters/placeholder_rigs.json`), manga SFX decals (`sfx/`). See `assets/README.md`. |
| `ios/` | Checked-in Xcode project (`StardustClash.xcodeproj`), `Info.plist` (portrait lock, Metal requirement), entitlements. |
| `.github/workflows/build-ipa.yml` | CI that archives the app for `iphoneos` and publishes an `.ipa` artifact. |

## Gameplay controls

- **Joystick (bottom-left):** move the active unit.
- **Squad icons (above the joystick):** swap between the 3 units (Jotaro / Polnareff / Kakyoin).
  Each unit has its own HP. A unit at 0 HP swaps out; all three down is a defeat.
- **ORA (bottom-right, hold):** dash to the boss and rain punches. Builds SP while the Stand is ON.
- **STAND (top):** toggles the Stand and its ghost aura. Stand ON gives +40% damage, enables parry
  and SP gain. Stand OFF gives +25% move speed and -20% damage taken.
- **Parry / clash:** during a boss wind-up (red warning bar), the STAND button turns into
  **PARRY NOW**. Tap it in the last 0.42 s to trigger **CLASH!!** The boss is staggered for 1.9 s,
  you gain SP and the combo keeps going.
- **TIME STOP (bottom-right):** costs 60 SP, freezes the boss and combo timer for 4.2 s. Frozen
  targets take +60% damage. 7 s cooldown after it ends.
- **ULTIMATE (bottom-right):** costs a full 100 SP bar. Each unit has its own finisher; Jotaro's
  freezes time as well.

## Build the IPA with GitHub Actions

Push to `main` or run **Actions → Build iOS IPA → Run workflow**. The workflow:

1. Runs on `macos-15`, selects Xcode explicitly (`vars.XCODE_VERSION`, default `16.4`) and caches
   `build/DerivedData`.
2. Decides the signing mode from the repository secrets.
3. Runs `xcodebuild archive` with `-sdk iphoneos`, `ARCHS=arm64`, `ONLY_ACTIVE_ARCH=NO`,
   `ENABLE_BITCODE=NO`, `-destination 'generic/platform=iOS'`.
4. **Signed mode** (all signing secrets present): imports the `.p12` and `.mobileprovision` into a
   temporary keychain, then runs `xcodebuild -exportArchive -exportOptionsPlist ios/ExportOptions.plist`
   and uploads `dist/StardustClash-signed.ipa`.
5. **Unsigned fallback** (any signing secret missing): builds the `.app`, copies it into
   `Payload/` and zips it into `dist/StardustClash-unsigned.ipa`. This still validates compilation
   and packaging end to end.
6. Verifies the IPA has `Payload/*.app/Info.plist` and an `arm64` Mach-O executable, then uploads
   the `.ipa` with `actions/upload-artifact` (artifact name `StardustClash-ipa`). Build logs are
   uploaded as `StardustClash-build-logs` when a step fails.

`workflow_dispatch` also accepts `export_method` (`release-testing` for ad-hoc, `app-store-connect`,
`enterprise`, `debugging`).

### Required GitHub Secrets (signed mode)

Add these under **Settings → Secrets and variables → Actions → Secrets**:

| Secret | Value |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | Base64 of the signing certificate exported as `.p12` (Apple Distribution for ad-hoc/App Store). macOS: `base64 -i Cert.p12 \| pbcopy`. |
| `P12_PASSWORD` | Password set when exporting the `.p12`. |
| `PROVISIONING_PROFILE_BASE64` | Base64 of the `.mobileprovision` that matches the bundle id and certificate (`base64 -i Profile.mobileprovision \| pbcopy`). |
| `TEAM_ID` | 10-character Apple Developer Team ID. |
| `BUNDLE_ID` | App bundle identifier. It must match the App ID in the provisioning profile, e.g. `com.yourname.stardustclash`. |

Optionally set repository **Variables** `BUNDLE_ID` (used when the secret is absent) and
`XCODE_VERSION` to pin a different Xcode on the runner. With no secrets at all the workflow runs in
unsigned mode and still produces `StardustClash-unsigned.ipa`.

Never commit certificates, `.p12` files, `.mobileprovision` files or passwords. `.gitignore`
already blocks them, and the workflow deletes its temporary keychain at the end.

### Verify an IPA by hand

```bash
# 1. List the archive: you must see Payload/<App>.app/Info.plist and the Mach-O executable
unzip -l StardustClash-unsigned.ipa | grep -E 'Payload/[^/]+\.app/(Info\.plist|StardustClash)$'

# 2. Extract and check the Info.plist
unzip -q StardustClash-unsigned.ipa -d /tmp/ipa-check
plutil -p /tmp/ipa-check/Payload/StardustClash.app/Info.plist | grep -E 'CFBundleIdentifier|UISupportedInterfaceOrientations|UIRequiredDeviceCapabilities'
#    UISupportedInterfaceOrientations must contain only UIInterfaceOrientationPortrait
#    UIRequiredDeviceCapabilities must contain arm64 and metal

# 3. Confirm the binary is Mach-O arm64
file /tmp/ipa-check/Payload/StardustClash.app/StardustClash      # Mach-O ... arm64
lipo -archs /tmp/ipa-check/Payload/StardustClash.app/StardustClash   # arm64

# 4. Signed IPA only: verify the code signature
codesign --verify --deep --strict --verbose=2 /tmp/ipa-check/Payload/StardustClash.app
```

## Install on a real device (manual steps)

The unsigned `.ipa` is a CI validation artifact. iOS will not install it as-is. To run the game on
an iPhone you need one of these:

1. **Ad-hoc signed IPA (recommended for testers):** register each device UDID in the Apple Developer
   portal, create an **Ad Hoc** provisioning profile for the bundle id, then add all five secrets
   above and run the workflow with `export_method = release-testing`. Download
   `StardustClash-ipa` from the run, unzip it and install the `.ipa` with Apple Configurator,
   Xcode (**Devices and Simulators → +**), or a service such as AltStore / Sideloadly. The iPhone
   must trust the developer certificate in **Settings → General → VPN & Device Management**.
2. **TestFlight / App Store:** use an App Store distribution profile and certificate with
   `export_method = app-store-connect`, then upload the exported IPA with Xcode Organizer or
   Transporter.
3. **Free personal team (no paid account):** open `ios/StardustClash.xcodeproj` in Xcode on a Mac,
   select your personal team under **Signing & Capabilities**, connect the iPhone and press Run.
   Xcode signs and installs the app directly.
4. **Unsigned artifact:** re-sign it yourself with `codesign` + a valid embedded provisioning
   profile, or use it only to inspect the bundle. It will not launch on a stock device.
