#version 460 core
// LUMORA — crystal vial + luminous liquid.
// One draw per vial. Glass, rim, liquid layers, meniscus, bubbles, gem stopper and
// selection halo are all computed analytically here; no textures.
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
uniform float uSeal;    // 26 stopper 0..1 (vial complete)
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
  float sw = vnoise(vec2(p.x * 0.07 + uTime * 0.20 + uSeed * 9.0, s * 0.05 - uTime * 0.15));
  float sp = step(0.985, hash12(floor(vec2(p.x, s - uTime * 6.0) * 0.5)));
  return mix(vec3(0.07, 0.05, 0.13), vec3(0.30, 0.22, 0.48), sw * sw) + sp * 0.6;
}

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
  float eb = 0.26;          // ellipse ratio for the slightly-from-above view
  float px = 0.9;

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
  float fres = pow(1.0 - nz, 2.4);

  vec3 col = vec3(0.0);
  float alpha = 0.0;

  // ---------- interior back wall seen through the mouth (depth cue) ----------
  float mouth = (1.0 - smoothstep(1.0 - 2.0 / R, 1.0, length(vec2((p.x - cx) / (R - t), (p.y - yTop) / ((R - t) * eb)))));
  col = vec3(0.10, 0.12, 0.22);
  alpha = mouth * 0.35;

  // ---------- liquid ----------
  vec2 B = vec2(cx, yBot - t);
  vec2 up = normalize(uUp);
  float s = dot(p - B, up);
  float upright = clamp(-up.y, 0.0, 1.0);
  upright = upright * upright * upright;
  float ell = eb * (R - t) * upright;
  float across = dot(p - B, vec2(-up.y, up.x)) / (R - t);
  float topD = uD.w;
  float surf = topD + uSlosh * across * R * 0.6 + sin(across * 3.0 + uTime * 2.2 + uSeed * 6.0) * 0.5 * upright;

  if (topD > -9999.0) {
    float sFront = s + ell * nz;
    float k = 3.0;
    if (sFront < uD.x) k = 0.0;
    else if (sFront < uD.y) k = 1.0;
    else if (sFront < uD.z) k = 2.0;
    vec3 base = layerColor(k);
    float kBottom = (k < 0.5) ? -999.0 : layerTop(k - 1.0);
    float kTop = layerTop(k);
    float inLayer = clamp((sFront - kBottom) / max(kTop - kBottom, 1.0), 0.0, 1.0);
    if (layerHidden(k) > 0.5) base = inkColor(p, s);

    // cylinder lighting: luminous core, deeper edges, glowing rim from scattered light
    float core = exp(-pow((nx + 0.18) * 1.5, 2.0));
    vec3 lc = base * (0.34 + 0.78 * core);
    lc += base * base * 0.55 * pow(1.0 - nz, 3.0);
    lc *= 0.88 + 0.20 * inLayer;
    lc += base * 0.10 * sin(s * 0.06 - uTime * 1.3 + nx * 2.0);
    lc += vec3(1.0) * 0.22 * exp(-pow((nx + 0.52) * 9.0, 2.0));
    if (k > 0.5) {
      float seam = 1.0 - smoothstep(0.0, 2.5, sFront - kBottom);
      lc = mix(lc, base * 1.4 + 0.08, seam * 0.55);
    }
    lc *= 1.0 - 0.30 * fres;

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
    lc += vec3(1.0) * bub * 0.55;

    float la = liquidA * innerBelowRim * 0.97;
    col = mix(col, lc, la);
    alpha = max(alpha, la);

    if (ell > 0.3) {
      float sBack = s - ell * nz;
      float onDisk = (1.0 - smoothstep(-px, px, sBack - surf)) * smoothstep(-px, px, s + ell * nz - surf);
      vec3 tb = layerColor(3.0);
      if (layerHidden(3.0) > 0.5) tb = vec3(0.2, 0.16, 0.32);
      float v = clamp((s - surf) / max(ell * nz, 0.5), -1.0, 1.0);
      vec3 sc = tb * 1.30 + 0.12;
      sc += vec3(1.0) * 0.60 * exp(-pow((across + 0.40) * 3.0, 2.0) - pow((v + 0.2) * 1.6, 2.0));
      float edge = smoothstep(0.75, 1.0, abs(across));
      sc = mix(sc, tb * 0.9, edge * 0.6);
      float sa = onDisk * inner * step(yTop - 2.0, p.y) * 0.98;
      col = mix(col, sc, sa);
      alpha = max(alpha, sa);
    }
  }

  // ---------- glass shell ----------
  float wall = clamp(body - inner, 0.0, 1.0);
  vec3 tint = vec3(0.82, 0.90, 1.0);
  float gA = body * (0.045 + 0.40 * fres) + wall * 0.28;
  col = mix(col, tint * (0.25 + 0.75 * fres), clamp(gA, 0.0, 1.0) * (1.0 - alpha * 0.55));
  alpha = max(alpha, clamp(gA, 0.0, 1.0));
  float edgeLine = (smoothstep(-2.6, -1.0, dCyl) - smoothstep(-0.6, 0.6, dCyl)) * max(step(yTop, p.y), inRimDisk);
  col += tint * edgeLine * 0.45;
  alpha = max(alpha, edgeLine * 0.5);

  // ---------- rim (ellipse ring at the mouth) ----------
  float ro = length(vec2((p.x - cx) / (R + 0.5), (p.y - yTop) / ((R + 0.5) * eb)));
  float ri = length(vec2((p.x - cx) / (R - t), (p.y - yTop) / ((R - t) * eb)));
  float ring = (1.0 - smoothstep(1.0 - 1.2 / R, 1.0, ro)) * smoothstep(1.0, 1.0 + 1.2 / R, ri);
  float front = step(yTop, p.y);
  vec3 rc = tint * mix(0.45, 0.95, front) + vec3(1.0) * 0.5 * exp(-pow((nx + 0.5) * 4.0, 2.0)) * front;
  col = mix(col, rc, ring * 0.85);
  alpha = max(alpha, ring * mix(0.45, 0.85, front));

  // ---------- specular streaks on the glass ----------
  float yFade = smoothstep(yTop + 0.02 * h, yTop + 0.10 * h, p.y) * (1.0 - smoothstep(yBot - R * 1.3, yBot - R * 0.3, p.y));
  float s1 = exp(-pow((nx + 0.60) * 13.0, 2.0)) * 1.0 * yFade;
  float s1b = exp(-pow((nx + 0.40) * 30.0, 2.0)) * 0.45 * yFade;
  float s2 = exp(-pow((nx - 0.70) * 18.0, 2.0)) * 0.35 * yFade;
  vec2 bc = vec2(cx - 0.40 * R, yBot - 0.42 * R);
  float s3 = exp(-dot(p - bc, p - bc) / (0.018 * bw * bw)) * 0.65;
  float spec = (s1 + s1b + s2 + s3) * body * step(yTop, p.y);
  col += vec3(1.0, 0.98, 0.95) * spec;
  alpha = max(alpha, clamp(spec, 0.0, 1.0));

  // ---------- gem stopper (vial complete) ----------
  if (uSeal > 0.001) {
    float drop = (1.0 - uSeal) * 0.12 * h;
    vec3 gem = layerColor(0.0);
    float plugD = sdBox(p - vec2(cx, yTop + 0.015 * h - drop), vec2(R - t * 0.6, 0.032 * h), 2.0);
    float colD = sdBox(p - vec2(cx, yTop - 0.022 * h - drop), vec2(R * 1.10, 0.014 * h), 0.012 * h);
    vec2 hc = vec2(cx, yTop - 0.075 * h - drop);
    vec2 hq = (p - hc) / vec2(R * 1.0, 0.055 * h);
    float headD = (length(hq) - 1.0) * min(R, 0.055 * h);
    float plugA = 1.0 - smoothstep(-px, px, plugD);
    float colA = 1.0 - smoothstep(-px, px, colD);
    float headA = 1.0 - smoothstep(-px, px, headD);
    float vis = smoothstep(0.0, 0.35, uSeal);
    float fx = clamp(hq.x, -1.0, 1.0);
    float fac = floor((fx + 1.0) * 2.5) / 5.0;
    vec3 gc = gem * (0.55 + 0.75 * fract(fac * 3.7 + 0.31));
    gc += gem * gem * 0.6 * (1.0 - length(hq));
    gc += vec3(1.0) * 0.85 * exp(-dot(hq - vec2(-0.35, -0.35), hq - vec2(-0.35, -0.35)) * 18.0);
    vec3 gold = mix(vec3(0.50, 0.32, 0.10), vec3(1.0, 0.86, 0.50), 0.4 + 0.6 * (1.0 - abs(nx)));
    gold += vec3(1.0, 0.95, 0.8) * exp(-pow((nx + 0.35) * 6.0, 2.0)) * 0.55;
    col = mix(col, gem * 0.55 + 0.05, plugA * vis * 0.8);
    alpha = max(alpha, plugA * vis * 0.8);
    col = mix(col, gc, headA * vis);
    alpha = max(alpha, headA * vis);
    col = mix(col, gold, colA * vis);
    alpha = max(alpha, colA * vis);
  }

  // ---------- selection halo ----------
  if (uSel > 0.001) {
    float dShape = max(dCyl, yTop - R * eb * nz - p.y);
    float dd = max(dShape, 0.0);
    float halo = exp(-dd / (0.05 * w)) * (1.0 - body) * step(0.0, dShape - 0.5);
    float pulse = 0.85 + 0.15 * sin(uTime * 5.0);
    vec3 hc = vec3(1.0, 0.85, 0.55);
    float ha = halo * uSel * 0.60 * pulse;
    vec3 pm = col * alpha + hc * ha * (1.0 - alpha);
    alpha = alpha + ha * (1.0 - alpha);
    col = pm / max(alpha, 0.0001);
    col += hc * 0.06 * uSel * body;
  }

  col += layerColor(0.0) * 0.16 * uSeal * innerBelowRim * step(-9999.0, uD.w);

  if (uReflect > 0.5) {
    float fromBottom = (h - p.y) / h;
    alpha *= 0.26 * smoothstep(0.42, 0.0, fromBottom);
  }

  alpha = clamp(alpha * uAlpha, 0.0, 1.0);
  fragColor = vec4(col * alpha, alpha);
}
