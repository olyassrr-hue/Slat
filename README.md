# JOJO: BIZARRE DESTINY

A native iOS 3D arena brawler and tactical action RPG inspired by JoJo's Bizarre Adventure.
Portrait 9:16, SwiftUI HUD, SceneKit + Metal 3D scene. There is no WKWebView, Capacitor, Cordova,
React Native or web canvas anywhere in the project.

> Fan-made tribute. All characters and names belong to their original creators.

## What is in the game

### Combat
- **Real-time 3D Stand combat:** free 3D movement on the arena floor, automatic lock-on facing the
  boss, dodge dash with brief invulnerability, perfect parry with counter attack, impact hit-stop
  and camera shake.
- **STAND ON / STAND OFF:** Stand ON has +40% damage, the ghost Stand aura, Stand Rush and SP gain.
  Stand OFF is User Mode: +25% move speed, -20% damage taken and the ORA button becomes a Ripple
  palm strike with extra Ripple damage from the Stand Disk tree.
- **ORA barrage:** hold ORA in Stand Mode to dash in and rain punches; tap in User Mode for Ripple.
- **Clash QTE:** when the boss winds up and the player mashes / parries or a rush collides, a
  split-screen "オラオラオラ! vs MUDA MUDA MUDA!" QTE starts. Tap anywhere (or mash ORA) to pull
  the tug-of-war bar; win for bonus damage, stagger and SP, lose and take damage.
- **Perfect parry:** tap STAND or CLASH in the last 0.42 s of a boss wind-up while in range and in
  Stand Mode for a CLASH!! counter: stagger, SP, hit-stop and shockwave.
- **Time Stop:** 60 SP. Freezes the boss, combo timer and status effects, switches the scene to an
  inverted/negative hue and blue grade, and queues every punch; queued damage lands when time
  resumes. 7 s cooldown.
- **Ultimate:** 100 SP finisher per unit with a cinematic camera, damage ticks, a full-screen
  title card and a Stand Synergy assist from the next living teammate. Jotaro's Ultimate freezes
  time.
- **Tag team:** 7 playable masters, pick any 3. Tap a portrait or SWAP for a Tag Assist: the
  incoming unit strikes, applies its status and takes over. Each unit has its own HP; all three
  down is a defeat.
- **Status effects:** Purple Haze POISON, Magician's Red BURN, Hierophant Green EMERALD, Echoes
  WEIGHT (slows boss movement and recovery), Crazy Diamond RESTORATION (heals the squad).
- **Boss phases:** 3 layered armor bars, phase changes at 2/3 and 1/3 HP, wind-up telegraphs and
  rush-clash triggers.

### Camera and visuals
- Cel shader with ramp quantization, ink hatching, rim light and fresnel outline; Time Stop shader
  with negative/inverted grade.
- 3D manga decals in the arena (ゴゴゴゴ, オラオラオラ!, MUDA MUDA, CLASH!!, TIME STOP) plus HUD
  callouts, hatching overlay, hurt vignette and impact flash.
- Dynamic over-the-shoulder camera: zoom-in drama during Time Stop, Ultimate and rush clashes,
  shake on impacts and crates that shatter on heavy hits.

### HUD (9:16 iPhone)
- Top left: player name, LV, HP bar, SP bar, STAND ON/OFF switch (turns into PARRY NOW).
- Top right: combo counter with ORA cry, quest tracker, pause button, ping, FPS indicator,
  gamepad badge.
- Center top: boss name, layered armor pips, phase, 3-zone HP bar, status chips and wind-up
  telegraph bar.
- Lower center: dialogue subtitle box.
- Bottom left: star-motif 3D virtual joystick, 3 squad portraits with HP rings and swap state.
- Bottom center: DODGE, STAND, SWAP.
- Bottom right: ORA button, STAND RUSH, TIME STOP with timer/cooldown, HEAVY CLASH and the glowing
  ULTIMATE button.

### Modes and metagame
- **Story campaign:** Parts 1-6 (England, Rome, Cairo, Morioh, Naples, Cape Canaveral), 6 stages
  with intro / mid / outro dialogue and per-part bosses.
