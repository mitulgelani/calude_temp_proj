// Lumora level generator. Seeded, deterministic, every level verified solvable by search.
// Usage: node tools/levelgen.mjs [count] > assets/levels.json
const CAP = 4;
const COUNT = +(process.argv[2] || 400);

function rng(seed) { let s = seed >>> 0; return () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

const key = (st) => st.map(v => v.join('')).sort().join('|');
const top = (v) => v[v.length - 1];
function runLen(v) { if (!v.length) return 0; const c = top(v); let n = 0; for (let i = v.length - 1; i >= 0 && v[i] === c; i--) n++; return n; }
const solvedVial = (v) => v.length === 0 || (v.length === CAP && v.every(c => c === v[0]));
const isSolved = (st) => st.every(solvedVial);

function moves(st) {
  const out = [];
  for (let i = 0; i < st.length; i++) {
    const a = st[i]; if (!a.length) continue;
    if (solvedVial(a)) continue;
    const r = runLen(a), c = top(a);
    let emptyDone = false;
    for (let j = 0; j < st.length; j++) {
      if (i === j) continue; const b = st[j];
      if (b.length >= CAP) continue;
      if (b.length && top(b) !== c) continue;
      if (!b.length) { if (r === a.length) continue; if (emptyDone) continue; emptyDone = true; }
      const n = Math.min(r, CAP - b.length);
      out.push([i, j, n]);
    }
  }
  return out;
}
function apply(st, [i, j, n]) { const s = st.map(v => v.slice()); for (let k = 0; k < n; k++) s[j].push(s[i].pop()); return s; }
function h(st) { // admissible-ish heuristic: color fragments
  let x = 0; const seen = {};
  for (const v of st) { let prev = null; for (const c of v) { if (c !== prev) { x++; seen[c] = (seen[c] || 0) + 1; } prev = c; } }
  return x - Object.keys(seen).length;
}
// weighted A* -> short solution (par)
function solveAstar(start, cap = 120000, w = 1.6) {
  const open = [[h(start) * w, 0, start, null]]; const seen = new Map(); seen.set(key(start), 0); let nodes = 0;
  // binary heap
  const push = (x) => { open.push(x); let i = open.length - 1; while (i > 0) { const p = (i - 1) >> 1; if (open[p][0] <= open[i][0]) break; [open[p], open[i]] = [open[i], open[p]]; i = p; } };
  const pop = () => { const r = open[0]; const l = open.pop(); if (open.length) { open[0] = l; let i = 0; for (;;) { const a = 2 * i + 1, b = a + 1; let m = i; if (a < open.length && open[a][0] < open[m][0]) m = a; if (b < open.length && open[b][0] < open[m][0]) m = b; if (m === i) break; [open[m], open[i]] = [open[i], open[m]]; i = m; } } return r; };
  open.length = 0; push([h(start) * w, 0, start, null]);
  while (open.length) {
    const [, g, st, path] = pop(); nodes++;
    if (isSolved(st)) { const p = []; for (let q = path; q; q = q.prev) p.push(q.m); return { len: g, nodes, path: p.reverse() }; }
    if (nodes > cap) return null;
    for (const m of moves(st)) { const s2 = apply(st, m); const k = key(s2); const g2 = g + 1; if (seen.has(k) && seen.get(k) <= g2) continue; seen.set(k, g2); push([g2 + w * h(s2), g2, s2, { m, prev: path }]); }
  }
  return null;
}
// naive DFS effort = how "trappy" a level is for a player who plays greedily
function dfsEffort(start, cap = 60000) {
  const seen = new Set(); let nodes = 0; let solved = false;
  const stack = [start];
  while (stack.length) {
    const st = stack.pop(); const k = key(st); if (seen.has(k)) continue; seen.add(k); nodes++;
    if (isSolved(st)) { solved = true; break; }
    if (nodes > cap) break;
    const ms = moves(st);
    for (let i = ms.length - 1; i >= 0; i--) stack.push(apply(st, ms[i]));
  }
  return solved ? nodes : cap;
}

function colorsFor(n) {
  if (n <= 4) return 3; if (n <= 9) return 4; if (n <= 19) return 5; if (n <= 34) return 6; if (n <= 54) return 7;
  if (n <= 79) return 8; if (n <= 109) return 9; if (n <= 149) return 10; if (n <= 199) return 11; return 12;
}
const SAW = [0.25, 0.4, 0.5, 0.3, 0.55, 0.65, 0.4, 0.7, 0.8, 0.97];
function hiddenFrac(n) { if (n < 25) return 0; if (n < 60) return n % 3 === 0 ? 0.45 : 0; if (n < 150) return n % 2 === 0 ? 0.6 : 0; return n % 2 === 0 ? 0.85 : (n % 5 === 0 ? 0.5 : 0); }

let forceTwo = false;
function makeLevelTwo(n) { forceTwo = true; const r = makeLevel(n); forceTwo = false; return r; }
function makeLevel(n) {
  if (n === 1) return { v: [['a', 'a', 'b', 'b'], ['b', 'b', 'a', 'a'], []], k: 2 };
  const k = colorsFor(n), r = rng(n * 7919 + 13); const cands = [];
  const oneEmpty = !forceTwo && n >= 120 && n % 10 === 0;
  for (let tries = 0; cands.length < (oneEmpty ? 3 : (k > 10 ? 6 : 10)) && tries < (oneEmpty ? 3000 : 400); tries++) {
    const units = []; for (let c = 0; c < k; c++) for (let i = 0; i < CAP; i++) units.push(String.fromCharCode(97 + c));
    for (let i = units.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [units[i], units[j]] = [units[j], units[i]]; }
    const v = []; for (let c = 0; c < k; c++) v.push(units.slice(c * CAP, c * CAP + CAP));
    if (v.some(x => x.every(c => c === x[0]))) continue;
    if (v.some(x => runLen(x) >= 3)) continue; // no free freebies at the top
    if (oneEmpty) v.push([]); else v.push([], []);
    const sol = solveAstar(v, oneEmpty ? 60000 : 120000); if (!sol) continue;
    const eff = dfsEffort(v);
    cands.push({ v, len: sol.len, eff, score: Math.log(eff + 1) + 0.06 * sol.len });
  }
  if (!cands.length) { console.error('fallback', n); return makeLevelTwo(n); }
  cands.sort((a, b) => a.score - b.score);
  const t = SAW[(n - 1) % 10]; const pick = cands[Math.min(cands.length - 1, Math.round(t * (cands.length - 1)))];
  return { ...pick, k };
}

const levels = [];
for (let n = 1; n <= COUNT; n++) {
  const L = makeLevel(n); const sol = solveAstar(L.v, 400000, 1.2) || solveAstar(L.v);
  // hidden units: everything except the top unit may be hidden (uppercase)
  const hf = hiddenFrac(n); const r = rng(n * 31 + 5);
  const vs = L.v.map(x => x.map((c, i) => (hf && i < x.length - 1 && r() < hf) ? c.toUpperCase() : c).join(''));
  levels.push({ n, v: vs.join('|'), par: sol.len, hard: n % 10 === 0 && n > 5 ? 1 : 0 });
  if (n % 25 === 0) console.error(`level ${n}: k=${L.k} par=${sol.len} eff=${L.eff}`);
}
process.stdout.write(JSON.stringify({ cap: CAP, levels }));
