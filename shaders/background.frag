#version 460 core
// LUMORA — living backdrop: aurora curtains, nebula haze, god rays, stars, bokeh.
// Palette comes from the current chapter; uQuality < 0.5 drops the costly layers.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // 0,1
uniform float uTime;    // 2
uniform vec3 uTop;      // 3..5
uniform vec3 uBottom;   // 6..8
uniform vec3 uAccent;   // 9..11  aurora
uniform vec3 uAccent2;  // 12..14 secondary glow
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
float fbm(vec2 p) {
  float a = 0.5;
  float s = 0.0;
  for (int i = 0; i < 4; i++) {
    s += a * vnoise(p);
    p = p * 2.03 + vec2(1.7, 9.2);
    a *= 0.5;
  }
  return s;
}

void main() {
  vec2 fc = FlutterFragCoord().xy;
  vec2 uv = fc / uSize;                 // 0..1, y down
  float aspect = uSize.x / uSize.y;
  vec2 q = vec2((uv.x - 0.5) * aspect, uv.y);
  float t = uTime;

  // base vertical gradient with a lifted horizon in the middle
  vec3 col = mix(uTop, uBottom, smoothstep(0.0, 1.0, uv.y));
  col += uAccent2 * 0.10 * exp(-pow((uv.y - 0.62) * 3.2, 2.0));

  if (uQuality > 0.5) {
    // nebula haze
    float n = fbm(q * 2.2 + vec2(t * 0.012, -t * 0.02));
    float n2 = fbm(q * 4.5 - vec2(t * 0.02, t * 0.01) + n);
    col += mix(uAccent2, uAccent, n2) * 0.11 * smoothstep(0.35, 0.85, n);

    // aurora curtains in the upper half
    float ax = q.x * 1.6 + 0.35 * fbm(vec2(q.x * 1.2, t * 0.05));
    float band = 0.0;
    for (int i = 0; i < 3; i++) {
      float fi = float(i);
      float wave = 0.16 + 0.07 * fi + 0.06 * sin(ax * (2.0 + fi) + t * (0.15 + 0.05 * fi) + fi * 2.1);
      float d = uv.y - wave;
      float curtain = exp(-d * d * 180.0) + 0.55 * exp(-max(d, 0.0) * 9.0) * step(0.0, d) * exp(-d * d * 40.0);
      float streak = 0.55 + 0.45 * vnoise(vec2(ax * 9.0 + fi * 3.3, t * 0.25));
      band += curtain * streak * (0.55 - 0.12 * fi);
    }
    col += uAccent * band * 0.38;

    // god rays from above
    float ang = atan(q.x, uv.y + 0.35);
    float rays = vnoise(vec2(ang * 9.0, t * 0.08)) * vnoise(vec2(ang * 23.0, -t * 0.05));
    col += mix(uAccent, vec3(1.0), 0.4) * rays * 0.10 * smoothstep(0.9, 0.0, uv.y);

    // drifting bokeh orbs
    for (int i = 0; i < 2; i++) {
      float fi = float(i);
      vec2 g = q * (5.0 + fi * 3.0) + vec2(fi * 7.0, t * (0.05 + fi * 0.03));
      vec2 c = floor(g);
      vec2 f = fract(g) - 0.5;
      float r = hash12(c + fi * 19.0);
      vec2 o = vec2(hash12(c + 3.1) - 0.5, hash12(c + 8.7) - 0.5) * 0.6;
      float d = length(f - o);
      float orb = smoothstep(0.22, 0.05, d) * step(0.72, r);
      col += mix(uAccent, uAccent2, r) * orb * (0.07 - fi * 0.02);
    }
  }

  // stars (twinkling), denser near the top
  vec2 sg = fc / 3.2;
  vec2 sc = floor(sg / 6.0);
  float sr = hash12(sc);
  vec2 sp = (sc + vec2(hash12(sc + 1.3), hash12(sc + 4.1))) * 6.0;
  float sd = length(sg - sp);
  float tw = 0.55 + 0.45 * sin(t * (1.0 + sr * 3.0) + sr * 40.0);
  float star = smoothstep(1.1, 0.0, sd) * step(0.86, sr) * tw * (1.0 - uv.y * 0.75);
  col += vec3(0.9, 0.95, 1.0) * star * 0.9;

  // vignette + win pulse
  vec2 vq = uv - 0.5;
  col *= 1.0 - 0.55 * dot(vq * vec2(1.1, 0.9), vq * vec2(1.1, 0.9)) * 2.0;
  col += uAccent * uPulse * 0.25 * (1.0 - length(vq) * 1.4);

  // gentle filmic curve + dither (kills banding on 8-bit phone panels)
  col = col / (1.0 + col * 0.35);
  col += (hash12(fc + fract(t) * 91.0) - 0.5) / 255.0;
  fragColor = vec4(max(col, 0.0), 1.0);
}
