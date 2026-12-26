#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform vec4 uTintColor;
uniform vec4 uAccentColor;
uniform float uOpacity;
uniform float uHighlightStrength;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uResolution, vec2(1.0));

  // Subtle vertical specular gradient mimicking refracted frosted glass.
  float topEdge = pow(clamp(1.0 - uv.y * 2.2, 0.0, 1.0), 2.4);
  float bottomEdge = pow(clamp((uv.y - 0.55) * 2.2, 0.0, 1.0), 2.0);
  float radial = smoothstep(0.95, 0.05, length(uv - vec2(0.28, 0.12)));

  vec3 base = uTintColor.rgb;
  vec3 sheen = mix(base, vec3(1.0), topEdge * 0.18 * uHighlightStrength);
  vec3 tinted = mix(sheen, uAccentColor.rgb, radial * 0.08 * uHighlightStrength);
  tinted = mix(tinted, base * 0.94, bottomEdge * 0.12);

  float alpha = clamp(uOpacity + topEdge * 0.06 * uHighlightStrength, 0.0, 1.0);
  fragColor = vec4(tinted * alpha, alpha);
}
