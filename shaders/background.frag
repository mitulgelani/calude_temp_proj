#version 460 core
// LUMORA — night-sky stage: deep navy, a soft spotlight glow tinted by the world,
// drifting nebula haze and twinkling four-point sparkles.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // 0,1
uniform float uTime;    // 2
uniform vec3 uTop;      // 3..5   deep base (dark)
uniform vec3 uBottom;   // 6..8   world colour for the glow
uniform vec3 uAccent;   // 9..11  sparkle tint A
uniform vec3 uAccent2;  // 12..14 sparkle tint B
uniform float uQuality; // 15
uniform float uPulse;   // 16 win flash 0..1

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
             mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// four-point sparkle: two thin crossed rays + a soft core
float sparkle(vec2 d, float r) {
  vec2 a = abs(d) / r;
  float rays = max(exp(-a.x * 9.0) * exp(-a.y * 1.6), exp(-a.y * 9.0) * exp(-a.x * 1.6));
  float core = exp(-dot(a, a) * 6.0);
  return max(rays, core);
}

void main() {
  vec2 fc = FlutterFragCoord().xy;
  vec2 uv = fc / uSize;
  float aspect = uSize.x / uSize.y;
  vec2 q = vec2((uv.x - 0.5) * aspect, uv.y);
  float t = uTime;

  // deep navy base
  vec3 navy = mix(vec3(0.020, 0.028, 0.110), uTop * 0.8 + vec3(0.01, 0.01, 0.04), 0.55);
  vec3 col = navy;

  // spotlight glow behind the board (world tinted)
  vec3 glowC = mix(vec3(0.10, 0.10, 0.42), uBottom, 0.45);
  vec2 gq = vec2(q.x * 1.4, uv.y - 0.40);
  col += glowC * exp(-dot(gq, gq) * 3.2) * 0.42;
  float shaft = exp(-pow(q.x * 3.2, 2.0)) * smoothstep(0.75, 0.0, uv.y);
  col += glowC * shaft * 0.18;

  if (uQuality > 0.5) {
    float n = vnoise(q * 2.6 + vec2(t * 0.015, -t * 0.01)) * vnoise(q * 5.1 - vec2(t * 0.02, 0.0));
    col += mix(uAccent2, glowC, 0.5) * n * 0.07;
  }

  // sparkles (two sizes), twinkling
  for (int i = 0; i < 2; i++) {
    float fi = float(i);
    float cs = 46.0 + fi * 40.0;
    vec2 g = fc / cs + vec2(fi * 13.7, fi * 5.1);
    vec2 cell = floor(g);
    float r = hash12(cell + fi * 31.0);
    if (r > 0.80 - fi * 0.08) {
      vec2 o = vec2(hash12(cell + 1.7), hash12(cell + 6.3)) * 0.7 + 0.15;
      vec2 d = (fract(g) - o) * cs;
      float tw = 0.5 + 0.5 * sin(t * (0.8 + 2.0 * hash12(cell + 9.9)) + r * 50.0);
      float size = (fi < 0.5 ? 2.2 : 4.5) * (0.6 + 0.8 * hash12(cell + 4.4)) * (0.55 + 0.45 * tw);
      vec3 sc = mix(mix(vec3(0.85, 0.90, 1.0), uAccent, step(0.5, hash12(cell + 2.2)) * 0.7), uAccent2, step(0.75, hash12(cell + 8.8)) * 0.7);
      col += sc * sparkle(d, size) * (0.35 + 0.65 * tw) * (fi < 0.5 ? 0.55 : 0.85);
    }
  }

  // tiny dust stars
  vec2 sg = fc / 5.0;
  vec2 sc2 = floor(sg);
  float sr = hash12(sc2 + 77.0);
  float sd = length(fract(sg) - 0.5);
  col += vec3(0.75, 0.80, 1.0) * smoothstep(0.18, 0.0, sd) * step(0.985, sr) * (0.4 + 0.6 * sin(t * 2.0 + sr * 90.0)) * 0.6;

  // vignette + win pulse
  vec2 vq = uv - vec2(0.5, 0.45);
  col *= 1.0 - 0.55 * dot(vq * vec2(1.2, 0.9), vq * vec2(1.2, 0.9)) * 2.0;
  col += glowC * uPulse * 0.45 * max(0.0, 1.0 - length(vq) * 1.6);

  col += (hash12(fc + fract(t) * 61.0) - 0.5) / 255.0;
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
