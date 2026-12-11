#version 460 core
// LUMORA — soft-glass vial + glossy candy liquid.
// One draw per vial. Glass, rim, liquid layers, surface disk, bubbles, jelly cap,
// completion shimmer and selection glow are all computed analytically; no textures.
//
// Coordinates are the vial's local box (0..w, 0..h), y down. For pours the CPU
// rotates the canvas and passes the world "up" direction in local space, plus
// volume-correct surface offsets, so liquid always settles level with gravity.
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // 0,1
uniform float uTime;    // 2
uniform vec2 uUp;       // 3,4   world up in local space (upright = (0,-1))
uniform vec4 uD;        // 5..8  cumulative layer surfaces along uUp from the inner bottom (px)
uniform vec3 uC0;       // 9..11
uniform vec3 uC1;       // 12..14
uniform vec3 uC2;       // 15..17
uniform vec3 uC3;       // 18..20
uniform vec4 uHid;      // 21..24 1 = mystery layer
uniform float uSel;     // 25 selection glow 0..1
uniform float uSeal;    // 26 cap 0..1 (vial complete)
uniform float uSlosh;   // 27 signed surface tilt from the slosh spring
uniform float uFizz;    // 28 bubbles 0..1
uniform float uAlpha;   // 29 global opacity
uniform float uReflect; // 30 1 = mirrored reflection pass
uniform float uSeed;    // 31 per-vial random

out vec4 fragColor;

// Geometry (keep in sync with lib/game/vial_geom.dart):
//   margin m = 0.13w, body width bw = w - 2m, R = bw/2, glass t = 0.08bw
//   yTop = 0.10h, yBot = 0.955h, perspective ellipse b = 0.26R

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
float sdTube(vec2 p, float cx, float ya, float yb, float r) {
  float y = clamp(p.y, ya, yb);
  return length(vec2(p.x - cx, p.y - y)) - r;
}
float sdBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec3 layerColor(float k) {
  if (k < 0.5) return uC0;
  if (k < 1.5) return uC1;
  if (k < 2.5) return uC2;
  return uC3;
}
float layerHidden(float k) {
  if (k < 0.5) return uHid.x;
  if (k < 1.5) return uHid.y;
  if (k < 2.5) return uHid.z;
  return uHid.w;
}
float layerTop(float k) {
  if (k < 0.5) return uD.x;
  if (k < 1.5) return uD.y;
  if (k < 2.5) return uD.z;
  return uD.w;
}
vec3 inkColor(vec2 p, float s) {
  float sw = vnoise(vec2(p.x * 0.06 + uTime * 0.18 + uSeed * 9.0, s * 0.045 - uTime * 0.12));
  return mix(vec3(0.17, 0.14, 0.30), vec3(0.32, 0.27, 0.55), sw);
}
float g1(float x, float c, float k) { float d = (x - c) * k; return exp(-d * d); }

