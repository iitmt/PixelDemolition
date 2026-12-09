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
const SEG = 40, CAP = 90;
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
fs.rmSync(B, { recursive: true, force: true }); fs.mkdirSync(B, { recursive: true });
const TW = 256, TH = 256;
const tex = new Uint8Array(TW * TH * 2).fill(128);
for (let ty = 0; ty < TH; ty++) for (let tx = 0; tx < TW; tx++) {
  const wx = gx0 + (tx + 0.5) / TW * GW, wy = gy1 - (ty + 0.5) / TH * GH;
  let bk = 0, bd = 1e18; for (let m = 0; m < P.length; m += 2) { const dd = (P[m].wx - wx) ** 2 + (P[m].wy - wy) ** 2; if (dd < bd) { bd = dd; bk = m; } }
  const a = P[Math.max(0, bk - 6)], b = P[Math.min(P.length - 1, bk + 6)];
  let dx = b.wx - a.wx, dy = b.wy - a.wy; const l = Math.hypot(dx, dy) || 1; dx /= l; dy /= l;
  const f = Math.max(0, 1 - Math.sqrt(bd) / 90);
  const M = 30 + 30 * f;
  tex[(ty * TW + tx) * 2] = Math.round(128 + dx * M); tex[(ty * TW + tx) * 2 + 1] = Math.round(128 + dy * M);
}
const dds = Buffer.alloc(128 + (TW / 4) * (TH / 4) * 8);
dds.write("DDS ", 0); dds.writeUInt32LE(124, 4); dds.writeUInt32LE(0x81007, 8); dds.writeUInt32LE(TH, 12); dds.writeUInt32LE(TW, 16); dds.writeUInt32LE((TW / 4) * (TH / 4) * 8, 20); dds.writeUInt32LE(1, 28);
dds.writeUInt32LE(32, 76); dds.writeUInt32LE(4, 80); dds.write("DXT1", 84); dds.writeUInt32LE(0x1000, 108);
let o = 128;
for (let by = 0; by < TH / 4; by++) for (let bx = 0; bx < TW / 4; bx++) {
  let r = 0, g = 0; for (let k = 0; k < 16; k++) { const x = bx * 4 + (k & 3), y = by * 4 + (k >> 2); r += tex[(y * TW + x) * 2]; g += tex[(y * TW + x) * 2 + 1]; }
  r /= 16; g /= 16;
  const c = ((Math.round(r / 255 * 31) & 31) << 11) | ((Math.round(g / 255 * 63) & 63) << 5) | 16;
  dds.writeUInt16LE(c, o); dds.writeUInt16LE(c, o + 2); dds.writeUInt32LE(0, o + 4); o += 8;
}
const baseXml = fs.readFileSync("C:/Users/tamim/Desktop/PixelRp/dev/PixelBridgeBreak-build/dam/water.xml", "utf8");
const wq = baseXml.slice(0, baseXml.indexOf("</WaterQuads>"));
const orig = [...wq.matchAll(/<minX value="([-\d.]+)" \/>\s*<maxX value="([-\d.]+)" \/>\s*<minY value="([-\d.]+)" \/>\s*<maxY value="([-\d.]+)" \/>/g)].map(m => m.slice(1, 5).map(Number));
const hitsOrig = (x0, x1, y0, y1) => orig.some(o => x0 < o[1] && x1 > o[0] && y0 < o[3] && y1 > o[2]);
const quadsOut = [];
const fogSrc ="C:/Users/tamim/Desktop/PixelRp/dev/PixelBridgeBreak-build/dam/river/pbr_flood_fog.dds";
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
keys.forEach((k, n) => {
  const name = "pbr_flood_" + String(n + 1).padStart(2, "0");
  const cells = segs[k];
  let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, zmin = 1e9, zmax = -1e9, hmin = 1e9, smin = 1e9;
  const vmap = new Map(), verts = [], tris = [];
  const vid = (cx, cy) => { const key = cx + "," + cy; if (vmap.has(key)) return vmap.get(key); const wx = X0 + cx * CS, wy = Y0 + cy * CS, wz = cornerZ(cx, cy); verts.push([wx, wy, wz]); vmap.set(key, verts.length - 1); return verts.length - 1; };
  for (const i of cells) {
    const x = i % NX, y = (i / NX) | 0;
    const a = vid(x, y), b = vid(x + 1, y), c = vid(x + 1, y + 1), d = vid(x, y + 1);
    tris.push(a, b, c, c, d, a);
    hmin = Math.min(hmin, H[i]); smin = Math.min(smin, sOf[i]);
  }
  for (const v of verts) { x0 = Math.min(x0, v[0]); x1 = Math.max(x1, v[0]); y0 = Math.min(y0, v[1]); y1 = Math.max(y1, v[1]); zmin = Math.min(zmin, v[2]); zmax = Math.max(zmax, v[2]); }
  const px = (x0 + x1) / 2, py = (y0 + y1) / 2, pz = (zmin + zmax) / 2;
  const norm = verts.map(() => [0, 0, 0]);
  for (let t = 0; t < tris.length; t += 3) { const [A, Bv, C] = [verts[tris[t]], verts[tris[t + 1]], verts[tris[t + 2]]]; const ux = Bv[0] - A[0], uy = Bv[1] - A[1], uz = Bv[2] - A[2], vx = C[0] - A[0], vy = C[1] - A[1], vz = C[2] - A[2]; const nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx; for (const id of [tris[t], tris[t + 1], tris[t + 2]]) { norm[id][0] += nx; norm[id][1] += ny; norm[id][2] += nz; } }
  const vlines = verts.map((v, id) => { const nv = norm[id]; const l = Math.hypot(...nv) || 1; const u = (v[0] - gx0) / GW, w = (gy1 - v[1]) / GH; return `       ${f6(v[0] - px)} ${f6(v[1] - py)} ${f6(v[2] - pz)}   ${f6(nv[0] / l)} ${f6(nv[1] / l)} ${f6(nv[2] / l)}   140 26 0 255   ${f6(u)} ${f6(w)}`; });
  const ilines = []; for (let t = 0; t < tris.length; t += 24) ilines.push("       " + tris.slice(t, t + 24).join(" "));
  const hx = (x1 - x0) / 2, hy = (y1 - y0) / 2, hz = (zmax - zmin) / 2, r = Math.hypot(hx, hy, hz);
  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<Drawable>
 <Name>${name}</Name>
 <BoundingSphereCenter x="0" y="0" z="0" />
 <BoundingSphereRadius value="${f6(r)}" />
 <BoundingBoxMin x="${f6(-hx)}" y="${f6(-hy)}" z="${f6(-hz)}" />
 <BoundingBoxMax x="${f6(hx)}" y="${f6(hy)}" z="${f6(hz)}" />
 <LodDistHigh value="9998" />
 <LodDistMed value="9998" />
 <LodDistLow value="9998" />
 <LodDistVlow value="9998" />
 <FlagsHigh value="64" />
 <FlagsMed value="0" />
 <FlagsLow value="0" />
 <FlagsVlow value="0" />
 <ShaderGroup>
  <TextureDictionary>
   <Item>
    <Name>pbr_flood_fog</Name>
    <Unk32 value="128" />
    <Usage>WATERFOG</Usage>
    <UsageFlags>Y4, UNK24</UsageFlags>
    <ExtraFlags value="0" />
    <Width value="4" />
    <Height value="4" />
    <MipLevels value="1" />
    <Format>D3DFMT_DXT1</Format>
    <FileName>pbr_flood_fog.dds</FileName>
   </Item>
   <Item>
    <Name>pbr_flood_flow</Name>
    <Unk32 value="128" />
    <Usage>WATERFLOW</Usage>
    <UsageFlags>Y4, X8, X16, X64, X128, UNK24</UsageFlags>
    <ExtraFlags value="1" />
    <Width value="${TW}" />
    <Height value="${TH}" />
    <MipLevels value="1" />
    <Format>D3DFMT_DXT1</Format>
    <FileName>pbr_flood_flow.dds</FileName>
   </Item>
  </TextureDictionary>
  <Shaders>
   <Item>
    <Name>water_river</Name>
    <FileName>water_river.sps</FileName>
    <RenderBucket value="6" />
    <Parameters>
     <Item name="FlowSampler" type="Texture">
      <Name>pbr_flood_flow</Name>
     </Item>
     <Item name="FogSampler" type="Texture">
      <Name>pbr_flood_fog</Name>
     </Item>
     <Item name="SpecularFalloff" type="Vector" x="1500" y="0" z="0" w="0" />
     <Item name="SpecularIntensity" type="Vector" x="4.2" y="0" z="0" w="0" />
     <Item name="RippleScale" type="Vector" x="0.085" y="0" z="0" w="0" />
     <Item name="RippleSpeed" type="Vector" x="6.5" y="0" z="0" w="0" />
     <Item name="RippleBumpiness" type="Vector" x="1.6" y="0" z="0" w="0" />
    </Parameters>
   </Item>
  </Shaders>
 </ShaderGroup>
 <DrawableModelsHigh>
  <Item>
   <RenderMask value="255" />
   <Flags value="0" />
   <HasSkin value="0" />
   <BoneIndex value="0" />
   <Unknown1 value="0" />
   <Geometries>
    <Item>
     <ShaderIndex value="0" />
     <BoundingBoxMin x="${f6(-hx)}" y="${f6(-hy)}" z="${f6(-hz)}" w="${f6(-hx)}" />
     <BoundingBoxMax x="${f6(hx)}" y="${f6(hy)}" z="${f6(hz)}" w="${f6(hx)}" />
     <VertexBuffer>
      <Flags value="0" />
      <Layout type="GTAV1">
       <Position />
       <Normal />
       <Colour0 />
       <TexCoord0 />
      </Layout>
      <Data>
${vlines.join("\n")}
      </Data>
     </VertexBuffer>
     <IndexBuffer>
      <Data>
${ilines.join("\n")}
      </Data>
     </IndexBuffer>
    </Item>
   </Geometries>
  </Item>
 </DrawableModelsHigh>
 <Lights />
</Drawable>
`;
  fs.writeFileSync(`${B}/${name}.ydr.xml`, xml);
  fs.mkdirSync(`${B}/${name}`, { recursive: true });
  fs.writeFileSync(`${B}/${name}/pbr_flood_flow.dds`, dds);
  fs.copyFileSync(fogSrc, `${B}/${name}/pbr_flood_fog.dds`);
  arch.push(`  <Item type="CBaseArchetypeDef"><lodDist value="1500" /><flags value="0" /><specialAttribute value="0" /><bbMin x="${f6(-hx)}" y="${f6(-hy)}" z="${f6(-hz)}" /><bbMax x="${f6(hx)}" y="${f6(hy)}" z="${f6(hz)}" /><bsCentre x="0" y="0" z="0" /><bsRadius value="${f6(r)}" /><hdTextureDist value="150" /><name>${name}</name><textureDictionary /><clipDictionary /><drawableDictionary /><physicsDictionary /><assetType>ASSET_TYPE_DRAWABLE</assetType><assetName>${name}</assetName><extensions /></Item>`);
  const hide = Math.max(2.0, zmax - hmin + 1.5);
  const TOL = 3.5;
  const take = (j, mn, mx) => {
    if (j < 0 || j >= NX * NY || usedG[j] || origMask[j]) return null;
    if (segOf[j] === n) {
      if (wet[j]) { const v = lv[j]; const a = Math.min(mn, v), b = Math.max(mx, v); return b - a > TOL ? null : [a, b]; }
      return [mn, mx];
    }
    if (segOf[j] === -1 && H[j] > -1e8 && H[j] > mx + 0.5) return [mn, mx];
    return null;
  };
  for (const i of cells) {
    if (usedG[i] || !wet[i] || origMask[i]) continue;
    const x = i % NX, y = (i / NX) | 0;
    let mn = lv[i], mx = lv[i];
    let w = 1;
    while (w < 64 && x + w < NX) { const r = take(idx(x + w, y), mn, mx); if (!r) break; mn = r[0]; mx = r[1]; w++; }
    let h = 1;
    for (;;) { if (h >= 64 || y + h >= NY) break; let okr = true, rmn = mn, rmx = mx; for (let k = 0; k < w; k++) { const r = take(idx(x + k, y + h), rmn, rmx); if (!r) { okr = false; break; } rmn = r[0]; rmx = r[1]; } if (!okr) break; mn = rmn; mx = rmx; h++; }
    let sum = 0, cnt = 0;
    for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) { const j = idx(xx, yy); usedG[j] = 1; if (segOf[j] === n && wet[j]) { sum += lv[j]; cnt++; } }
    quadsOut.push([X0 + x * CS, X0 + (x + w) * CS, Y0 + y * CS, Y0 + (y + h) * CS, Math.round((sum / cnt - 0.08) * 100) / 100, n + 1]);
  }
  let dsx = 0, dsy = 0;
  { let bk = 0, bd = 1e18; for (let m = 0; m < P.length; m++) { const dd = (P[m].wx - px) ** 2 + (P[m].wy - py) ** 2; if (dd < bd) { bd = dd; bk = m; } } const a = P[Math.max(0, bk - 8)], b = P[Math.min(P.length - 1, bk + 8)]; dsx = b.wx - a.wx; dsy = b.wy - a.wy; const l = Math.hypot(dsx, dsy) || 1; dsx /= l; dsy /= l; }
  lua.push(`        { model = '${name}', pos = vector3(${px.toFixed(3)}, ${py.toFixed(3)}, ${pz.toFixed(3)}), s = ${Math.round(smin)}, hide = ${hide.toFixed(2)}, dir = vector2(${dsx.toFixed(3)}, ${dsy.toFixed(3)}), min = vector2(${x0}, ${y0}), max = vector2(${x1}, ${y1}) },`);
  console.log(name, "verts", verts.length, "tris", tris.length / 3, "s", Math.round(smin), "hide", hide.toFixed(1));
});
fs.writeFileSync(`${B}/pbr_flood.ytyp.xml`, `<?xml version="1.0" encoding="UTF-8"?>
<CMapTypes>
 <extensions />
 <archetypes>
${arch.join("\n")}
 </archetypes>
 <name>pbr_flood</name>
 <dependencies />
 <compositeEntityTypes />
</CMapTypes>
`);
const qx = quadsOut.map(q => `    <Item>
      <minX value="${q[0]}" />
      <maxX value="${q[1]}" />
      <minY value="${q[2]}" />
      <maxY value="${q[3]}" />
      <Type value="0" />
      <IsInvisible value="true" />
      <HasLimitedDepth value="false" />
      <z value="${(q[4] - 40).toFixed(2)}" />
      <a1 value="26" />
      <a2 value="26" />
      <a3 value="26" />
      <a4 value="26" />
      <NoStencil value="false" />
    </Item>
`).join("");
const wi = baseXml.indexOf("  </WaterQuads>");
fs.writeFileSync(`${RES}/data/water_dam1.xml`, baseXml.slice(0, wi) + qx + baseXml.slice(wi));
const qlua = quadsOut.map(q => `        { ${q[0]}, ${q[1]}, ${q[2]}, ${q[3]}, ${q[4].toFixed(2)}, ${q[5]} },`).join("\n");
fs.writeFileSync(`${RES}/shared/flood_dam1.lua`, `FloodData = FloodData or {}\n\nFloodData['dam1'] = {\n    length = ${Math.round(total)},\n    segments = {\n${lua.join("\n")}\n    },\n    quads = {\n${qlua}\n    }\n}\n`);
console.log("quads", quadsOut.length, "orig", orig.length);
console.log("segments", keys.length, "bbox", gx0, gx1, gy0, gy1);
