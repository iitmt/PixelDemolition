import os
import sys
import math
import json
import random
import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fracture_bridge as fb

C = fb.CONFIG
log = fb.log


def hole_frame(bm):
    tree = BVHTree.FromBMesh(bm)
    h = math.radians(C["hole_heading"])
    base = Vector((-math.sin(h), math.cos(h), 0.0))
    o = Vector((0.0, 0.0, C["hole_z"]))
    best = None
    for k in range(-12, 13):
        a = math.radians(k * 2.5)
        d = Vector((base.x * math.cos(a) - base.y * math.sin(a), base.x * math.sin(a) + base.y * math.cos(a), 0.0))
        loc, no, idx, dist = tree.ray_cast(o, d, C["hole_search"])
        if loc is not None and (best is None or dist < best[3]):
            best = (loc, no, d, dist)
    if best is None:
        raise RuntimeError("no facade found from origin")
    loc, no, d, dist = best
    n = Vector((no.x, no.y, 0.0))
    if n.length < 1e-4:
        n = Vector((d.x, d.y, 0.0))
    n.normalize()
    if n.dot(d) < 0:
        n = -n
    u = Vector((0.0, 0.0, 1.0)).cross(n).normalized()
    log("facade hit dist=%.2f at %s normal %s" % (dist, tuple(round(x, 3) for x in loc), tuple(round(x, 3) for x in n)))
    loc2, no2, idx2, dist2 = tree.ray_cast(o, n, C["hole_search"])
    if loc2 is not None and abs(Vector((no2.x, no2.y, 0.0)).normalized().dot(n)) > 0.9:
        loc = loc2
        log("centered on facade dist=%.2f at %s" % (dist2, tuple(round(x, 3) for x in loc)))
    return Vector((loc.x, loc.y, C["hole_z"])), n, u


def local(p, P, N, U):
    q = p - P
    return q.dot(U), q.z, q.dot(N)


def region_faces(bm, P, N, U, pad):
    W, H, D = C["hole_w"] * 0.5 + pad, C["hole_h"] * 0.5 + pad, C["hole_depth"] + pad
    out = []
    for f in bm.faces:
        amin = bmin = dmin = 1e9
        amax = bmax = dmax = -1e9
        for v in f.verts:
            a, b, d = local(v.co, P, N, U)
            amin, amax = min(amin, a), max(amax, a)
            bmin, bmax = min(bmin, b), max(bmax, b)
            dmin, dmax = min(dmin, d), max(dmax, d)
        if amax >= -W and amin <= W and bmax >= -H and bmin <= H and dmax >= -D and dmin <= D:
            out.append(f)
    return out


def subdivide(bm, P, N, U):
    step = C["cut_step"]
    W, H = C["hole_w"] * 0.5 + 1.2, C["hole_h"] * 0.5 + 1.2
    planes = []
    k = -W
    while k <= W:
        planes.append((P + U * k, U))
        k += step
    k = -H
    while k <= H:
        planes.append((P + Vector((0.0, 0.0, k)), Vector((0.0, 0.0, 1.0))))
        k += step
    for co, no in planes:
        faces = region_faces(bm, P, N, U, 1.3)
        if not faces:
            continue
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-4, plane_co=co, plane_no=no, clear_outer=False, clear_inner=False)
    log("subdivided region, faces now %d" % len(bm.faces))


def blob(rng):
    ph = [rng.uniform(0, math.pi * 2) for _ in range(4)]
    amp = [0.16, 0.11, 0.07, 0.05]
    frq = [3, 5, 8, 13]

    def limit(theta):
        return 1.0 + sum(a * math.sin(f * theta + p) for a, f, p in zip(amp, frq, ph))
    return limit


def inside(c, P, N, U, limit, rng):
    a, b, d = local(c, P, N, U)
    if abs(d) > C["hole_depth"]:
        return False
    x = a / (C["hole_w"] * 0.5)
    y = b / (C["hole_h"] * 0.5)
    r = math.hypot(x, y)
    return r < limit(math.atan2(y, x)) + rng.uniform(-0.06, 0.06)


