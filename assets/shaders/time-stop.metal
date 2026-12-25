// REFERENCE ONLY - this snippet is NOT loaded or attached by the game.
// Time Stop uses MaterialLibrary.setTimeStop (cold blue multiply/emission tint on all
// registered materials) plus the SwiftUI TimeStopTint overlay.
#pragma body
float3 src = _output.color.rgb;
float luma = dot(src, float3(0.2126, 0.7152, 0.0722));
float3 inverted = mix(float3(1.0 - luma), 1.0 - src, 0.55) * float3(0.62, 0.70, 1.20);
_output.color.rgb = mix(src, inverted, 0.88);
