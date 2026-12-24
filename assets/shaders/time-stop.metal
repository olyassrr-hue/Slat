// Time Stop shader modifier for SceneKit (entry point: fragment).
// MaterialLibrary swaps this onto every cel material while time is frozen.
// It drains the color toward a cold blue plate look so the frozen world reads instantly.
#pragma body

float luma = dot(_output.color.rgb, float3(0.2126, 0.7152, 0.0722));
float3 frozen = mix(float3(luma), _output.color.rgb, 0.35);
frozen = frozen * float3(0.55, 0.62, 1.35) + float3(0.02, 0.03, 0.10);

_output.color.rgb = mix(_output.color.rgb, frozen, 0.85);