def build_rim(bm, P, N, U, limit, inner_idx):
    rim = []
    for e in bm.edges:
        if not e.is_boundary:
            continue
        m = (e.verts[0].co + e.verts[1].co) * 0.5
        a, b, d = local(m, P, N, U)
        if abs(d) > C["hole_depth"] + 0.5:
            continue
        x = a / (C["hole_w"] * 0.5)
        y = b / (C["hole_h"] * 0.5)
        if math.hypot(x, y) < limit(math.atan2(y, x)) * 1.35:
            rim.append(e)
    if not rim:
        log("no rim edges")
        return 0
    res = bmesh.ops.extrude_edge_only(bm, edges=rim)
    nv = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
    nf = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
    rng = random.Random(C["hole_seed"] + 3)
    t = C["wall_thick"]
    mid = C.get("hole_mid")
    for v in nv:
        jit = U * rng.uniform(-0.07, 0.07) + Vector((0.0, 0.0, rng.uniform(-0.06, 0.06)))
        if mid is None:
            v.co = v.co - N * (t + rng.uniform(-0.12, 0.18)) + jit
        else:
            d = (v.co - P).dot(N)
            over = C.get("hole_overlap", 0.35) + rng.uniform(0.0, 0.25)
            target = mid + over if d < mid else mid - over
            v.co = v.co + N * (target - d) + U * rng.uniform(-0.18, 0.18) + Vector((0.0, 0.0, rng.uniform(-0.18, 0.18)))
    uv_layers = list(bm.loops.layers.uv.values())
    col_layers = list(bm.loops.layers.color.values()) + list(bm.loops.layers.float_color.values())
    scale = C["uv_scale"]
    flip = []
    for f in nf:
        f.material_index = inner_idx
        f.smooth = False
        f.normal_update()
        c = f.calc_center_median()
        axis = P + N * (c - P).dot(N)
        radial = axis - c
        if f.normal.dot(radial) < 0:
            flip.append(f)
    if flip:
        bmesh.ops.reverse_faces(bm, faces=flip)
    for f in nf:
        for loop in f.loops:
            a, b, d = local(loop.vert.co, P, N, U)
            uv = ((a + d) / scale, b / scale)
            for lay in uv_layers:
                loop[lay].uv = uv
            for lay in col_layers:
                loop[lay] = (0.55, 0.55, 0.55, 1.0)
    log("rim faces %d" % len(nf))
    return len(nf)


def debris_pieces(debris, P, N, U):
    cols = max(2, int(round(C["hole_w"] / C["piece_size"])))
    rows = max(2, int(round(C["hole_h"] / C["piece_size"])))
    rng = random.Random(C["seed"])
    cw = C["hole_w"] / cols
    ch = C["hole_h"] / rows
    off = {(i, j): (rng.uniform(-0.3, 0.3) * cw, rng.uniform(-0.3, 0.3) * ch) for i in range(cols + 2) for j in range(rows + 2)}
    groups = {}
    debris.faces.ensure_lookup_table()
    for f in debris.faces:
        a, b, d = local(f.calc_center_median(), P, N, U)
        i = int(math.floor((a + C["hole_w"] * 0.5) / cw))
        j = int(math.floor((b + C["hole_h"] * 0.5) / ch))
        i = max(0, min(cols - 1, i))
        j = max(0, min(rows - 1, j))
        ox, oy = off[(i, j)]
        i2 = max(0, min(cols - 1, int(math.floor((a + ox + C["hole_w"] * 0.5) / cw))))
        j2 = max(0, min(rows - 1, int(math.floor((b + oy + C["hole_h"] * 0.5) / ch))))
        groups.setdefault((i2, j2), []).append(f.index)
    pieces = []
    for key, idxs in groups.items():
        keep = set(idxs)
        p = debris.copy()
        p.faces.ensure_lookup_table()
        drop = [f for f in p.faces if f.index not in keep]
        if drop:
            bmesh.ops.delete(p, geom=drop, context="FACES")
        loose = [v for v in p.verts if not v.link_faces]
        if loose:
            bmesh.ops.delete(p, geom=loose, context="VERTS")
        if len(p.faces) < 2:
            p.free()
            continue
        bmesh.ops.solidify(p, geom=p.faces[:], thickness=C["piece_thick"])
        bmesh.ops.remove_doubles(p, verts=p.verts[:], dist=0.005)
        p.normal_update()
        if fb.bbox_volume(p) < 0.002:
            p.free()
            continue
        pieces.append(p)
    log("debris pieces %d" % len(pieces))
    return pieces


def write_ytyp(archetypes, statics):
    items = []
    for name, mn, mx, lod in archetypes:
        r = max((mx - mn).length * 0.5, 0.5)
        has_col = name not in statics
        flags = 536870912 if has_col else 0
        phys = "<physicsDictionary>%s</physicsDictionary>" % name if has_col else "<physicsDictionary />"
        items.append('  <Item type="CBaseArchetypeDef"><lodDist value="%d" /><flags value="%d" /><specialAttribute value="0" /><bbMin x="%.4f" y="%.4f" z="%.4f" /><bbMax x="%.4f" y="%.4f" z="%.4f" /><bsCentre x="0" y="0" z="0" /><bsRadius value="%.4f" /><hdTextureDist value="150" /><name>%s</name><textureDictionary>%s</textureDictionary><clipDictionary /><drawableDictionary />%s<assetType>ASSET_TYPE_DRAWABLE</assetType><assetName>%s</assetName><extensions /></Item>' % (lod, flags, mn.x, mn.y, mn.z, mx.x, mx.y, mx.z, r, name, C["txd"], phys, name))
    xml = '<?xml version="1.0" encoding="UTF-8"?>\n<CMapTypes>\n <extensions />\n <archetypes>\n' + "\n".join(items) + '\n </archetypes>\n <name>' + C["ytyp_name"] + '</name>\n <dependencies />\n <compositeEntityTypes />\n</CMapTypes>\n'
    os.makedirs(os.path.dirname(C["ytyp_out"]), exist_ok=True)
    with open(C["ytyp_out"], "w", encoding="utf-8") as f:
        f.write(xml)


