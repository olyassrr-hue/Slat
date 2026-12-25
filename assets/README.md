# assets

Source art and runtime-loaded data. Nothing is downloaded at build time.

| Path | Used by | Purpose |
| --- | --- | --- |
| `shaders/cel-light.metal` | reference only | Not attached at runtime. The magenta bug came from the old `lightingModel` shader modifier; shading is now pure SceneKit PBR/Blinn materials with key, rim, fill and ambient lights (`MaterialLibrary`). |
| `shaders/time-stop.metal` | reference only | Not attached at runtime. Time Stop uses the material tint in `MaterialLibrary.setTimeStop` plus the SwiftUI `TimeStopTint` overlay. |
| `characters/placeholder_rigs.json` | `ProceduralFigure` / `RigBlueprint` | Per-character blueprint for the procedural fallback meshes (used only when a GLB file is missing). |
| `sfx/decal_styles.json` | reference | Manga SFX text catalog. |
| `sfx/*.svg` | reference | Manga SFX decal art. In-engine 3D decals are drawn at runtime by `DecalFactory` (Core Graphics, bright fill + thick black outline). |

## 3D models (repository root)

The game loads these binary glTF 2.0 files from the app bundle at runtime with `GLBLoader`
(`src/Game/CharacterModels.swift`). SceneKit has no native GLB loader, so the game parses the GLB
container itself: mesh primitives, UVs, node hierarchy, PBR base colors and embedded textures.

| File | Used for | Loaded as |
| --- | --- | --- |
| `jotaro_kujo_-_idle_-_unity.glb` | Jotaro (playable) | fighter |
| `star_platinum.glb` | Star Platinum | Stand (hover ghost) |
| `jean_pierre_polnareff.glb` | Polnareff (playable) | fighter |
| `silver_chariot.glb` | Silver Chariot | Stand |
| `kakyoin.glb` | Kakyoin (playable) | fighter |
| `hierophant_green.glb` | Hierophant Green | Stand |
| `dio_brando_pb_part_1jjba.glb` | Vampire DIO (playable + Part 1 / Part 3 boss) | fighter |
| `dio_over_heaven__eyes_of_heaven_model.glb` | DIO Over Heaven (playable + raid / duel / tower / dungeon boss) | fighter |
| `the_world_over_heaven__eyes_of_heaven_model.glb` | The World Over Heaven | Stand |

How models are handled:

- Every model is scaled to a target height, grounded at `y = 0` and centred on its feet, then rotated to face `-Z` (see `ModelCatalog` in `CharacterModels.swift`).
- Skinned meshes are rendered in their bind pose. No skeletal animation clips are evaluated; fighters are animated as rigid bodies (lean, lunge, punch thrust, hit reaction, collapse).
- Stands float behind and to the shoulder of the user (`FighterRig.standBaseX / standBaseZ`) with a hover bob and never share the user's mesh space.
- If a GLB file is missing or fails to parse, the fighter falls back to the procedural figure from `placeholder_rigs.json`. The World (Vampire DIO's Stand) currently has no model file, so it uses the procedural Stand ghost.
- Models without a GLB (Avdol, Fugo, Koichi, Josuke, and most story bosses) use the procedural fallback figure.
