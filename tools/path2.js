const fs = require("fs");
const G = require("./hg.js");
const { NX, NY, X0, Y0, CS } = G;
const H = new Float64Array(NX * NY);
for (let i = 0; i < NX * NY; i++) H[i] = G.low[i] < 1e8 ? G.low[i] : (G.top[i] > -1e8 ? G.top[i] : -1e9);
const idx = (x, y) => y * NX + x;
const toG = (wx, wy) => [Math.floor((wx - X0) / CS), Math.floor((wy - Y0) / CS)];
const toW = (gx, gy) => [X0 + (gx + 0.5) * CS, Y0 + (gy + 0.5) * CS];
const ok = (x, y) => x >= 0 && y >= 0 && x < NX && y < NY && H[idx(x, y)] > -1e8;
const START = toG(1640, -22), END = toG(630, -2025);
const endI = idx(END[0], END[1]);
const dist = new Float64Array(NX * NY).fill(Infinity), prev = new Int32Array(NX * NY).fill(-1);
const heap = [];
const push = (d, i) => { heap.push([d, i]); let k = heap.length - 1; while (k > 0) { const p = (k - 1) >> 1; if (heap[p][0] <= heap[k][0]) break; [heap[p], heap[k]] = [heap[k], heap[p]]; k = p; } };
const pop = () => { const top = heap[0]; const last = heap.pop(); if (heap.length) { heap[0] = last; let k = 0; for (;;) { const l = 2 * k + 1, r = l + 1; let m = k; if (l < heap.length && heap[l][0] < heap[m][0]) m = l; if (r < heap.length && heap[r][0] < heap[m][0]) m = r; if (m === k) break; [heap[m], heap[k]] = [heap[k], heap[m]]; k = m; } } return top; };
const si = idx(START[0], START[1]); dist[si] = 0; push(0, si);
while (heap.length) {
  const [d, i] = pop(); if (d > dist[i]) continue;
  if (i === endI) break;
  const x = i % NX, y = (i / NX) | 0;
  for (const [dx, dy] of [[1,0],[-1,0],[0,1],[0,-1],[1,1],[1,-1],[-1,1],[-1,-1]]) {
    const nx = x + dx, ny = y + dy; if (!ok(nx, ny)) continue;
    const j = idx(nx, ny);
    const up = Math.max(0, H[j] - H[i]);
    const c = Math.hypot(dx, dy) * CS * (1 + Math.max(0, H[j]) * 0.012) + up * 40;
    if (d + c < dist[j]) { dist[j] = d + c; prev[j] = i; push(d + c, j); }
  }
}
const path = []; for (let i = endI; i >= 0; i = prev[i]) path.push(i); path.reverse();
let s = 0; const P = path.map((i, k) => { if (k) { const a = path[k - 1]; s += Math.hypot((i % NX) - (a % NX), ((i / NX) | 0) - ((a / NX) | 0)) * CS; } const [wx, wy] = toW(i % NX, (i / NX) | 0); return { wx, wy, h: H[i], s }; });
for (let k = 1; k < P.length; k++) P[k].h = Math.min(P[k].h, P[k - 1].h + 0.3);
const total = P[P.length - 1].s;
module.exports = { G, H, NX, NY, X0, Y0, CS, idx, toW, ok, path, P, total };
if (require.main === module) {
  console.log("len", total.toFixed(0), "pts", P.length);
  for (let k = 0; k < P.length; k += Math.floor(P.length / 40)) console.log(Math.round(P[k].s), P[k].wx, P[k].wy, P[k].h.toFixed(1));
  console.log("end", P[P.length - 1].wx, P[P.length - 1].wy, P[P.length - 1].h.toFixed(1));
}
