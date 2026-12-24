// Cel lighting shader modifier for SceneKit (entry point: lightingModel).
// Loaded at runtime by MaterialLibrary (src/Game/Battlefield.swift) and attached to every
// fighter and prop material. It replaces SceneKit's smooth lighting with:
//   1. a three-step cel ramp (shadow / mid / light),
//   2. ink hatching lines inside the shadow band (Araki-style pen texture),
//   3. an additive rim light, and
//   4. a dark fresnel outline for heavy comic edges.
#pragma body

float3 n = normalize(_surface.normal);
float3 l = normalize(_light0.direction);
float ndl = saturate(dot(n, l));

float3 base = _surface.diffuse.rgb;
float3 viewDir = normalize(_surface.view);
float fresnel = 1.0 - saturate(dot(n, viewDir));

// Three-step cel ramp
float band = ndl > 0.62 ? 1.0 : (ndl > 0.28 ? 0.68 : 0.42);
float3 color = base * band;

// Ink hatching: diagonal pen lines that only show in the shadow and mid bands
float hatchCoord = (_surface.position.x + _surface.position.y) * 60.0;
float hatch = smoothstep(0.55, 0.95, abs(fract(hatchCoord) * 2.0 - 1.0));
float hatchMask = ndl > 0.62 ? 0.0 : (ndl > 0.28 ? 0.18 : 0.34);
color *= 1.0 - hatch * hatchMask;

// Additive rim light on silhouettes
float rim = pow(fresnel, 2.5);
color += base * rim * 0.55 + base * 0.12;

// Heavy comic outline
float outline = smoothstep(0.62, 0.86, fresnel);
color = mix(color, float3(0.015, 0.01, 0.04), outline * 0.88);

_output.color = float4(color, _surface.diffuse.a * _output.color.a);
