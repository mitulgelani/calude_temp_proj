// Independent check: every level has 4 of each colour and is solvable from scratch.
import fs from 'fs';
const { levels } = JSON.parse(fs.readFileSync('assets/levels.json'));
const CAP = 4; let bad = 0;
const key = s => s.map(v => v.join('')).sort().join('|');
for (const L of levels) {
  const st = L.v.split('|').map(s => s.toLowerCase().split(''));
  const cnt = {}; st.flat().forEach(c => cnt[c] = (cnt[c] || 0) + 1);
  if (Object.values(cnt).some(x => x !== CAP)) { bad++; console.log('count', L.n); continue; }
  // plain DFS with visited set
  const seen = new Set(); const stack = [st]; let ok = false, nodes = 0;
  while (stack.length && nodes < 2e6) {
    const s = stack.pop(); const k = key(s); if (seen.has(k)) continue; seen.add(k); nodes++;
    if (s.every(v => !v.length || (v.length === CAP && v.every(c => c === v[0])))) { ok = true; break; }
    for (let i = 0; i < s.length; i++) for (let j = 0; j < s.length; j++) {
      if (i === j || !s[i].length || s[j].length >= CAP) continue;
      const c = s[i][s[i].length - 1]; if (s[j].length && s[j][s[j].length - 1] !== c) continue;
      const t = s.map(v => v.slice()); while (t[i].length && t[i][t[i].length - 1] === c && t[j].length < CAP) t[j].push(t[i].pop()); stack.push(t);
    }
  }
  if (!ok) { bad++; console.log('unsolved', L.n); }
}
console.log(`${levels.length} levels checked, ${bad} problems`);