void main() {
  vec2 p = FlutterFragCoord().xy;
  float w = uSize.x;
  float h = uSize.y;
  float m = 0.13 * w;
  float bw = w - 2.0 * m;
  float R = 0.5 * bw;
  float cx = 0.5 * w;
  float t = 0.08 * bw;
  float yTop = 0.10 * h;
  float yBot = 0.955 * h;
  float eb = 0.26;
  float px = 0.85;

  // ---------- glass body ----------
  float dCyl = sdTube(p, cx, yTop, yBot - R, R);
  float dCylIn = sdTube(p, cx, yTop - h, yBot - R, R - t);
  vec2 er = vec2((p.x - cx) / R, (p.y - yTop) / (R * eb));
  float frontArc = yTop + R * eb * sqrt(max(1.0 - er.x * er.x, 0.0));
  float rimE = length(er);
  float inRimDisk = 1.0 - smoothstep(1.0 - 1.5 / R, 1.0, rimE);
  float body = (1.0 - smoothstep(-px, px, dCyl)) * max(step(yTop, p.y), inRimDisk);
  float inner = (1.0 - smoothstep(-px, px, dCylIn));
  float innerBelowRim = inner * smoothstep(frontArc - 1.0, frontArc + 1.0, p.y);

  float nx = clamp((p.x - cx) / R, -1.0, 1.0);
  float nz = sqrt(max(1.0 - nx * nx, 0.0));
  float fres = pow(1.0 - nz, 2.0);

  // premultiplied accumulation: col is straight colour, alpha coverage
  vec3 col = vec3(0.0);
  float alpha = 0.0;

  // ---------- frosted glass fill (behind the liquid) ----------
  float fillA = body * (0.10 + 0.22 * fres);
  col = vec3(1.0);
  alpha = fillA;

  // back of the mouth: a faint inner rim so the opening reads as round
  float mouthIn = length(vec2((p.x - cx) / (R - t), (p.y - yTop) / ((R - t) * eb)));
  float backLip = (1.0 - smoothstep(0.80, 1.0, mouthIn)) * step(p.y, yTop) * smoothstep(0.55, 1.0, mouthIn);
  alpha = max(alpha, backLip * 0.22);

  // ---------- liquid ----------
  vec2 B = vec2(cx, yBot - t);
  vec2 up = normalize(uUp);
  float s = dot(p - B, up);
  float upright = clamp(-up.y, 0.0, 1.0);
  upright = upright * upright * upright;
  float ell = eb * (R - t) * upright;
  float across = dot(p - B, vec2(-up.y, up.x)) / (R - t);
  float topD = uD.w;
  float surf = topD + uSlosh * across * R * 0.6 + sin(across * 3.0 + uTime * 2.2 + uSeed * 6.0) * 0.45 * upright;

  if (topD > -9999.0) {
    float sFront = s + ell * nz;
    float k = 3.0;
    if (sFront < uD.x) k = 0.0;
    else if (sFront < uD.y) k = 1.0;
    else if (sFront < uD.z) k = 2.0;
    vec3 base = layerColor(k);
    float kBottom = (k < 0.5) ? -999.0 : layerTop(k - 1.0);
    if (layerHidden(k) > 0.5) base = inkColor(p, s);

    // glossy cylinder: bright body, soft darker edges, a wide sheen and a crisp gloss line
    float core = g1(nx, -0.12, 1.25);
    vec3 lc = base * (0.70 + 0.38 * core);
    lc *= 1.0 - 0.38 * pow(1.0 - nz, 1.6);
    lc *= 0.93 + 0.07 * clamp((s - kBottom) / max(R, 1.0), 0.0, 1.0);
    vec3 tintW = mix(base, vec3(1.0), 0.65);
    lc += tintW * 0.26 * g1(nx, -0.46, 4.2);
    lc += vec3(1.0) * 0.55 * g1(nx, -0.64, 16.0);
    lc += mix(base, vec3(1.0), 0.5) * 0.22 * g1(nx, 0.80, 7.0);
    // thin seam where two colours meet
    if (k > 0.5) {
      float seam = 1.0 - smoothstep(0.0, 1.6, sFront - kBottom);
      lc *= 1.0 - 0.16 * seam;
    }

    float liquidA = 1.0 - smoothstep(-px, px, s + ell * nz - surf);

    float bub = 0.0;
    if (uFizz > 0.01) {
      vec2 g = vec2(p.x / (bw * 0.24), (s + uTime * 40.0) / (bw * 0.24));
      vec2 cell = floor(g);
      vec2 f = fract(g) - 0.5;
      float rnd = hash12(cell + uSeed * 31.0);
      vec2 o = vec2(hash12(cell + 7.1) - 0.5, hash12(cell + 3.7) - 0.5) * 0.5;
      float r = 0.07 + 0.11 * rnd;
      float d = length(f - o);
      float ring = smoothstep(r, r - 0.05, d) * (0.35 + 0.65 * smoothstep(r - 0.08, r - 0.02, d));
      bub = ring * step(rnd, 0.40 * uFizz + 0.03);
    }
    lc = mix(lc, vec3(1.0), bub * 0.45);

    float la = liquidA * innerBelowRim;
    col = mix(col, lc, la);
    alpha = mix(alpha, 1.0, la);

    // surface disk seen from slightly above
    if (ell > 0.3) {
      float sBack = s - ell * nz;
      float onDisk = (1.0 - smoothstep(-px, px, sBack - surf)) * smoothstep(-px, px, s + ell * nz - surf);
      vec3 tb = layerColor(3.0);
      if (layerHidden(3.0) > 0.5) tb = vec3(0.30, 0.25, 0.50);
      float v = clamp((s - surf) / max(ell * nz, 0.5), -1.0, 1.0);
      vec3 sc = mix(tb, vec3(1.0), 0.22) * (0.96 + 0.08 * v);
      sc += vec3(1.0) * 0.32 * exp(-pow((across + 0.42) * 2.6, 2.0) - pow((v + 0.15) * 1.8, 2.0));
      float frontLip = smoothstep(0.55, 1.0, v) * 0.18;
      sc = mix(sc, vec3(1.0), frontLip);
      float sa = onDisk * inner * step(yTop - 2.0, p.y);
      col = mix(col, sc, sa);
      alpha = mix(alpha, 1.0, sa);
    }

    // completion shimmer: a soft diagonal light sweep every few seconds
    if (uSeal > 0.99) {
      float ph = fract(uTime * 0.28 + uSeed * 0.7);
      float band = (p.y - yTop) / (yBot - yTop) - nx * 0.25 - (ph * 2.2 - 0.6);
      col = mix(col, vec3(1.0), 0.30 * exp(-band * band * 90.0) * la);
    }
  }

  // ---------- glass shell over the liquid ----------
  float wall = clamp(body - inner, 0.0, 1.0);
  float frontGlass = body * step(yTop, p.y);
  float overA = frontGlass * 0.10 * fres + wall * 0.30;
  col = mix(col, vec3(1.0), overA);
  alpha = mix(alpha, 1.0, overA);

  // crisp outline
  float edgeLine = (smoothstep(-2.2, -0.9, dCyl) - smoothstep(-0.5, 0.6, dCyl)) * max(step(yTop, p.y), inRimDisk);
  col = mix(col, vec3(1.0), edgeLine * 0.75);
  alpha = mix(alpha, 1.0, edgeLine * 0.75);

  // ---------- rim ----------
  float ro = length(vec2((p.x - cx) / (R + 0.5), (p.y - yTop) / ((R + 0.5) * eb)));
  float ri = length(vec2((p.x - cx) / (R - t), (p.y - yTop) / ((R - t) * eb)));
  float ring = (1.0 - smoothstep(1.0 - 1.1 / R, 1.0, ro)) * smoothstep(1.0, 1.0 + 1.1 / R, ri);
  float front = step(yTop, p.y);
  float ringA = ring * mix(0.55, 0.95, front);
  col = mix(col, vec3(1.0), ringA);
  alpha = mix(alpha, 1.0, ringA);

  // ---------- glass highlights ----------
  float yFade = smoothstep(yTop + 0.015 * h, yTop + 0.08 * h, p.y) * (1.0 - smoothstep(yBot - R * 1.2, yBot - R * 0.35, p.y));
  float hl = (0.55 * g1(nx, -0.70, 11.0) + 0.85 * g1(nx, -0.80, 30.0) + 0.30 * g1(nx, 0.74, 20.0)) * yFade;
  vec2 bc = vec2(cx - 0.42 * R, yBot - 0.40 * R);
  hl += 0.45 * exp(-dot(p - bc, p - bc) / (0.010 * bw * bw));
  hl *= body * step(yTop, p.y);
  col = mix(col, vec3(1.0), clamp(hl, 0.0, 1.0));
  alpha = mix(alpha, 1.0, clamp(hl, 0.0, 1.0));

  // ---------- jelly cap (vial complete) ----------
  if (uSeal > 0.001) {
    float drop = (1.0 - uSeal) * 0.12 * h;
    vec3 gem = layerColor(0.0);
    float capH = 0.030 * h;
    vec2 cc = vec2(cx, yTop - 0.010 * h - drop);
    float capD = sdBox(p - cc, vec2(R * 1.16, capH), capH * 0.95);
    vec2 kc = vec2(cx, cc.y - capH - 0.012 * h);
    float knobD = sdBox(p - kc, vec2(R * 0.50, 0.016 * h), 0.016 * h);
    float capA = 1.0 - smoothstep(-px, px, min(capD, knobD));
    float vis = smoothstep(0.0, 0.3, uSeal);
    float vy = clamp((p.y - (kc.y - 0.016 * h)) / (cc.y + capH - (kc.y - 0.016 * h)), 0.0, 1.0);
    vec3 cap = mix(mix(gem, vec3(1.0), 0.35), gem * 0.78, smoothstep(0.1, 1.0, vy));
    cap *= 1.0 - 0.25 * pow(abs(nx), 4.0);
    cap += vec3(1.0) * 0.55 * g1(nx, -0.50, 5.0) * (1.0 - smoothstep(0.2, 0.75, vy));
    cap += vec3(1.0) * 0.35 * exp(-pow((p.y - (cc.y - capH * 0.45)) / (0.004 * h), 2.0)) * (1.0 - abs(nx));
    float under = smoothstep(cc.y + capH - 0.008 * h, cc.y + capH, p.y);
    cap = mix(cap, gem * 0.55, under * 0.7);
    float ca = capA * vis;
    col = mix(col, cap, ca);
    alpha = mix(alpha, 1.0, ca);
  }

  // ---------- selection glow ----------
  if (uSel > 0.001) {
    float dShape = max(dCyl, yTop - R * eb * nz - p.y);
    float dd = max(dShape, 0.0);
    float halo = exp(-dd / (0.030 * w)) * (1.0 - smoothstep(0.06 * w, 0.115 * w, dd)) * smoothstep(0.0, 1.5, dShape);
    float pulse = 0.85 + 0.15 * sin(uTime * 5.0);
    float ha = halo * uSel * 0.75 * pulse;
    vec3 pm = col * alpha + vec3(1.0) * ha * (1.0 - alpha);
    alpha = alpha + ha * (1.0 - alpha);
    col = pm / max(alpha, 0.0001);
  }

  if (uReflect > 0.5) {
    float fromBottom = (h - p.y) / h;
    alpha *= 0.22 * smoothstep(0.42, 0.0, fromBottom);
  }

  alpha = clamp(alpha * uAlpha, 0.0, 1.0);
  fragColor = vec4(col * alpha, alpha);
}
