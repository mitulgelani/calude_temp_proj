// JS mirror of lib/game/vial_geom.dart (used by the preview harness)
export function geom(w, h) {
  const m = 0.13 * w, bw = w - 2 * m, R = bw / 2, cx = w / 2, t = 0.08 * bw, yTop = 0.10 * h, yBot = 0.955 * h;
  const Ri = R - t, B = [cx, yBot - t];
  const H4 = (yBot - t - (yTop + 0.09 * h)); // height for 4 units
  // inner cavity polygon (clockwise), open top closed at yTop
  const poly = [];
  const cyc = yBot - R; // circle center
  for (let i = 0; i <= 16; i++) { const a = Math.PI * i / 16; poly.push([cx + Ri * Math.cos(a), cyc + Ri * Math.sin(a)]); }
  poly.push([cx - Ri, yTop], [cx + Ri, yTop]);
  return { m, bw, R, cx, t, yTop, yBot, B, H4, poly };
}
function clipArea(poly, up, B, d) { // area of {p: dot(p-B,up) <= d}
  const f = p => (p[0] - B[0]) * up[0] + (p[1] - B[1]) * up[1] - d;
  const out = [];
  for (let i = 0; i < poly.length; i++) {
    const a = poly[i], b = poly[(i + 1) % poly.length], fa = f(a), fb = f(b);
    if (fa <= 0) out.push(a);
    if ((fa <= 0) !== (fb <= 0)) { const k = fa / (fa - fb); out.push([a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k]); }
  }
  let s = 0; for (let i = 0; i < out.length; i++) { const a = out[i], b = out[(i + 1) % out.length]; s += a[0] * b[1] - b[0] * a[1]; }
  return Math.abs(s) / 2;
}
export function surfaces(g, units /* cumulative unit counts per layer [u0,u1,u2,u3] (floats) */, up) {
  const res = [];
  for (const u of units) {
    const H = u / 4 * g.H4;
    const A = clipArea(g.poly, [0, -1], g.B, H);
    if (u <= 0.0001) { res.push(-1e5); continue; }
    if (up[0] === 0 && up[1] === -1) { res.push(H); continue; }
    let lo = -2 * g.R - 10, hi = 0; for (const p of g.poly) hi = Math.max(hi, (p[0] - g.B[0]) * up[0] + (p[1] - g.B[1]) * up[1]);
    for (let i = 0; i < 22; i++) { const mid = (lo + hi) / 2; if (clipArea(g.poly, up, g.B, mid) < A) lo = mid; else hi = mid; }
    res.push(A <= 0.01 ? -1e5 : (lo + hi) / 2);
  }
  return res;
}