- **Bizarre Boss Raid:** "DIO — HEAVEN ASCENDED" in The Singularity.
- **Duels of Fate:** arena duel against an AI rival master (offline; there is no online server).
- **Tower of Trials:** endless floors (Dio's Mansion, Cape Canaveral, ...), each win climbs.
- **Anomaly Dungeon:** roguelite-style floors with rotating rogue Stand bosses.
- **Stand Disk:** 6-node skill tree (ORA Power, Spirit Flow, Vitality, Time Mastery, Clash Sense,
  Ripple Training) bought with Disk Points earned from wins.
- **Team Select, Settings:** sensitivity slider, haptics toggle, FPS counter toggle, gamepad
  status and control reference. Profile (level, XP, disk points, clears, floors, team, settings)
  is saved to UserDefaults.

### Performance and input
- SCNView targets 120 fps on ProMotion displays and 60 fps otherwise; 4x MSAA.
- Core Haptics feedback on hits, parries, clashes and victories.
- MFi / Xbox / PS gamepad support through GameController: stick move, A ORA, B dodge, X Stand
  toggle, Y Stand Rush, LB Time Stop, RT Ultimate, Menu pause.

## Honest limits
- Characters, Stands and stages are built from procedural SceneKit geometry (capsules, cones,
  spheres) and placeholder palettes; there are no imported 3D models, textures or animations.
- Story "cutscenes" are animated camera moves in the arena plus dialogue subtitle lines, not
  fully directed cinematics.
- PvP "Duels of Fate" is an offline AI duel. The ping label is a display estimate.
- Stages are not fully destructible: breakable crates and stage retints are implemented.
- The project has not been compiled in this environment (no Xcode on Linux). Syntax, project
  structure, workflow YAML, plists and JSON were validated with scripts.

## Repository layout

| Path | Contents |
| --- | --- |
| `src/App/` | SwiftUI app entry (`StardustClashApp.swift`). |
| `src/Game/` | `CombatRules.swift` (roster, traits, rules, callouts), `StandState.swift` (Stand, parry gate, Time Stop, clash, status), `Progression.swift` (screens, modes, stages, Stand Disk, profile, settings), `InputSystem.swift` (haptics, gamepad), `GameController.swift` (fight loop, boss AI, systems), `Battlefield.swift` (SceneKit scene, procedural fighters, cel materials, stage themes, decals, breakables), `GameRootView.swift` (renderer host and screen routing). |
| `src/HUD/` | `HUDView.swift`, `HUDControls.swift` (battle HUD, clash QTE overlay, result overlay, pause overlay). |
| `src/Menu/` | `MenuViews.swift` (main menu, story select, modes, team select, Stand Disk, settings). |
| `assets/` | Cel and Time Stop shader modifiers, placeholder rigs JSON, manga SFX decal catalog and SVGs. |
| `ios/` | Checked-in Xcode project (`StardustClash.xcodeproj`), `Info.plist` (portrait lock, Metal requirement), entitlements. |
| `.github/workflows/build-ipa.yml` | CI that archives the app for `iphoneos` and publishes an `.ipa` artifact. |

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
   `Payload/` and zips it into `dist/StardustClash-unsigned.ipa`.
6. Verifies the IPA has `Payload/*.app/Info.plist` and an `arm64` Mach-O executable, then uploads
   the `.ipa` with `actions/upload-artifact` (artifact name `StardustClash-ipa`). Build logs are
   uploaded as `StardustClash-build-logs` when a step fails.

`workflow_dispatch` also accepts `export_method` (`release-testing` for ad-hoc, `app-store-connect`,
`enterprise`, `debugging`).

### Required GitHub Secrets (signed mode)

| Secret | Value |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | Base64 of the signing certificate exported as `.p12` (Apple Distribution for ad-hoc/App Store). macOS: `base64 -i Cert.p12 \| pbcopy`. |
| `P12_PASSWORD` | Password set when exporting the `.p12`. |
| `PROVISIONING_PROFILE_BASE64` | Base64 of the `.mobileprovision` that matches the bundle id and certificate (`base64 -i Profile.mobileprovision \| pbcopy`). |
| `TEAM_ID` | 10-character Apple Developer Team ID. |
| `BUNDLE_ID` | App bundle identifier. It must match the App ID in the provisioning profile. |

Optionally set repository **Variables** `BUNDLE_ID` (used when the secret is absent) and
`XCODE_VERSION` to pin a different Xcode on the runner. With no secrets at all the workflow runs in
unsigned mode and still produces `StardustClash-unsigned.ipa`.

Never commit certificates, `.p12` files, `.mobileprovision` files or passwords. `.gitignore`
already blocks them, and the workflow deletes its temporary keychain at the end.

### Install on a real device

The unsigned `.ipa` is a CI validation artifact; iOS will not install it as-is. To run on an
iPhone: add the five secrets above (Ad Hoc profile, `export_method = release-testing`) and sideload
the signed IPA with Apple Configurator, Xcode or AltStore/Sideloadly; or open
`ios/StardustClash.xcodeproj` in Xcode on a Mac with a personal team and press Run.
