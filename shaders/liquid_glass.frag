#version 460 core

#include <flutter/runtime_effect.glsl>

// ImageFilter.shader contract (Flutter 3.50 / Impeller):
// - First uniform must be vec2 (bound texture size, auto-set by engine).
// - At least one sampler2D uniform must be present (first sampler auto-bound).
//
// IMPORTANT: Do NOT flip uv.y on IMPELLER_TARGET_OPENGLES. FlutterFragCoord().xy
// aligns directly with uTextureInput so refracted letters stay right-side up.
uniform vec2 uSize;        // indices 0, 1: bound texture dimensions (physical px)
uniform vec2 uCenter;      // indices 2, 3: lens center in texture space (physical px)
uniform float uRadius;     // index 4: lens radius in texture space (physical px)
uniform float uStrength;   // index 5: refraction / magnification strength (0..1.5)
uniform float uChroma;     // index 6: RGB chromatic prism dispersion (0..1.5)
uniform float uMode;       // index 7: 0.0 = Light crystal lens, 1.0 = Dark smoked orb
uniform float uHighlight;  // index 8: top-left specular sheen intensity (0..1.5)

uniform sampler2D uTextureInput; // sampler 0

out vec4 fragColor;

void main() {
  vec2 size = max(uSize, vec2(1.0));
  vec2 fragPx = FlutterFragCoord().xy;
  vec2 baseUv = clamp(fragPx / size, vec2(0.001), vec2(0.999));

  float rad = max(uRadius, 1.0);
  vec2 d = (fragPx - uCenter) / rad;
  float r = length(d);

  vec4 outColor = texture(uTextureInput, baseUv);

  // Single exit path avoids sampler/multiple-return crashes on Windows ANGLE/Impeller.
  if (r <= 1.08) {
    float rc = clamp(r, 0.0, 1.0);
    vec2 dir = r > 0.0001 ? d / r : vec2(0.0, 0.0);

    // Smooth convex lens optics:
    // - Center (r < 0.45): crisp 1.12x magnification.
    // - Perimeter (r -> 1.0): dramatic cubic radial bending (pow(r, 3.0)).
    float r3 = rc * rc * rc;
    float r28 = pow(max(rc, 0.0001), 2.8);

    float magPull = (1.0 - (1.0 / 1.12)) * uStrength;
    float rimBend = 0.28 * r3 * uStrength;
    vec2 dRefract = d * max(0.05, 1.0 - magPull - rimBend);

    // Vivid RGB chromatic prism dispersion along curved edge (r > 0.50).
    float dispMask = smoothstep(0.46, 0.99, rc);
    float disp = 0.115 * r28 * dispMask * uChroma;

    vec2 uvR = clamp((uCenter + dRefract * rad * (1.0 - disp * 1.18)) / size, vec2(0.001), vec2(0.999));
    vec2 uvY = clamp((uCenter + dRefract * rad * (1.0 - disp * 0.54)) / size, vec2(0.001), vec2(0.999));
    vec2 uvG = clamp((uCenter + dRefract * rad) / size, vec2(0.001), vec2(0.999));
    vec2 uvC = clamp((uCenter + dRefract * rad * (1.0 + disp * 0.58)) / size, vec2(0.001), vec2(0.999));
    vec2 uvB = clamp((uCenter + dRefract * rad * (1.0 + disp * 1.24)) / size, vec2(0.001), vec2(0.999));

    vec4 sR = texture(uTextureInput, uvR);
    vec4 sY = texture(uTextureInput, uvY);
    vec4 sG = texture(uTextureInput, uvG);
    vec4 sC = texture(uTextureInput, uvC);
    vec4 sB = texture(uTextureInput, uvB);

    // Spectral recombination keeps porcelain white spotless while splitting dark
    // serif strokes into vivid cyan, cobalt, magenta, yellow, and orange fringes.
    vec3 refracted;
    refracted.r = sR.r * 0.66 + sY.r * 0.34;
    refracted.g = sG.g * 0.54 + sY.g * 0.23 + sC.g * 0.23;
    refracted.b = sB.b * 0.66 + sC.b * 0.34;

    float alpha = max(max(max(sR.a, sG.a), sB.a), max(sY.a, sC.a));

    // Whisper-thin prismatic edge sheen strictly along the bevel (zero V-cone).
    float bevel = smoothstep(0.78, 0.96, rc) * smoothstep(1.02, 0.93, rc);
    float angle = atan(dir.y, dir.x);
    vec3 spectrum = vec3(
      0.5 + 0.5 * cos(angle + 0.2),
      0.5 + 0.5 * cos(angle + 2.3),
      0.5 + 0.5 * cos(angle + 4.4)
    );

    // Smooth hemisphere normal (screen +Y is down, so top-left has d.x<0, d.y<0).
    float lensZ = sqrt(max(0.0, 1.0 - rc * rc * 0.92));
    vec3 normal = normalize(vec3(d.x * 0.78, d.y * 0.78, max(lensZ, 0.12)));
    vec3 lightDir = normalize(vec3(-0.46, -0.68, 0.57));
    vec3 halfVec = normalize(lightDir + vec3(0.0, 0.0, 1.0));
    float spec = pow(max(dot(normal, halfVec), 0.0), 48.0);

    if (uMode < 0.5) {
      // Mode A: Light porcelain crystal lens.
      refracted = mix(refracted, (spectrum * 0.90 + vec3(0.10)) * max(alpha, 0.001), bevel * 0.20 * uChroma);
      float innerEdge = smoothstep(0.86, 0.99, rc);
      refracted = mix(refracted, vec3(alpha), innerEdge * 0.26 * uHighlight);
      refracted += vec3(alpha) * (spec * 0.22 * uHighlight);
    } else {
      // Mode B: Dark smoked translucent liquid glass orb.
      refracted = mix(refracted, vec3(0.07, 0.04, 0.05) * max(alpha, 0.001), 0.34);
      refracted += spectrum * (bevel * 0.14 * uChroma * alpha);
      float rimGlow = smoothstep(0.82, 0.99, rc);
      refracted += vec3(1.0, 0.94, 0.90) * ((rimGlow * 0.16 + spec * 0.30) * uHighlight * alpha);
    }

    outColor = vec4(clamp(refracted, vec3(0.0), vec3(1.0)), alpha);
  }

  fragColor = outColor;
}
