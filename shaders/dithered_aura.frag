#version 460 core

#include <flutter/runtime_effect.glsl>

// Standalone FragmentShader (drawn via Paint.shader on Canvas.drawRect).
// Uses Interleaved Gradient Noise (IGN) triangular dithering (+/- 0.75 / 255.0)
// so smooth atmospheric dark gradients exhibit zero 8-bit staircase banding.
uniform vec2 uSize;        // indices 0, 1: logical size of the painted rect
uniform float uMode;       // index 2: 0.0 = 5-stop vertical aura, 1.0 = dual radial ambient
uniform vec4 uColor0;      // indices 3..6:  stop 0 (top / primary aura)
uniform vec4 uColor1;      // indices 7..10: stop 1 (upper-mid / canvas base)
uniform vec4 uColor2;      // indices 11..14: stop 2 (center / secondary aura)
uniform vec4 uColor3;      // indices 15..18: stop 3 (lower)
uniform vec4 uColor4;      // indices 19..22: stop 4 (bottom)
uniform vec2 uCenterA;     // indices 23..24: radial aura A center (normalized UV)
uniform vec2 uCenterB;     // indices 25..26: radial aura B center (normalized UV)
uniform float uRadiusA;    // index 27: radial aura A radius
uniform float uRadiusB;    // index 28: radial aura B radius

out vec4 fragColor;

float interleavedGradientNoise(vec2 p) {
  return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// Triangular PDF noise in [-0.75/255, +0.75/255] eliminates 8-bit contouring.
vec3 triangularDither(vec2 fragCoord) {
  float n1 = interleavedGradientNoise(fragCoord);
  float n2 = interleavedGradientNoise(fragCoord + vec2(17.13, 31.71));
  return vec3((n1 + n2 - 1.0) * (0.75 / 255.0));
}

void main() {
  vec2 size = max(uSize, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = clamp(fragCoord / size, vec2(0.0), vec2(1.0));

  vec3 color;
  if (uMode < 0.5) {
    // Smooth 5-stop velvet terracotta-amber -> espresso vertical atmospheric gradient.
    float y = uv.y;
    vec3 c0 = uColor0.rgb;
    vec3 c1 = uColor1.rgb;
    vec3 c2 = uColor2.rgb;
    vec3 c3 = uColor3.rgb;
    vec3 c4 = uColor4.rgb;

    if (y < 0.28) {
      float t = smoothstep(0.0, 0.28, y);
      color = mix(c0, c1, t * 0.72 + (y / 0.28) * 0.28);
    } else if (y < 0.55) {
      float t = (y - 0.28) / (0.55 - 0.28);
      color = mix(c1, c2, t * 0.45 + smoothstep(0.0, 1.0, t) * 0.55);
    } else if (y < 0.80) {
      float t = (y - 0.55) / (0.80 - 0.55);
      color = mix(c2, c3, t * 0.4 + smoothstep(0.0, 1.0, t) * 0.6);
    } else {
      float t = (y - 0.80) / 0.20;
      color = mix(c3, c4, smoothstep(0.0, 1.0, t));
    }

    // Gentle warm overhead bloom keeps upper terracotta luminous without banding.
    float aspect = size.x / size.y;
    vec2 topDist = vec2((uv.x - 0.5) * aspect, uv.y * 0.92);
    float topBloom = exp(-dot(topDist, topDist) * 2.4);
    color = mix(color, c0 * 1.08, topBloom * 0.14);
  } else {
    // Banding-free dual radial ambient aura for AmbientAuraBackground.
    vec3 base = uColor1.rgb;
    vec2 dA = uv - uCenterA;
    vec2 dB = uv - uCenterB;
    float rA = max(uRadiusA, 0.05);
    float rB = max(uRadiusB, 0.05);

    // Gaussian-smoothed radial falloff avoids harsh linear gradient knees.
    float gA = clamp(1.0 - length(dA) / rA, 0.0, 1.0);
    gA = gA * gA * (3.0 - 2.0 * gA);
    float gB = clamp(1.0 - length(dB) / rB, 0.0, 1.0);
    gB = gB * gB * (3.0 - 2.0 * gB);

    color = mix(base, uColor0.rgb, gA * uColor0.a);
    color = mix(color, uColor2.rgb, gB * uColor2.a);
  }

  color = clamp(color + triangularDither(fragCoord), vec3(0.0), vec3(1.0));
  fragColor = vec4(color, 1.0);
}
