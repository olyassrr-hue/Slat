// REFERENCE ONLY - this snippet is NOT loaded or attached by the game.
// The magenta bug came from attaching a lightingModel shader modifier to SceneKit materials.
// Shading now uses plain SceneKit PBR/Blinn materials plus key, rim, fill and ambient lights
// in src/Game/Battlefield.swift (MaterialLibrary). Kept here as design reference.
#pragma body
float3 n = normalize(_surface.normal);
float ndl = saturate(dot(n, normalize(_light0.direction)));
float band = ndl > 0.6 ? 1.0 : (ndl > 0.3 ? 0.72 : 0.5);
_output.color = float4(_surface.diffuse.rgb * band, _surface.diffuse.a);
