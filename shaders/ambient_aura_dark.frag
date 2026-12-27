#version 460 core

#include <flutter/runtime_effect.glsl>

// Lightweight linear-space, IGN-dithered Dark Mode accent ambient shader.
// Converts sRGB -> linear before mixing so vermilion/cobalt tints never drift
// toward muddy olive-green, then applies triangular IGN dithering to eliminate
// all 8-bit concentric banding rings.
uniform vec2 uSize;        // indices 0, 1: logical size of painted surface
uniform vec3 uBaseColor;   // indices 2, 3, 4: sRGB base canvas (#0E0D0C)
uniform vec3 uAccentColor; // indices 5, 6, 7: sRGB active accent color
uniform float uIntensity;  // index 8: 0.007 (vermilion/cobalt), 0.004 (monochrome)

out vec4 fragColor;

float interleavedGradientNoise(vec2 p) {
  return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

vec3 srgbToLinear(vec3 c) {
  return pow(max(c, vec3(0.0)), vec3(2.2));
}

vec3 linearToSrgb(vec3 c) {
  return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

void main() {
  vec2 size = max(uSize, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = clamp(fragCoord / size, vec2(0.0), vec2(1.0));
  float aspect = size.x / size.y;

  // Wide, gentle radial falloff anchored near top-left / top-center.
  // Distance is normalized against screen height * 0.85 for consistent shape.
  vec2 center = vec2(0.18, -0.05);
  vec2 delta = vec2((uv.x - center.x) * aspect, uv.y - center.y);
  float dist = length(delta) / 0.85;
  float falloff = pow(max(0.0, 1.0 - smoothstep(0.0, 1.0, dist)), 2.2);

  // Mix in linear space toward a slightly desaturated tint of uAccentColor so
  // warm reds/oranges stay clean charcoal-coral instead of shifting olive-green.
  vec3 baseLin = srgbToLinear(uBaseColor);
  vec3 accentLin = srgbToLinear(uAccentColor);
  float luma = dot(accentLin, vec3(0.2126, 0.7152, 0.0722));
  vec3 balancedAccentLin = mix(accentLin, vec3(luma), 0.14);

  vec3 mixedLin = mix(baseLin, balancedAccentLin, falloff * uIntensity);
  vec3 srgb = linearToSrgb(mixedLin);

  // Interleaved Gradient Noise triangular dithering (+/- 0.625 / 255.0).
  float n1 = interleavedGradientNoise(fragCoord);
  float n2 = interleavedGradientNoise(fragCoord + vec2(17.13, 31.71));
  float noise = (n1 + n2) * 0.5;
  srgb += vec3((noise - 0.5) * (1.25 / 255.0));

  fragColor = vec4(clamp(srgb, vec3(0.0), vec3(1.0)), 1.0);
}
