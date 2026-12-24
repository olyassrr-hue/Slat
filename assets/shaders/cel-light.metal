// Cel lighting shader modifier for SceneKit (entry point: lightingModel).
// Loaded at runtime by MaterialLibrary (src/Game/Battlefield.swift) and attached to every
// fighter material. It replaces SceneKit's smooth lighting with three quantized light bands
// and an additive rim light, which gives the flat anime look.
#pragma body

float3 n = normalize(_surface.normal);
float3 l = normalize(_light0.direction);
float ndl = saturate(dot(n, l));

// Three-step cel ramp: shadow, mid tone, full light.
float band = ndl > 0.62 ? 1.0 : (ndl > 0.28 ? 0.68 : 0.42);

float3 base = _surface.diffuse.rgb;
float3 lit = base * band;

// Bright rim on silhouettes.
float rim = pow(1.0 - saturate(dot(n, normalize(_surface.view))), 2.5);
float3 color = lit + base * rim * 0.55 + base * 0.12;

_output.color = float4(color, _surface.diffuse.a * _output.color.a);
