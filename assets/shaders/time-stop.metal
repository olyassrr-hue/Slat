// Time Stop shader modifier for SceneKit (entry point: fragment).
// MaterialLibrary swaps this onto every cel material while time is frozen.
// The world flips to a negative / inverted hue with cold blue tinting, so the stopped
// battlefield reads as "The World".
#pragma body

float3 src = _output.color.rgb;
float luma = dot(src, float3(0.2126, 0.7152, 0.0722));

// Negative (inverted) image, partly desaturated
float3 negative = 1.0 - src;
float3 inverted = mix(float3(1.0 - luma), negative, 0.55);

// Cold blue-violet grade
inverted = inverted * float3(0.62, 0.70, 1.20) + float3(0.02, 0.03, 0.10);

_output.color.rgb = mix(src, inverted, 0.88);