def write_lua(records, statics, frame, deck):
    lines = ["BridgeRaw = BridgeRaw or {}", "", "BridgeRaw['%s'] = {" % C["id"], "    chunks = {"]
    for r in records:
        lines.append("        { model = '%s', off = %s, half = %s, mass = %.1f }," % (r["model"], fb.v3(r["off"]), fb.v3(r["half"]), r["mass"]))
    lines.append("    },")
    lines.append("    statics = {")
    for s in statics:
        lines.append("        { model = '%s', off = %s }," % (s["model"], fb.v3(s["off"])))
    lines.append("    },")
    P, N, U = frame
    if deck:
        lines.append("    deck = { model = '%s', off = %s }," % (deck["model"], fb.v3(deck["off"])))
    lines.append("    hole = { center = %s, normal = %s, width = %.2f, height = %.2f }" % (fb.v3(P), fb.v3(N), C["hole_w"], C["hole_h"]))
    lines.append("}")
    out = os.path.abspath(C["lua_out"])
    with open(out, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    with open(os.path.join(C["out_dir"], "hole.json"), "w", encoding="utf-8") as f:
        o = Vector(C["origin"])
        json.dump({"center": list(P + o), "normal": list(N), "u": list(U), "width": C["hole_w"], "height": C["hole_h"], "depth": C["hole_depth"]}, f, indent=2)


def main():
    os.makedirs(C["out_dir"], exist_ok=True)
    tmpl_d, tmpl_m, models = fb.import_parts()
    bm, mats = fb.combine(models)
    inner_idx = fb.make_inner(mats)
    rebar_idx = fb.make_rebar(mats)
    P, N, U = hole_frame(bm)
    subdivide(bm, P, N, U)
    rng = random.Random(C["hole_seed"])
    limit = blob(rng)
    bm.faces.ensure_lookup_table()
    cut = [f.index for f in bm.faces if inside(f.calc_center_median(), P, N, U, limit, rng)]
    log("hole faces %d" % len(cut))
    debris = bm.copy()
    debris.faces.ensure_lookup_table()
    keep = set(cut)
    drop = [f for f in debris.faces if f.index not in keep]
    bmesh.ops.delete(debris, geom=drop, context="FACES")
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in cut], context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    build_rim(bm, P, N, U, limit, inner_idx)
    bm.normal_update()
    pieces = debris_pieces(debris, P, N, U)
    debris.free()
    tmpl_d.location = (0, 0, 0)
    records, statics, archetypes, col_mat = fb.build_objects(tmpl_d, tmpl_m, pieces, [(C["remnant_w"], bm)], mats, inner_idx, rebar_idx)
    deck = None
    if os.path.exists(C["deck_obj"]):
        deck, deck_arch = fb.build_deckcol(tmpl_d, tmpl_m, mats, inner_idx)
        ref = Vector(C["deck_ref"]) - Vector(C["origin"])
        deck["off"] = [deck["off"][0] + ref.x, deck["off"][1] + ref.y, deck["off"][2] + ref.z]
        d_obj = bpy.data.objects.get(C["deck_name"])
        if d_obj:
            d_obj.location = Vector(d_obj.location) + ref
        archetypes.append(deck_arch)
    write_ytyp(archetypes, {C["remnant_w"]})
    write_lua(records, statics, (P, N, U), deck)
    keep_prefix = (C["prefix"], C["remnant_w"], C["deck_name"])
    for o in list(bpy.data.objects):
        root = o
        while root.parent:
            root = root.parent
        if not root.name.startswith(keep_prefix):
            bpy.data.objects.remove(o, do_unlink=True)
    blend = os.path.join(C["out_dir"], "pbr_box.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.wm.open_mainfile(filepath=blend)
    r = bpy.ops.sollumz.export_assets(directory=C["out_dir"] + os.sep, direct_export=True, use_custom_settings=True, target_formats={"CWXML"}, target_versions={"GEN8"}, limit_to_selected=False, apply_transforms=False)
    log("export " + str(r))
    log("done %d chunks" % len(records))


if __name__ == "__main__":
    main()
