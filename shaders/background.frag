#version 460 core
// LUMORA — living mesh-gradient backdrop.
// Four soft colour fields drift slowly and blend like a modern animated wallpaper,
// with a gentle light bloom, a few out-of-focus bubbles and film grain.
// uQuality < 0.5 drops the warp and the bubbles.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // 0,1
uniform float uTime;    // 2
uniform vec3 uTop;      // 3..5   deep base
uniform vec3 uBottom;   // 6..8   field 2
uniform vec3 uAccent;   // 9..11  field 3 (warm glow)
uniform vec3 uAccent2;  // 12..14 field 4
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

vec3 toLin(vec3 c) { return c * c; }
vec3 toSrgb(vec3 c) { return sqrt(max(c, 0.0)); }

float field(vec2 q, vec2 c, float r) {
  vec2 d = q - c;
  return exp(-dot(d, d) / (r * r));
}

void main() {
  vec2 fc = FlutterFragCoord().xy;
  vec2 uv = fc / uSize;                  // 0..1, y down
  float aspect = uSize.x / uSize.y;
  vec2 q = vec2((uv.x - 0.5) * aspect, uv.y);
  float t = uTime * 0.11;

  // slow domain warp gives the blobs an organic, liquid edge
  if (uQuality > 0.5) {
    q += 0.06 * vec2(vnoise(q * 2.3 + vec2(t, 0.0)) - 0.5, vnoise(q * 2.3 + vec2(4.0, -t)) - 0.5);
  }

  // four drifting field centres
  vec2 c1 = vec2(-0.30 + 0.10 * sin(t * 1.3), 0.10 + 0.06 * cos(t * 1.1));
  vec2 c2 = vec2(0.32 + 0.08 * cos(t * 0.9), 0.38 + 0.10 * sin(t * 1.2));
  vec2 c3 = vec2(-0.22 + 0.12 * sin(t * 0.8 + 2.0), 0.80 + 0.06 * cos(t * 1.4));
  vec2 c4 = vec2(0.30 + 0.10 * sin(t * 1.1 + 1.0), 0.98 + 0.05 * sin(t));

  float w0 = 0.70;
  float w1 = field(q, c1, 0.55) * 1.1;
  float w2 = field(q, c2, 0.50) * 1.1;
  float w3 = field(q, c3, 0.48);
  float w4 = field(q, c4, 0.45);

  vec3 lin = toLin(uTop) * w0 + toLin(uBottom) * w1 + toLin(uAccent2) * w2 + toLin(uAccent) * w3 + toLin(uBottom) * w4 * 0.6;
  lin /= (w0 + w1 + w2 + w3 + w4 * 0.6);

  // soft top-light bloom, like a studio key light
  float bloom = field(vec2(q.x * 0.9, uv.y), vec2(0.0, 0.42), 0.55);
  lin += toLin(mix(uAccent2, vec3(1.0), 0.55)) * bloom * 0.10;

  // out-of-focus bubbles drifting upward
  if (uQuality > 0.5) {
    for (int i = 0; i < 2; i++) {
      float fi = float(i);
      vec2 g = q * (3.2 + fi * 2.4) + vec2(fi * 5.3, uTime * (0.035 + fi * 0.02));
      vec2 cell = floor(g);
      vec2 f = fract(g) - 0.5;
      float r = hash12(cell + fi * 17.0);
      vec2 o = vec2(hash12(cell + 2.7) - 0.5, hash12(cell + 9.1) - 0.5) * 0.5;
      float rad = 0.10 + 0.12 * hash12(cell + 5.5);
      float d = length(f - o);
      float disk = smoothstep(rad, rad - 0.03, d);
      float ring = disk * smoothstep(rad - 0.06, rad - 0.01, d);
      float on = step(0.80, r);
      lin += vec3(1.0) * (disk * 0.010 + ring * 0.014) * on * (1.0 - fi * 0.4);
    }
  }

  // gentle edge darkening keeps focus on the board
  vec2 vq = uv - vec2(0.5, 0.52);
  lin *= 1.0 - 0.38 * dot(vq * vec2(1.3, 0.9), vq * vec2(1.3, 0.9)) * 2.0;

  // win pulse: a warm flash from the centre
  lin += toLin(uAccent) * uPulse * 0.35 * max(0.0, 1.0 - length(vq) * 1.6);

  vec3 col = toSrgb(lin);
  // film grain + dither (kills banding on 8-bit panels)
  col += (hash12(fc * 0.73 + fract(uTime * 0.37) * 61.0) - 0.5) * 0.022;
  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
