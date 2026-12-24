# assets

Placeholder art for the native SceneKit renderer. Everything here is checked in as source art or
runtime-loaded data. Nothing is downloaded at build time.

| Path | Used by | Purpose |
| --- | --- | --- |
| `shaders/cel-light.metal` | `MaterialLibrary.cel(_:)` | SceneKit `lightingModel` shader modifier: 3-band cel ramp, ink hatching, rim light and fresnel outline. |
| `shaders/time-stop.metal` | `MaterialLibrary.setTimeStop(_:)` | SceneKit `fragment` shader modifier: negative / inverted hue with a cold blue grade for frozen time. Scanlines and the timer are drawn in SwiftUI (`TimeStopTint`). |
| `characters/placeholder_rigs.json` | `ProceduralFigure` / `RigBlueprint` | Per-character blueprint (height, coat length, hair style) for the procedural capsule/cone/sphere meshes. |
| `sfx/decal_styles.json` | reference | Manga SFX text catalog. |
| `sfx/*.svg` | reference | Manga SFX decal art. In-engine 3D decals are drawn at runtime by `DecalFactory` (Core Graphics text, black outline) and HUD callouts by `MangaCalloutView`. |

## 3D meshes

Fighters, the arena and the backdrop are built procedurally from SceneKit primitives in
`src/Game/Battlefield.swift` (`ProceduralFigure`, `Battlefield.buildArena`), so the game has no
binary model dependency and compiles on any machine.

To replace a placeholder with real art later, add a USDZ (or convert a GLTF to USDZ with
`xcrun usdz_converter` / Reality Converter), put it in `assets/models/`, add it to the Xcode
target's Resources phase, and load it with `SCNScene(url:)` in `FighterRig` instead of
`ProceduralFigure.build`.

## Shaders

The `.metal` files here are shader modifier snippets. They are copied into the app bundle as
resources and compiled by SceneKit at runtime, so they are intentionally not added to the Xcode
Sources phase. If a snippet is missing, the game falls back to standard SceneKit lighting.
