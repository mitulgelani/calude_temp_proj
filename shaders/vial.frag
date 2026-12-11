#version 460 core
// LUMORA — glass vessel + glossy liquid, one draw per vial, no textures.
// Four vessel designs (test tube, potion bottle, tall column, apothecary flask)
// share one analytic outline: a cosine shoulder between neck and body plus a
// rounded bottom corner. Glass has real thickness (tinted wall, dark outer edge,
// bright inner edge, thick refracting base), the neck has lip rings, bottles get
// a cork and test tubes a jelly cap when completed.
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
uniform vec4 uGeo0;     // 32..35 margin, corner, neck, yTop      (see lib/game/vial_geom.dart)
uniform vec4 uGeo1;     // 36..39 shoulderTop, shoulderBot, fillTop, base

out vec4 fragColor;

const float PI = 3.14159265;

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
float sdBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
float g1(float x, float c, float k) { float d = (x - c) * k; return exp(-d * d); }

// half-width of the vessel at height y (neck -> cosine shoulder -> body)
float profR(float y, float rN, float R, float sTop, float sBot, out float slope) {
  slope = 0.0;
  if (sBot - sTop < 0.5 || y >= sBot) return R;
  if (y <= sTop) return rN;
  float k = (y - sTop) / (sBot - sTop);
  slope = (R - rN) * 0.5 * PI * sin(PI * k) / (sBot - sTop);
  return rN + (R - rN) * (0.5 - 0.5 * cos(PI * k));
}
float sdVessel(vec2 p, float cx, float R, float rN, float cr, float sTop, float sBot, float yB) {
  float x = abs(p.x - cx);
  if (p.y > yB - cr && x > R - cr) return length(vec2(x - (R - cr), p.y - (yB - cr))) - cr;
  float sl;
  float r = profR(p.y, rN, R, sTop, sBot, sl);
  return max((x - r) / sqrt(1.0 + sl * sl), p.y - yB);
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

// straight-alpha "over" helper
void over(inout vec3 col, inout float alpha, vec3 c, float a) {
  col = mix(col, c, a);
  alpha = mix(alpha, 1.0, a);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  float w = uSize.x;
  float h = uSize.y;
  float m = uGeo0.x * w;
  float bw = w - 2.0 * m;
  float R = 0.5 * bw;
  float cx = 0.5 * w;
  float t = 0.08 * bw;
  float tb = t * uGeo1.w;
  float yTop = uGeo0.w * h;
  float yBot = 0.955 * h;
  float rN = R * uGeo0.z;
  float cr = uGeo0.y * R;
  float sTop = uGeo1.x * h;
  float sBot = uGeo1.y * h;
  bool neck = uGeo0.z < 0.99;
  float eb = 0.26;
  float px = 0.85;

  // ---------- outline ----------
  float dOut = sdVessel(p, cx, R, rN, cr, sTop, sBot, yBot);
  float rNi = max(rN - t, (R - t) * 0.25);
  float dIn = sdVessel(p, cx, R - t, rNi, max(cr - t, 0.5), sTop, sBot, yBot - tb);
  float slope;
  float rLoc = profR(p.y, rN, R, sTop, sBot, slope);
  vec2 er = vec2((p.x - cx) / rN, (p.y - yTop) / (rN * eb));
  float frontArc = yTop + rN * eb * sqrt(max(1.0 - er.x * er.x, 0.0));
  float inRimDisk = 1.0 - smoothstep(1.0 - 1.5 / rN, 1.0, length(er));
  float above = step(yTop, p.y);
  float body = (1.0 - smoothstep(-px, px, dOut)) * max(above, inRimDisk);
  float inner = 1.0 - smoothstep(-px, px, dIn);
  float innerBelowRim = inner * smoothstep(frontArc - 1.0, frontArc + 1.0, p.y);

  float nx = clamp((p.x - cx) / max(rLoc, 1.0), -1.0, 1.0);
  float nz = sqrt(max(1.0 - nx * nx, 0.0));
  float fres = pow(1.0 - nz, 2.0);

  vec3 col = vec3(1.0);
  float alpha = 0.0;

  // ---------- glass fill behind the liquid (slightly blue, like real glass) ----------
  vec3 glassT = vec3(0.80, 0.88, 1.0);
  alpha = body * (0.08 + 0.20 * fres);
  col = glassT;
  // back of the mouth so the opening reads as round
  float mouthIn = length(vec2((p.x - cx) / rNi, (p.y - yTop) / (rNi * eb)));
  float backLip = (1.0 - smoothstep(0.80, 1.0, mouthIn)) * (1.0 - above) * smoothstep(0.55, 1.0, mouthIn);
  alpha = max(alpha, backLip * 0.25);

  // ---------- liquid ----------
  vec2 B = vec2(cx, yBot - tb);
  vec2 up = normalize(uUp);
  float s = dot(p - B, up);
  float upright = clamp(-up.y, 0.0, 1.0);
  upright = upright * upright * upright;
  float ri = R - t;
  float ell = eb * ri * upright;
  float across = dot(p - B, vec2(-up.y, up.x)) / ri;
  float nzL = sqrt(max(1.0 - clamp((p.x - cx) / ri, -1.0, 1.0) * clamp((p.x - cx) / ri, -1.0, 1.0), 0.0));
  float topD = uD.w;
  float surf = topD + uSlosh * across * R * 0.6 + sin(across * 3.0 + uTime * 2.2 + uSeed * 6.0) * 0.45 * upright;
  vec3 bottomCol = layerColor(0.0);
  float hasLiquid = step(-9999.0, topD);
  float liqCov = 0.0;

  if (topD > -9999.0) {
    float sFront = s + ell * nzL;
    float k = 3.0;
    if (sFront < uD.x) k = 0.0;
    else if (sFront < uD.y) k = 1.0;
    else if (sFront < uD.z) k = 2.0;
    vec3 base = layerColor(k);
    float kBottom = (k < 0.5) ? -999.0 : layerTop(k - 1.0);
    if (layerHidden(k) > 0.5) base = inkColor(p, s);
    if (layerHidden(0.0) > 0.5) bottomCol = vec3(0.25, 0.20, 0.45);

    // glossy cylinder shading
    float core = g1(nx, -0.10, 1.2);
    vec3 lc = base * (0.70 + 0.32 * core);
    lc *= 1.0 - 0.42 * pow(1.0 - nz, 1.5);
    lc *= 0.94 + 0.06 * clamp((s - kBottom) / max(R, 1.0), 0.0, 1.0);
    lc += mix(base, vec3(1.0), 0.6) * 0.10 * g1(nx, -0.40, 4.0);
    lc += mix(base, vec3(1.0), 0.5) * 0.22 * g1(nx, 0.82, 7.0);
    if (k > 0.5) {
      float seam = 1.0 - smoothstep(0.0, 1.5, sFront - kBottom);
      lc *= 1.0 - 0.18 * seam;
    }

    // the signature highlight: a crisp rounded white strip running down the liquid
    float aa = 1.2 / max(rLoc, 1.0);
    float strip = smoothstep(-0.66 - aa, -0.66 + aa, nx) * (1.0 - smoothstep(-0.50 - aa, -0.50 + aa, nx));
    float vfade = smoothstep(0.012 * h, 0.035 * h, surf - s) * smoothstep(max(cr, R * 0.5) * 0.35, max(cr, R * 0.5) * 0.9, s);
    lc = mix(lc, vec3(1.0), strip * vfade * 0.78 * upright);
    float strip2 = smoothstep(-0.44 - aa, -0.44 + aa, nx) * (1.0 - smoothstep(-0.39 - aa, -0.39 + aa, nx));
    lc = mix(lc, vec3(1.0), strip2 * vfade * 0.35 * upright);

    float liquidA = 1.0 - smoothstep(-px, px, s + ell * nzL - surf);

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
    liqCov = la;
    over(col, alpha, lc, la);

    // surface disk seen from slightly above
    if (ell > 0.3) {
      float sBack = s - ell * nzL;
      float onDisk = (1.0 - smoothstep(-px, px, sBack - surf)) * smoothstep(-px, px, s + ell * nzL - surf);
      vec3 tb3 = layerColor(3.0);
      if (layerHidden(3.0) > 0.5) tb3 = vec3(0.30, 0.25, 0.50);
      float v = clamp((s - surf) / max(ell * nzL, 0.5), -1.0, 1.0);
      vec3 sc = mix(tb3, vec3(1.0), 0.24) * (0.95 + 0.08 * v);
      sc += vec3(1.0) * 0.30 * exp(-pow((across + 0.42) * 2.6, 2.0) - pow((v + 0.15) * 1.8, 2.0));
      sc = mix(sc, vec3(1.0), smoothstep(0.55, 1.0, v) * 0.20);
      float sa = onDisk * inner * step(yTop - 2.0, p.y);
      over(col, alpha, sc, sa);
    }

    // completion shimmer: a soft diagonal light sweep every few seconds
    if (uSeal > 0.99) {
      float ph = fract(uTime * 0.28 + uSeed * 0.7);
      float band = (p.y - yTop) / (yBot - yTop) - nx * 0.25 - (ph * 2.2 - 0.6);
      col = mix(col, vec3(1.0), 0.30 * exp(-band * band * 90.0) * la);
    }
  }

  // ---------- glass with thickness ----------
  float wall = clamp(body - inner, 0.0, 1.0);
  float frontGlass = body * above;
  // thin film over the liquid near the edges
  over(col, alpha, glassT, frontGlass * 0.10 * fres);
  // thick base: light passing through picks up the colour of the bottom liquid
  float inBase = wall * smoothstep(yBot - tb - 1.0, yBot - tb + 1.0, p.y) * step(abs(p.x - cx), R - t * 0.5);
  vec3 baseCol = mix(glassT, mix(bottomCol, vec3(1.0), 0.35), 0.55 * hasLiquid);
  over(col, alpha, baseCol, inBase * 0.55);
  // side walls
  over(col, alpha, glassT, wall * (1.0 - inBase) * 0.34);
  // dark outer contour for definition on any background
  float outerLine = (smoothstep(-1.8, -0.6, dOut) - smoothstep(-0.3, 0.7, dOut)) * max(above, inRimDisk);
  over(col, alpha, vec3(0.10, 0.10, 0.28), outerLine * 0.38);
  // bright line on the inner face of the glass
  float innerLine = (smoothstep(-1.2, -0.2, dIn) - smoothstep(0.2, 1.4, dIn)) * above * (1.0 - smoothstep(yBot - tb - 2.0, yBot - tb + 2.0, p.y) * step(abs(p.x - cx), R - t - cr * 0.5));
  over(col, alpha, vec3(1.0), innerLine * 0.55 * (0.6 + 0.4 * fres));
  // crisp outer highlight edge
  float edgeLine = (smoothstep(-2.6, -1.6, dOut) - smoothstep(-1.4, -0.6, dOut)) * max(above, inRimDisk);
  over(col, alpha, vec3(1.0), edgeLine * 0.45);

  // ---------- mouth rim ----------
  float ro = length(vec2((p.x - cx) / (rN + 0.5), (p.y - yTop) / ((rN + 0.5) * eb)));
  float rri = length(vec2((p.x - cx) / rNi, (p.y - yTop) / (rNi * eb)));
  float ring = (1.0 - smoothstep(1.0 - 1.1 / rN, 1.0, ro)) * smoothstep(1.0, 1.0 + 1.1 / rN, rri);
  over(col, alpha, vec3(1.0), ring * mix(0.55, 0.95, above));

  // ---------- lip rings around the neck (bottles) / flare bead (tubes) ----------
  {
    float nRing = neck ? 2.0 : 1.0;
    for (int i = 0; i < 2; i++) {
      if (float(i) >= nRing) break;
      float ry = yTop + (i == 0 ? 0.010 : 0.034) * h;
      float rh = (i == 0 ? 0.011 : 0.008) * h;
      float rw = (neck ? rN : R) + t * (i == 0 ? 0.85 : 0.6);
      float dR = sdBox(p - vec2(cx, ry), vec2(rw, rh), rh);
      float ra = 1.0 - smoothstep(-px, px, dR);
      float vy = (p.y - (ry - rh)) / (2.0 * rh);
      float rx = clamp((p.x - cx) / rw, -1.0, 1.0);
      vec3 rc = glassT * (0.78 + 0.22 * (1.0 - abs(rx)));
      rc = mix(rc, vec3(1.0), 0.75 * g1(vy, 0.30, 3.2) * (1.0 - smoothstep(0.6, 1.0, abs(rx))));
      rc = mix(rc, vec3(0.12, 0.12, 0.30), 0.35 * smoothstep(0.65, 1.0, vy));
      over(col, alpha, rc, ra * 0.92);
      float rimLine = smoothstep(-1.6, -0.6, dR) - smoothstep(-0.3, 0.7, dR);
      over(col, alpha, vec3(0.10, 0.10, 0.28), rimLine * 0.35);
    }
  }

  // ---------- glass highlights following the contour ----------
  float yFade = smoothstep(yTop + 0.02 * h, yTop + 0.07 * h, p.y) * (1.0 - smoothstep(yBot - max(cr, R * 0.6) * 1.1, yBot - max(cr, R * 0.6) * 0.3, p.y));
  float hl = (0.50 * g1(nx, -0.72, 11.0) + 0.85 * g1(nx, -0.82, 32.0) + 0.30 * g1(nx, 0.76, 20.0)) * yFade;
  // shoulder catch-light
  if (neck) hl += 0.55 * g1(p.y, mix(sTop, sBot, 0.55), 1.0 / (0.03 * h)) * g1(nx, -0.55, 3.0);
  vec2 bc = vec2(cx - 0.45 * (R - cr * 0.3), yBot - max(cr, t * 2.0) * 0.55);
  hl += 0.40 * exp(-dot(p - bc, p - bc) / (0.010 * bw * bw));
  hl *= body * above;
  hl *= 1.0 - 0.55 * liqCov;
  over(col, alpha, vec3(1.0), clamp(hl, 0.0, 1.0));

  // ---------- stopper (vial complete): cork for bottles, jelly cap for tubes ----------
  if (uSeal > 0.001) {
    float drop = (1.0 - uSeal) * 0.12 * h;
    float vis = smoothstep(0.0, 0.3, uSeal);
    if (neck) {
      float ch = 0.040 * h;
      vec2 cc = vec2(cx, yTop - 0.006 * h - drop);
      float corkD = sdBox(p - cc, vec2(rN * 0.98, ch), min(0.012 * h, rN * 0.4));
      float ca = (1.0 - smoothstep(-px, px, corkD)) * vis;
      float cxn = clamp((p.x - cx) / (rN * 0.98), -1.0, 1.0);
      float vy = clamp((p.y - (cc.y - ch)) / (2.0 * ch), 0.0, 1.0);
      vec3 cork = vec3(0.86, 0.64, 0.38);
      vec2 cq = (p - cc) / max(rN, 1.0);
      float grain = vnoise(cq * vec2(6.0, 9.0) + uSeed * 20.0);
      float pores = smoothstep(0.72, 0.80, vnoise(cq * 14.0 + 3.0 + uSeed * 7.0));
      cork *= 0.90 + 0.16 * grain - 0.16 * pores;
      cork *= 0.78 + 0.30 * sqrt(max(1.0 - cxn * cxn, 0.0));
      cork = mix(cork, vec3(1.0, 0.92, 0.75), 0.45 * g1(cxn, -0.45, 4.0) * (1.0 - vy));
      cork = mix(cork, vec3(0.97, 0.82, 0.58), smoothstep(0.16, 0.0, vy) * 0.6);
      over(col, alpha, cork, ca);
      float cl = (smoothstep(-1.6, -0.6, corkD) - smoothstep(-0.3, 0.7, corkD)) * vis;
      over(col, alpha, vec3(0.35, 0.20, 0.08), cl * 0.45);
    } else {
      vec3 gem = layerColor(0.0);
      float capH = 0.030 * h;
      vec2 cc = vec2(cx, yTop - 0.010 * h - drop);
      float capD = sdBox(p - cc, vec2(R * 1.16, capH), capH * 0.95);
      vec2 kc = vec2(cx, cc.y - capH - 0.012 * h);
      float knobD = sdBox(p - kc, vec2(R * 0.50, 0.016 * h), 0.016 * h);
      float capA = (1.0 - smoothstep(-px, px, min(capD, knobD))) * vis;
      float vy = clamp((p.y - (kc.y - 0.016 * h)) / (cc.y + capH - (kc.y - 0.016 * h)), 0.0, 1.0);
      float cxn = clamp((p.x - cx) / (R * 1.16), -1.0, 1.0);
      vec3 cap = mix(mix(gem, vec3(1.0), 0.35), gem * 0.78, smoothstep(0.1, 1.0, vy));
      cap *= 1.0 - 0.25 * pow(abs(cxn), 4.0);
      cap += vec3(1.0) * 0.55 * g1(cxn, -0.50, 5.0) * (1.0 - smoothstep(0.2, 0.75, vy));
      cap = mix(cap, gem * 0.55, smoothstep(cc.y + capH - 0.008 * h, cc.y + capH, p.y) * 0.7);
      over(col, alpha, cap, capA);
      float cl = (smoothstep(-1.6, -0.6, min(capD, knobD)) - smoothstep(-0.3, 0.7, min(capD, knobD))) * vis;
      over(col, alpha, gem * 0.45, cl * 0.5);
    }
  }

  // ---------- selection glow ----------
  if (uSel > 0.001) {
    float nzN = sqrt(max(1.0 - clamp((p.x - cx) / rN, -1.0, 1.0) * clamp((p.x - cx) / rN, -1.0, 1.0), 0.0));
    float dShape = max(dOut, yTop - rN * eb * nzN - p.y);
    float dd = max(dShape, 0.0);
    float halo = exp(-dd / (0.030 * w)) * (1.0 - smoothstep(0.05 * w, min(0.11 * w, m * 0.9 + 0.02 * w), dd)) * smoothstep(0.0, 1.5, dShape);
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
