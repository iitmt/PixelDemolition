const fs = require("fs");
const { NX, NY, H, X0, Y0, CS, idx, toW, ok, path, P, total } = require("./path2.js");
const toG = (wx, wy) => [Math.floor((wx - X0) / CS), Math.floor((wy - Y0) / CS)];
const END_LEVEL = 22.0, CH_S = 900, MID_S = 1500, MID_LEVEL = 25.5;
const L900 = (() => { let k = P.findIndex(p => p.s >= CH_S); return P[k].h + 3.0; })();
const level = P.map(p => {
  if (p.s <= CH_S) return p.h + 6.5 - 3.5 * (p.s / CH_S);
  const v = p.s <= MID_S ? L900 + (MID_LEVEL - L900) * ((p.s - CH_S) / (MID_S - CH_S)) : MID_LEVEL + (END_LEVEL - MID_LEVEL) * ((p.s - MID_S) / (total - MID_S));
  return Math.max(v, p.h + 3.0);
});
for (let k = level.length - 2; k >= 0; k--) level[k] = Math.max(level[k], level[k + 1]);
const B = "C:/Users/tamim/Desktop/PixelRp/dev/PixelBridgeBreak-build/dam/river/gen";
const RES = process.argv[2];
const SEG = +(process.argv[4] || 60), CAP = 90;
const near = new Int32Array(NX * NY).fill(-1), wet = new Uint8Array(NX * NY);
const q = []; let qh = 0;
path.forEach((i, k) => { near[i] = k; wet[i] = 1; q.push(i); });
const nearestK = (k, wx, wy) => { let bk = k, bd = 1e18; for (let m = Math.max(0, k - 60); m < Math.min(P.length, k + 60); m++) { const dd = (P[m].wx - wx) ** 2 + (P[m].wy - wy) ** 2; if (dd < bd) { bd = dd; bk = m; } } return [bk, Math.sqrt(bd)]; };
while (qh < q.length) {
  const i = q[qh++]; const k = near[i]; const x = i % NX, y = (i / NX) | 0;
  for (const [dx, dy] of [[1,0],[-1,0],[0,1],[0,-1]]) {
    const nx = x + dx, ny = y + dy; if (!ok(nx, ny)) continue; const j = idx(nx, ny);
    if (wet[j]) continue;
    const [wx, wy] = toW(nx, ny);
    if (wx > 1654) continue;
    const [bk, bd] = nearestK(k, wx, wy);
    if (bd > CAP) continue;
    if (H[j] < level[bk] - 0.1) { wet[j] = 1; near[j] = bk; q.push(j); }
  }
}
const lv = new Float64Array(NX * NY).fill(NaN), sOf = new Float64Array(NX * NY);
for (let i = 0; i < NX * NY; i++) if (wet[i]) { lv[i] = level[near[i]]; sOf[i] = P[near[i]].s; }
for (let pass = 0; pass < 3; pass++) {
  const add = [];
  for (let i = 0; i < NX * NY; i++) {
    if (isNaN(lv[i])) continue;
    const x = i % NX, y = (i / NX) | 0;
    for (const [dx, dy] of [[1,0],[-1,0],[0,1],[0,-1]]) {
      const nx = x + dx, ny = y + dy; if (!ok(nx, ny)) continue; const j = idx(nx, ny);
      if (!isNaN(lv[j])) continue;
      const [wx] = toW(nx, ny); if (wx > 1654) continue;
      add.push([j, lv[i], sOf[i]]);
    }
  }
  for (const [j, l, s] of add) if (isNaN(lv[j])) { lv[j] = l; sOf[j] = s; }
}
for (let it = 0; it < 6; it++) {
  const nv = Float64Array.from(lv);
  for (let i = 0; i < NX * NY; i++) {
    if (isNaN(lv[i])) continue;
    const x = i % NX, y = (i / NX) | 0; let sum = lv[i], n = 1;
    for (const [dx, dy] of [[1,0],[-1,0],[0,1],[0,-1]]) { const nx = x + dx, ny = y + dy; if (!ok(nx, ny)) continue; const j = idx(nx, ny); if (!isNaN(lv[j])) { sum += lv[j]; n++; } }
    nv[i] = sum / n;
  }
  lv.set(nv);
}
let gx0 = 1e9, gx1 = -1e9, gy0 = 1e9, gy1 = -1e9;
for (let i = 0; i < NX * NY; i++) if (!isNaN(lv[i])) { const x = i % NX, y = (i / NX) | 0; gx0 = Math.min(gx0, X0 + x * CS); gx1 = Math.max(gx1, X0 + (x + 1) * CS); gy0 = Math.min(gy0, Y0 + y * CS); gy1 = Math.max(gy1, Y0 + (y + 1) * CS); }
const GW = gx1 - gx0, GH = gy1 - gy0;
const cornerZ = (cx, cy) => { let s = 0, n = 0; for (const [dx, dy] of [[0,0],[-1,0],[0,-1],[-1,-1]]) { const x = cx + dx, y = cy + dy; if (x < 0 || y < 0 || x >= NX || y >= NY) continue; const v = lv[idx(x, y)]; if (!isNaN(v)) { s += v; n++; } } return s / n; };
const segs = {};
for (let i = 0; i < NX * NY; i++) { if (isNaN(lv[i])) continue; const k = Math.min(Math.floor(sOf[i] / SEG), Math.floor((total - 1) / SEG)); (segs[k] = segs[k] || []).push(i); }
const baseXml = fs.readFileSync("C:/Users/tamim/Desktop/PixelRp/dev/PixelBridgeBreak-build/dam/water.xml", "utf8");
const wq = baseXml.slice(0, baseXml.indexOf("</WaterQuads>"));
const orig = [...wq.matchAll(/<minX value="([-\d.]+)" \/>\s*<maxX value="([-\d.]+)" \/>\s*<minY value="([-\d.]+)" \/>\s*<maxY value="([-\d.]+)" \/>/g)].map(m => m.slice(1, 5).map(Number));
const hitsOrig = (x0, x1, y0, y1) => orig.some(o => x0 < o[1] && x1 > o[0] && y0 < o[3] && y1 > o[2]);
const quadsOut = [];
const f6 = v => (Math.round(v * 10000) / 10000).toString();
const arch = [], lua = [];
const keys = Object.keys(segs).map(Number).sort((a, b) => a - b);
const segOf = new Int16Array(NX * NY).fill(-1);
keys.forEach((k, n) => { for (const i of segs[k]) segOf[i] = n; });
const usedG = new Uint8Array(NX * NY);
const origMask = new Uint8Array(NX * NY);
for (const o of orig) {
  const gx0 = Math.max(0, Math.floor((o[0] - X0) / CS)), gx1 = Math.min(NX - 1, Math.ceil((o[1] - X0) / CS) - 1);
  const gy0 = Math.max(0, Math.floor((o[2] - Y0) / CS)), gy1 = Math.min(NY - 1, Math.ceil((o[3] - Y0) / CS) - 1);
  for (let y = gy0; y <= gy1; y++) for (let x = gx0; x <= gx1; x++) origMask[y * NX + x] = 1;
}
const EXPAND = process.argv[5] === "1";
const MINA = +(process.argv[6] || 24);
const TOL = +(process.argv[3] || 2.0), MAXC = 64;
keys.forEach((k, n) => {
  const cells = segs[k];
  let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, smin = 1e9, lsum = 0;
  for (const i of cells) {
    const x = i % NX, y = (i / NX) | 0;
    x0 = Math.min(x0, X0 + x * CS); x1 = Math.max(x1, X0 + (x + 1) * CS); y0 = Math.min(y0, Y0 + y * CS); y1 = Math.max(y1, Y0 + (y + 1) * CS);
    smin = Math.min(smin, sOf[i]); lsum += lv[i];
  }
  const px = (x0 + x1) / 2, py = (y0 + y1) / 2, pz = lsum / cells.length;
  const take = (j, mn, mx) => {
    if (j < 0 || j >= NX * NY || usedG[j] || origMask[j]) return null;
    if (segOf[j] === n) {
      if (wet[j] && !isNaN(lv[j])) { const v = lv[j]; const a = Math.min(mn, v), b = Math.max(mx, v); return b - a > TOL ? null : [a, b]; }
      return H[j] > -1e8 && (H[j] > mx + 0.5 || (EXPAND && H[j] < mn - 0.3)) ? [mn, mx] : null;
    }
    if (segOf[j] === -1 && H[j] > -1e8 && (H[j] > mx + 0.5 || (EXPAND && H[j] < mn - 0.3))) return [mn, mx];
    return null;
  };
  for (const i of cells) {
    if (usedG[i] || origMask[i] || !wet[i]) continue;
    const x = i % NX, y = (i / NX) | 0;
    let mn = lv[i], mx = lv[i], w = 1;
    while (w < MAXC && x + w < NX) { const r = take(idx(x + w, y), mn, mx); if (!r) break; mn = r[0]; mx = r[1]; w++; }
    let h = 1;
    for (;;) { if (h >= MAXC || y + h >= NY) break; let okr = true, rmn = mn, rmx = mx; for (let q = 0; q < w; q++) { const r = take(idx(x + q, y + h), rmn, rmx); if (!r) { okr = false; break; } rmn = r[0]; rmx = r[1]; } if (!okr) break; mn = rmn; mx = rmx; h++; }
    let sum = 0, cnt = 0, low = 1e9;
    for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) { const j = idx(xx, yy); usedG[j] = 1; if (segOf[j] === n && wet[j]) { sum += lv[j]; cnt++; if (H[j] > -1e8) low = Math.min(low, H[j]); } }
    const L = sum / cnt;
    if (low > 1e8) low = L - 6;
    if (w * h * CS * CS < MINA) continue;
    quadsOut.push([X0 + x * CS, X0 + (x + w) * CS, Y0 + y * CS, Y0 + (y + h) * CS, Math.round(L * 100) / 100, n + 1, Math.round(Math.min(low, L) * 100) / 100 - 3]);
  }
  let dsx = 0, dsy = 0;
  { let bk = 0, bd = 1e18; for (let m = 0; m < P.length; m++) { const dd = (P[m].wx - px) ** 2 + (P[m].wy - py) ** 2; if (dd < bd) { bd = dd; bk = m; } } const a = P[Math.max(0, bk - 8)], b = P[Math.min(P.length - 1, bk + 8)]; dsx = b.wx - a.wx; dsy = b.wy - a.wy; const l = Math.hypot(dsx, dsy) || 1; dsx /= l; dsy /= l; }
  lua.push(`        { pos = vector3(${px.toFixed(3)}, ${py.toFixed(3)}, ${pz.toFixed(3)}), s = ${Math.round(smin)}, dir = vector2(${dsx.toFixed(3)}, ${dsy.toFixed(3)}), min = vector2(${x0}, ${y0}), max = vector2(${x1}, ${y1}) },`);
});
const qx = quadsOut.map(q => `    <Item>
      <minX value="${q[0]}" />
      <maxX value="${q[1]}" />
      <minY value="${q[2]}" />
      <maxY value="${q[3]}" />
      <Type value="0" />
      <IsInvisible value="false" />
      <HasLimitedDepth value="false" />
      <z value="${q[6].toFixed(2)}" />
      <a1 value="26" />
      <a2 value="26" />
      <a3 value="26" />
      <a4 value="26" />
      <NoStencil value="false" />
    </Item>
`).join("");
const wi = baseXml.indexOf("  </WaterQuads>");
fs.writeFileSync(`${RES}/data/water_dam1.xml`, baseXml.slice(0, wi) + qx + baseXml.slice(wi));
const qlua = quadsOut.map(q => `        { ${q[0]}, ${q[1]}, ${q[2]}, ${q[3]}, ${q[4].toFixed(2)}, ${q[5]}, ${q[6].toFixed(2)} },`).join("\n");
fs.writeFileSync(`${RES}/shared/flood_dam1.lua`, `FloodData = FloodData or {}\n\nFloodData['dam1'] = {\n    length = ${Math.round(total)},\n    segments = {\n${lua.join("\n")}\n    },\n    quads = {\n${qlua}\n    }\n}\n`);
console.log("quads", quadsOut.length, "segments", keys.length);
