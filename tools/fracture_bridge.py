import bpy
import bmesh
import math
import os
import sys
import json
import random
from mathutils import Vector, Matrix
from mathutils.geometry import convex_hull_2d, delaunay_2d_cdt

HERE = os.path.dirname(os.path.abspath(__file__))

CONFIG = {
    "xml_dir": os.path.join(HERE, "build", "xml"),
    "parts": [
        ("hei_id2_14_brga.ydr.xml", (677.155, -1016.430, 35.593)),
        ("id2_14_brgb.ydr.xml", (498.140, -1037.365, 37.664)),
        ("id2_rd_r4_03.ydr.xml", (508.422, -1036.608, 32.383)),
        ("id2_rd_r4_03_o.ydr.xml", (506.041, -1037.028, 32.454)),
    ],
    "origin": (592.74, -1029.36, 35.0),
    "angle": 6.67,
    "s0": -27.0,
    "s1": 10.0,
    "deck_obj": os.path.join(HERE, "build", "deckcol.obj"),
    "out_dir": os.path.join(HERE, "build", "out"),
    "lua_out": os.path.join(HERE, "..", "shared", "chunks.lua"),
    "ytyp_out": os.path.join(HERE, "build", "out", "pbr_chunks.ytyp.xml"),
    "txd": "pbr_chunks",
    "chunks": 56,
    "seed": 20261208,
    "prefix": "pbr_chunk_",
    "inner_material": "pbr_inner_concrete",
    "inner_diffuse": "mh_bridgebase04new",
    "uv_scale": 4.0,
    "jitter": 0.28,
    "tilt": 0.30,
    "axis_bias": (1.0, 0.8, 0.85),
    "blast_center": (-8.45, -0.98, 0.0),
    "blast_radius": 20.0,
    "blast_weight": 2.0,
    "min_faces": 16,
    "min_volume": 1.0,
    "density": 2400.0,
    "hull_max_faces": 180,
    "col_max_faces": 600,
    "chunk_lod": 500,
    "static_lod": 650,
    "cap_link": 2.2,
    "rebar_dir": os.path.join(HERE, "build", "props", "xml"),
    "rebar_xml": "ng_proc_rebar_01a.ydr.xml",
    "rebar_edge_density": 1.4,
    "rebar_edge_max": 260,
    "rebar_edge_len": (0.5, 1.6),
    "rebar_edge_top_margin": 1.4,
    "rebar_chunk_density": 0.7,
    "rebar_chunk_max": 7,
    "rebar_chunk_len": (0.35, 1.1),
    "id": "river1",
    "remnant_w": "pbr_remnant_w",
    "remnant_e": "pbr_remnant_e",
    "deck_name": "pbr_deckcol",
    "ytyp_name": "pbr_chunks",
}


def load_site():
    if "--" not in sys.argv:
        return
    idx = sys.argv.index("--")
    if idx + 1 >= len(sys.argv):
        return
    path = sys.argv[idx + 1]
    with open(path, "r", encoding="utf-8") as f:
        site = json.load(f)
    build = site.pop("build_dir", None)
    if build:
        build = os.path.join(HERE, build)
        CONFIG["xml_dir"] = os.path.join(build, "xml")
        CONFIG["out_dir"] = os.path.join(build, "out")
        CONFIG["deck_obj"] = os.path.join(build, "deckcol.obj")
    for k, v in site.items():
        if isinstance(v, list) and k != "parts":
            v = tuple(v)
        CONFIG[k] = v
    CONFIG["parts"] = [(p[0], tuple(p[1])) for p in CONFIG["parts"]]
    CONFIG["ytyp_out"] = os.path.join(CONFIG["out_dir"], CONFIG["ytyp_name"] + ".ytyp.xml")
    if "lua_out" not in site:
        CONFIG["lua_out"] = os.path.join(HERE, "..", "shared", "chunks_%s.lua" % CONFIG["id"])


load_site()


def log(msg):
    print("[pbr] " + str(msg))
    sys.stdout.flush()


def axis_u():
    a = math.radians(CONFIG["angle"])
    return Vector((math.cos(a), math.sin(a), 0.0))


def bbox_of(bm):
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    return Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))


def bbox_volume(bm):
    if not bm.verts:
        return 0.0
    mn, mx = bbox_of(bm)
    s = mx - mn
    return max(s.x, 0.0) * max(s.y, 0.0) * max(s.z, 0.0)


def blast_weight(center):
    c = CONFIG
    d = (center - Vector(c["blast_center"])).length / c["blast_radius"]
    return 1.0 + c["blast_weight"] * math.exp(-d * d)


def priority(bm):
    mn, mx = bbox_of(bm)
    return (mx - mn).length ** 3 * blast_weight((mn + mx) * 0.5)


def chains_from_edges(edges):
    adj = {}
    for e in edges:
        a, b = e.verts
        adj.setdefault(a, []).append(b)
        adj.setdefault(b, []).append(a)
    seen = set()
    chains = []
    for v in adj:
        if v in seen:
            continue
        stack = [v]
        comp = []
        seen.add(v)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for n in adj[cur]:
                if n not in seen:
                    seen.add(n)
                    stack.append(n)
        chains.append(comp)
    return chains


def cluster_points(verts, link):
    n = len(verts)
    parent = list(range(n))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    cos = [v.co for v in verts]
    l2 = link * link
    cell = {}
    for i, c in enumerate(cos):
        key = (int(math.floor(c.x / link)), int(math.floor(c.y / link)), int(math.floor(c.z / link)))
        cell.setdefault(key, []).append(i)
    for key, idxs in cell.items():
        kx, ky, kz = key
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    other = cell.get((kx + dx, ky + dy, kz + dz))
                    if not other:
                        continue
                    for i in idxs:
                        for j in other:
                            if j <= i:
                                continue
                            if (cos[i] - cos[j]).length_squared <= l2:
                                ri, rj = find(i), find(j)
                                if ri != rj:
                                    parent[ri] = rj
    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(verts[i])
    return list(groups.values())


def plane_axes(no):
    n = no.normalized()
    ref = Vector((0.0, 0.0, 1.0)) if abs(n.z) < 0.9 else Vector((1.0, 0.0, 0.0))
    t1 = n.cross(ref).normalized()
    t2 = n.cross(t1).normalized()
    return t1, t2


def add_cap(bm, verts, co, no, facing, inner_idx, uv_layers, col_layers):
    t1, t2 = plane_axes(no)
    pts2 = []
    for v in verts:
        d = v.co - co
        pts2.append((d.dot(t1), d.dot(t2)))
    if len(pts2) < 3:
        return 0
    hull_idx = convex_hull_2d(pts2)
    if len(hull_idx) < 3:
        return 0
    poly = [pts2[i] for i in hull_idx]
    area = 0.0
    for i in range(len(poly)):
        x0, y0 = poly[i]
        x1, y1 = poly[(i + 1) % len(poly)]
        area += x0 * y1 - x1 * y0
    if abs(area) * 0.5 < 0.05:
        return 0
    res = delaunay_2d_cdt([Vector(p) for p in poly], [], [list(range(len(poly)))], 2, 1e-5)
    out_verts, out_faces = res[0], res[2]
    new_verts = [bm.verts.new(co + t1 * p.x + t2 * p.y) for p in out_verts]
    bm.verts.ensure_lookup_table()
    made = 0
    scale = CONFIG["uv_scale"]
    for f in out_faces:
        if len(f) < 3:
            continue
        fv = [new_verts[i] for i in f]
        a, b, c = fv[0].co, fv[1].co, fv[2].co
        n = (b - a).cross(c - a)
        if n.length < 1e-9:
            continue
        if n.dot(facing) < 0:
            fv.reverse()
        try:
            face = bm.faces.new(fv)
        except ValueError:
            continue
        face.material_index = inner_idx
        face.smooth = False
        for loop in face.loops:
            p = loop.vert.co
            uv = (p.dot(t1) / scale, p.dot(t2) / scale)
            for lay in uv_layers:
                loop[lay].uv = uv
            for lay in col_layers:
                loop[lay] = (1.0, 1.0, 1.0, 1.0)
        made += 1
    return made


def half(bm, co, no, keep_negative, inner_idx):
    b = bm.copy()
    geom = b.verts[:] + b.edges[:] + b.faces[:]
    res = bmesh.ops.bisect_plane(b, geom=geom, dist=1e-4, plane_co=co, plane_no=no, clear_outer=keep_negative, clear_inner=not keep_negative)
    cut = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge) and e.is_valid]
    loose = [v for v in b.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(b, geom=loose, context="VERTS")
    cut = [e for e in cut if e.is_valid]
    uv_layers = list(b.loops.layers.uv.values())
    col_layers = list(b.loops.layers.color.values()) + list(b.loops.layers.float_color.values())
    facing = no.normalized() if keep_negative else -no.normalized()
    pts = []
    seen = set()
    for e in cut:
        for v in e.verts:
            if v not in seen:
                seen.add(v)
                pts.append(v)
    for cluster in cluster_points(pts, CONFIG["cap_link"]):
        add_cap(b, cluster, co, no, facing, inner_idx, uv_layers, col_layers)
    b.normal_update()
    return b


def add_rod(bm, pts, radius, mat_idx, uv_layers, col_layers):
    sides = 5
    rings = []
    for i, p in enumerate(pts):
        if i == 0:
            d = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            d = (pts[-1] - pts[-2]).normalized()
        else:
            d = ((pts[i + 1] - pts[i]).normalized() + (pts[i] - pts[i - 1]).normalized()).normalized()
        t1, t2 = plane_axes(d)
        ring = []
        for k in range(sides):
            a = 2.0 * math.pi * k / sides
            ring.append(bm.verts.new(p + (t1 * math.cos(a) + t2 * math.sin(a)) * radius))
        rings.append(ring)
    length = 0.0
    vs = [0.0]
    for i in range(1, len(pts)):
        length += (pts[i] - pts[i - 1]).length
        vs.append(length)
    for i in range(len(rings) - 1):
        for k in range(sides):
            a, b = rings[i][k], rings[i][(k + 1) % sides]
            c, d = rings[i + 1][(k + 1) % sides], rings[i + 1][k]
            try:
                f = bm.faces.new((a, b, c, d))
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = True
            uvs = [(k / sides, vs[i] * 2.0), ((k + 1) / sides, vs[i] * 2.0), ((k + 1) / sides, vs[i + 1] * 2.0), (k / sides, vs[i + 1] * 2.0)]
            for loop, uv in zip(f.loops, uvs):
                for lay in uv_layers:
                    loop[lay].uv = uv
                for lay in col_layers:
                    loop[lay] = (1.0, 1.0, 1.0, 1.0)


def add_rebar(bm, inner_idx, rebar_idx, density, len_min, len_max, rng, max_rods, top_margin=0.0):
    uv_layers = list(bm.loops.layers.uv.values())
    col_layers = list(bm.loops.layers.color.values()) + list(bm.loops.layers.float_color.values())
    caps = [f for f in bm.faces if f.material_index == inner_idx and f.calc_area() > 1e-4]
    log("caps faces=%d area=%.2f" % (len(caps), sum(f.calc_area() for f in caps)))
    total = sum(f.calc_area() for f in caps)
    if total <= 0:
        return 0
    count = min(max_rods, int(total * density))
    weights = [f.calc_area() for f in caps]
    zlimit = None
    if top_margin > 0.0:
        zlimit = max(v.co.z for f in caps for v in f.verts) - top_margin
    made = 0
    attempts = 0
    down = Vector((0.0, 0.0, -1.0))
    while made < count and attempts < count * 8:
        attempts += 1
        f = rng.choices(caps, weights=weights)[0]
        vs = [v.co.copy() for v in f.verts]
        a, b, c = rng.random(), rng.random(), rng.random()
        s = a + b + c
        p = (vs[0] * a + vs[1 % len(vs)] * b + vs[2 % len(vs)] * c) / s
        n = f.normal.copy()
        if n.length < 0.5:
            continue
        if zlimit is not None and p.z > zlimit:
            continue
        jitter = Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(-0.3, 0.0) if zlimit is not None else rng.uniform(-0.15, 0.1)))
        d = (n + jitter).normalized()
        L = rng.uniform(len_min, len_max)
        bend = rng.uniform(0.1, 0.7)
        side = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0.0)) * rng.uniform(0.0, 0.35)
        p0 = p - n * 0.12
        p1 = p + d * (L * 0.45)
        p2 = p1 + (d * 0.6 + down * bend + side).normalized() * (L * 0.35)
        p3 = p2 + (d * 0.3 + down * (bend + 0.4) + side).normalized() * (L * 0.2)
        add_rod(bm, [p0, p1, p2, p3], rng.uniform(0.016, 0.026), rebar_idx, uv_layers, col_layers)
        made += 1
    return made


def valid(b):
    return len(b.faces) >= CONFIG["min_faces"] and bbox_volume(b) >= CONFIG["min_volume"]


def tex_name(node):
    img = getattr(node, "image", None)
    if not img:
        return ""
    return os.path.splitext(bpy.path.basename(img.filepath))[0].lower()


def mat_key(m):
    texs = []
    if m.node_tree:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE":
                texs.append((n.name, tex_name(n)))
    return (m.shader_properties.filename, tuple(sorted(texs)))


def import_parts():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    origin = Vector(CONFIG["origin"])
    src = CONFIG["xml_dir"] + os.sep
    drawable_tmpl = None
    model_tmpl = None
    models = []
    for fname, pos in CONFIG["parts"]:
        before = set(bpy.data.objects)
        r = bpy.ops.sollumz.import_assets(directory=src, files=[{"name": fname}])
        log("import %s %s" % (fname, r))
        new = set(bpy.data.objects) - before
        d = next(o for o in new if o.sollum_type == "sollumz_drawable")
        d.location = Vector(pos) - origin
        bpy.context.view_layer.update()
        ms = [o for o in new if o.sollum_type == "sollumz_drawable_model" and o.type == "MESH"]
        models.extend(ms)
        if drawable_tmpl is None:
            drawable_tmpl = d
            model_tmpl = ms[0]
    return drawable_tmpl, model_tmpl, models


def normalize_colors(me):
    attrs = list(me.color_attributes)
    base = None
    second = None
    tint = None
    for a in attrs:
        if a.name.lower().startswith("tintcolor"):
            if tint is None:
                tint = a
        elif base is None:
            base = a
        elif second is None:
            second = a
    for a in list(me.color_attributes):
        if a != base and a != tint and a != second:
            me.color_attributes.remove(a)
    if base is None:
        base = me.color_attributes.new("Color 1", "BYTE_COLOR", "CORNER")
        for d in base.data:
            d.color = (1.0, 1.0, 1.0, 1.0)
    else:
        base.name = "Color 1"
    if second is None:
        second = me.color_attributes.new("Color 2", "BYTE_COLOR", "CORNER")
        for d in second.data:
            d.color = (1.0, 1.0, 1.0, 1.0)
    else:
        second.name = "Color 2"
    if tint is None:
        tint = me.color_attributes.new("TintColor", "BYTE_COLOR", "CORNER")
        for d in tint.data:
            d.color = (1.0, 1.0, 1.0, 1.0)
    else:
        tint.name = "TintColor"
    uvs = list(me.uv_layers)
    for i, uv in enumerate(uvs):
        if not uv.name.startswith("UVMap "):
            uv.name = "UVMap %d" % i


def combine(models):
    mats = []
    keys = {}
    bm = bmesh.new()
    for o in models:
        normalize_colors(o.data)
        remap = []
        for m in o.data.materials:
            for n in m.node_tree.nodes if m and m.node_tree else []:
                if n.type == "TEX_IMAGE" and hasattr(n, "texture_properties"):
                    n.texture_properties.embedded = False
            k = mat_key(m)
            if k not in keys:
                keys[k] = len(mats)
                mats.append(m)
            remap.append(keys[k])
        tmp = bmesh.new()
        tmp.from_mesh(o.data)
        for f in tmp.faces:
            f.material_index = remap[f.material_index] if f.material_index < len(remap) else 0
        tmp.transform(o.matrix_world)
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    log("combined verts %d faces %d materials %d" % (len(bm.verts), len(bm.faces), len(mats)))
    return bm, mats


def make_rebar(mats):
    before = set(bpy.data.objects)
    bpy.ops.sollumz.import_assets(directory=CONFIG["rebar_dir"] + os.sep, files=[{"name": CONFIG["rebar_xml"]}])
    new = set(bpy.data.objects) - before
    mat = None
    for o in new:
        if o.type == "MESH" and o.sollum_type == "sollumz_drawable_model":
            for m in o.data.materials:
                if m and m.shader_properties.filename == "normal.sps":
                    mat = m
                    break
        if mat:
            break
    if mat is None:
        raise RuntimeError("rebar material not found")
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and hasattr(n, "texture_properties"):
            n.texture_properties.embedded = False
    rebar = mat.copy()
    rebar.name = "pbr_rebar"
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    mats.append(rebar)
    return len(mats) - 1


def make_inner(mats):
    base = None
    for m in mats:
        if m.shader_properties.filename in ("normal_spec.sps", "normal.sps"):
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and tex_name(n) == CONFIG["inner_diffuse"]:
                    base = m
                    break
        if base:
            break
    if base is None:
        base = next(m for m in mats if m.shader_properties.filename in ("normal_spec.sps", "normal.sps"))
    inner = base.copy()
    inner.name = CONFIG["inner_material"]
    mats.append(inner)
    return len(mats) - 1


def fracture(bm, inner_idx):
    c = CONFIG
    rng = random.Random(c["seed"])
    bias = c["axis_bias"]
    pieces = [bm]
    locked = []
    while len(pieces) + len(locked) < c["chunks"] and pieces:
        pieces.sort(key=priority, reverse=True)
        target = pieces.pop(0)
        mn, mx = bbox_of(target)
        size = mx - mn
        axis = max(range(3), key=lambda i: size[i] * bias[i])
        ok = False
        for attempt in range(14):
            co = (mn + mx) * 0.5
            co[axis] += (rng.random() - 0.5) * 2.0 * c["jitter"] * size[axis]
            no = Vector([rng.uniform(-c["tilt"], c["tilt"]) for _ in range(3)])
            no[axis] = 1.0
            no.normalize()
            a = half(target, co, no, True, inner_idx)
            b = half(target, co, no, False, inner_idx)
            if valid(a) and valid(b):
                pieces.extend([a, b])
                target.free()
                ok = True
                break
            a.free()
            b.free()
        if not ok:
            locked.append(target)
        log("pieces %d" % (len(pieces) + len(locked)))
    return pieces + locked


def hull_mesh(bm_piece, center, name):
    hb = bmesh.new()
    for v in bm_piece.verts:
        hb.verts.new(v.co - center)
    res = bmesh.ops.convex_hull(hb, input=hb.verts[:], use_existing_faces=False)
    junk = [g for g in res.get("geom_interior", []) + res.get("geom_unused", []) if isinstance(g, bmesh.types.BMVert)]
    if junk:
        bmesh.ops.delete(hb, geom=list(set(junk)), context="VERTS")
    bmesh.ops.triangulate(hb, faces=hb.faces[:])
    if len(hb.faces) > CONFIG["hull_max_faces"]:
        me = bpy.data.meshes.new(name + "_tmp")
        hb.to_mesh(me)
        hb.free()
        tmp = bpy.data.objects.new(name + "_tmp", me)
        bpy.context.scene.collection.objects.link(tmp)
        mod = tmp.modifiers.new("dec", "DECIMATE")
        mod.ratio = CONFIG["hull_max_faces"] / max(len(me.polygons), 1)
        dg = bpy.context.evaluated_depsgraph_get()
        ev = tmp.evaluated_get(dg)
        hb = bmesh.new()
        hb.from_mesh(ev.to_mesh())
        ev.to_mesh_clear()
        bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.meshes.remove(me)
        res = bmesh.ops.convex_hull(hb, input=hb.verts[:], use_existing_faces=False)
        junk = [g for g in res.get("geom_interior", []) + res.get("geom_unused", []) if isinstance(g, bmesh.types.BMVert)]
        if junk:
            bmesh.ops.delete(hb, geom=list(set(junk)), context="VERTS")
        bmesh.ops.triangulate(hb, faces=hb.faces[:])
    vol = abs(hb.calc_volume(signed=False))
    me = bpy.data.meshes.new(name)
    hb.to_mesh(me)
    hb.free()
    return me, vol


def poly_col_mesh(bm_piece, center, name):
    cb = bm_piece.copy()
    bmesh.ops.translate(cb, verts=cb.verts[:], vec=-center)
    bmesh.ops.remove_doubles(cb, verts=cb.verts[:], dist=0.04)
    bmesh.ops.dissolve_degenerate(cb, edges=cb.edges[:], dist=0.01)
    bmesh.ops.triangulate(cb, faces=cb.faces[:])
    limit = CONFIG["col_max_faces"]
    if len(cb.faces) > limit:
        me = bpy.data.meshes.new(name + "_tmp")
        cb.to_mesh(me)
        cb.free()
        tmp = bpy.data.objects.new(name + "_tmp", me)
        bpy.context.scene.collection.objects.link(tmp)
        mod = tmp.modifiers.new("dec", "DECIMATE")
        mod.ratio = limit / max(len(me.polygons), 1)
        mod.use_collapse_triangulate = True
        dg = bpy.context.evaluated_depsgraph_get()
        ev = tmp.evaluated_get(dg)
        cb = bmesh.new()
        cb.from_mesh(ev.to_mesh())
        ev.to_mesh_clear()
        bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.meshes.remove(me)
        bmesh.ops.triangulate(cb, faces=cb.faces[:])
    bad = [f for f in cb.faces if f.calc_area() < 1e-4]
    if bad:
        bmesh.ops.delete(cb, geom=bad, context="FACES_ONLY")
    loose = [v for v in cb.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(cb, geom=loose, context="VERTS")
    for f in cb.faces:
        f.material_index = 0
    me = bpy.data.meshes.new(name)
    cb.to_mesh(me)
    cb.free()
    for uvl in list(me.uv_layers):
        me.uv_layers.remove(uvl)
    for ca in list(me.color_attributes):
        me.color_attributes.remove(ca)
    return me


def append_rod_col(me, p, rebar_idx, center):
    rb = p.copy()
    other = [f for f in rb.faces if f.material_index != rebar_idx]
    if other:
        bmesh.ops.delete(rb, geom=other, context="FACES")
    if not rb.faces:
        rb.free()
        return
    bmesh.ops.translate(rb, verts=rb.verts[:], vec=-center)
    bmesh.ops.triangulate(rb, faces=rb.faces[:])
    for f in rb.faces:
        f.material_index = 0
    tmp = bpy.data.meshes.new("rodcol_tmp")
    rb.to_mesh(tmp)
    rb.free()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.from_mesh(tmp)
    for f in bm.faces:
        f.material_index = 0
    bm.to_mesh(me)
    bm.free()
    bpy.data.meshes.remove(tmp)
    for uvl in list(me.uv_layers):
        me.uv_layers.remove(uvl)
    for ca in list(me.color_attributes):
        me.color_attributes.remove(ca)


def attach_col(d, name, col_me, col_mat, apply_flag_preset):
    comp = bpy.data.objects.new(name + ".col", None)
    comp.sollum_type = "sollumz_bound_composite"
    bpy.context.scene.collection.objects.link(comp)
    comp.parent = d
    comp.location = (0, 0, 0)
    bvh = bpy.data.objects.new(name + ".bvh", None)
    bvh.sollum_type = "sollumz_bound_geometrybvh"
    bpy.context.scene.collection.objects.link(bvh)
    bvh.parent = comp
    bvh.location = (0, 0, 0)
    geom = bpy.data.objects.new(name + ".tris", col_me)
    geom.sollum_type = "sollumz_bound_poly_triangle"
    bpy.context.scene.collection.objects.link(geom)
    geom.parent = bvh
    geom.location = (0, 0, 0)
    if not col_me.materials:
        col_me.materials.append(col_mat)
    apply_flag_preset(bvh, "General (Default)")


def new_drawable(tmpl_d, tmpl_m, name, center, mesh):
    d = tmpl_d.copy()
    d.name = name
    bpy.context.scene.collection.objects.link(d)
    d.location = center
    d.rotation_euler = (0, 0, 0)
    mdl = tmpl_m.copy()
    mdl.data = mesh
    mdl.name = name + ".model"
    bpy.context.scene.collection.objects.link(mdl)
    mdl.parent = d
    mdl.matrix_parent_inverse = Matrix.Identity(4)
    mdl.location = (0, 0, 0)
    return d


def piece_mesh(p, center, name, mats):
    bmesh.ops.translate(p, verts=p.verts[:], vec=-center)
    used = sorted({f.material_index for f in p.faces})
    remap = {old: i for i, old in enumerate(used)}
    for f in p.faces:
        f.material_index = remap[f.material_index]
    me = bpy.data.meshes.new(name)
    p.to_mesh(me)
    for old in used:
        me.materials.append(mats[old])
    return me


def build_objects(tmpl_d, tmpl_m, pieces, statics, mats, inner_idx, rebar_idx):
    from bl_ext.user_default.sollumz.ybn.collision_materials import create_collision_material_from_index, collisionmats
    from bl_ext.user_default.sollumz.tools.boundhelper import apply_flag_preset
    concrete_idx = next(i for i, m in enumerate(collisionmats) if m.name == "CONCRETE")
    col_mat = create_collision_material_from_index(concrete_idx)
    rng = random.Random(CONFIG["seed"] + 7)
    pieces.sort(key=lambda p: (bbox_of(p)[0] + bbox_of(p)[1]).dot(axis_u()))
    records = []
    archetypes = []
    for i, p in enumerate(pieces, start=1):
        name = "%s%02d" % (CONFIG["prefix"], i)
        mn, mx = bbox_of(p)
        center = (mn + mx) * 0.5
        halfv = (mx - mn) * 0.5
        hull_me, vol = hull_mesh(p, center, name + ".hull")
        bpy.data.meshes.remove(hull_me)
        hull_me = poly_col_mesh(p, center, name + ".col")
        rods = add_rebar(p, inner_idx, rebar_idx, CONFIG["rebar_chunk_density"], CONFIG["rebar_chunk_len"][0], CONFIG["rebar_chunk_len"][1], rng, CONFIG["rebar_chunk_max"])
        append_rod_col(hull_me, p, rebar_idx, center)
        mn2, mx2 = bbox_of(p)
        me = piece_mesh(p, center, name, mats)
        p.free()
        d = new_drawable(tmpl_d, tmpl_m, name, center, me)
        attach_col(d, name, hull_me, col_mat, apply_flag_preset)
        log("rods %s %d" % (name, rods))
        arch_half = Vector((max(abs(mn2.x - center.x), abs(mx2.x - center.x)), max(abs(mn2.y - center.y), abs(mx2.y - center.y)), max(abs(mn2.z - center.z), abs(mx2.z - center.z))))
        mass = max(900.0, vol * CONFIG["density"])
        records.append({"model": name, "off": list(center), "half": [max(halfv.x, 0.3), max(halfv.y, 0.3), max(halfv.z, 0.3)], "mass": mass, "faces": len(me.polygons)})
        archetypes.append((name, -arch_half, arch_half, CONFIG["chunk_lod"]))
        log("built %s faces=%d vol=%.1f" % (name, len(me.polygons), vol))
    static_records = []
    for name, p in statics:
        rods = add_rebar(p, inner_idx, rebar_idx, CONFIG["rebar_edge_density"], CONFIG["rebar_edge_len"][0], CONFIG["rebar_edge_len"][1], rng, CONFIG["rebar_edge_max"], CONFIG["rebar_edge_top_margin"])
        log("rods %s %d" % (name, rods))
        mn, mx = bbox_of(p)
        center = (mn + mx) * 0.5
        halfv = (mx - mn) * 0.5
        rod_me = bpy.data.meshes.new(name + ".col")
        append_rod_col(rod_me, p, rebar_idx, center)
        me = piece_mesh(p, center, name, mats)
        p.free()
        d = new_drawable(tmpl_d, tmpl_m, name, center, me)
        if len(rod_me.polygons) > 0:
            attach_col(d, name, rod_me, col_mat, apply_flag_preset)
        log("static %s rod col tris %d" % (name, len(rod_me.polygons)))
        static_records.append({"model": name, "off": list(center)})
        archetypes.append((name, -halfv, halfv, CONFIG["static_lod"]))
        log("built static %s faces=%d" % (name, len(me.polygons)))
    return records, static_records, archetypes, col_mat


def build_deckcol(tmpl_d, tmpl_m, mats, inner_idx):
    from bl_ext.user_default.sollumz.ybn.collision_materials import create_collision_material_from_index, collisionmats
    from bl_ext.user_default.sollumz.tools.boundhelper import apply_flag_preset
    before = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=CONFIG["deck_obj"], forward_axis="Y", up_axis="Z")
    src = next(o for o in set(bpy.data.objects) - before if o.type == "MESH")
    bm = bmesh.new()
    bm.from_mesh(src.data)
    bm.transform(src.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.01)
    mn, mx = bbox_of(bm)
    center = (mn + mx) * 0.5
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=-center)
    slot_names = [m.name if m else "m0" for m in src.data.materials]
    me = bpy.data.meshes.new(CONFIG["deck_name"] + ".colmesh")
    bm.to_mesh(me)
    bm.free()
    cache = {}
    for sn in slot_names:
        idx = 0
        digits = "".join(ch for ch in sn.split(".")[0] if ch.isdigit())
        if digits:
            idx = int(digits)
        if idx >= len(collisionmats):
            idx = next(i for i, m in enumerate(collisionmats) if m.name == "CONCRETE")
        if idx not in cache:
            cache[idx] = create_collision_material_from_index(idx)
        me.materials.append(cache[idx])
    bpy.data.objects.remove(src, do_unlink=True)
    vb = bmesh.new()
    a = vb.verts.new((0.0, 0.0, -0.2))
    b = vb.verts.new((0.2, 0.0, -0.2))
    c = vb.verts.new((0.0, 0.2, -0.2))
    f = vb.faces.new((a, b, c))
    f.material_index = 0
    uv = vb.loops.layers.uv.new("UVMap 0")
    col = vb.loops.layers.color.new("Color 1")
    for loop in f.loops:
        loop[uv].uv = (0.0, 0.0)
        loop[col] = (1.0, 1.0, 1.0, 1.0)
    vme = bpy.data.meshes.new(CONFIG["deck_name"])
    vb.to_mesh(vme)
    vb.free()
    vme.materials.append(mats[inner_idx])
    name = CONFIG["deck_name"]
    d = new_drawable(tmpl_d, tmpl_m, name, center, vme)
    comp = bpy.data.objects.new(name + ".col", None)
    comp.sollum_type = "sollumz_bound_composite"
    bpy.context.scene.collection.objects.link(comp)
    comp.parent = d
    bvh = bpy.data.objects.new(name + ".bvh", None)
    bvh.sollum_type = "sollumz_bound_geometrybvh"
    bpy.context.scene.collection.objects.link(bvh)
    bvh.parent = comp
    tri = bpy.data.objects.new(name + ".tris", me)
    tri.sollum_type = "sollumz_bound_poly_triangle"
    bpy.context.scene.collection.objects.link(tri)
    tri.parent = bvh
    apply_flag_preset(bvh, "General (Default)")
    halfv = (mx - mn) * 0.5
    log("deckcol tris %d materials %s" % (len(me.polygons), sorted(cache.keys())))
    return {"model": name, "off": list(center)}, (name, -halfv, halfv, 300)


def write_ytyp(archetypes):
    items = []
    for name, mn, mx, lod in archetypes:
        r = max((mx - mn).length * 0.5, 0.5)
        has_col = True
        flags = 536870912 if has_col else 0
        phys = "<physicsDictionary>%s</physicsDictionary>" % name if has_col else "<physicsDictionary />"
        items.append('  <Item type="CBaseArchetypeDef"><lodDist value="%d" /><flags value="%d" /><specialAttribute value="0" /><bbMin x="%.4f" y="%.4f" z="%.4f" /><bbMax x="%.4f" y="%.4f" z="%.4f" /><bsCentre x="0" y="0" z="0" /><bsRadius value="%.4f" /><hdTextureDist value="150" /><name>%s</name><textureDictionary>%s</textureDictionary><clipDictionary /><drawableDictionary />%s<assetType>ASSET_TYPE_DRAWABLE</assetType><assetName>%s</assetName><extensions /></Item>' % (lod, flags, mn.x, mn.y, mn.z, mx.x, mx.y, mx.z, r, name, CONFIG["txd"], phys, name))
    xml = '<?xml version="1.0" encoding="UTF-8"?>\n<CMapTypes>\n <extensions />\n <archetypes>\n' + "\n".join(items) + '\n </archetypes>\n <name>' + CONFIG["ytyp_name"] + '</name>\n <dependencies />\n <compositeEntityTypes />\n</CMapTypes>\n'
    os.makedirs(os.path.dirname(CONFIG["ytyp_out"]), exist_ok=True)
    with open(CONFIG["ytyp_out"], "w", encoding="utf-8") as f:
        f.write(xml)


def v3(v):
    return "vector3(%.4f, %.4f, %.4f)" % (v[0], v[1], v[2])


def write_lua(records, statics, deck):
    lines = ["BridgeRaw = BridgeRaw or {}", "", "BridgeRaw['%s'] = {" % CONFIG["id"], "    chunks = {"]
    for r in records:
        lines.append("        { model = '%s', off = %s, half = %s, mass = %.1f }," % (r["model"], v3(r["off"]), v3(r["half"]), r["mass"]))
    lines.append("    },")
    lines.append("    statics = {")
    for s in statics:
        lines.append("        { model = '%s', off = %s }," % (s["model"], v3(s["off"])))
    lines.append("    },")
    lines.append("    deck = { model = '%s', off = %s }" % (deck["model"], v3(deck["off"])))
    lines.append("}")
    lua = "\n".join(lines) + "\n"
    out = os.path.abspath(CONFIG["lua_out"])
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        f.write(lua)
    with open(os.path.join(CONFIG["out_dir"], "chunks.json"), "w", encoding="utf-8") as f:
        json.dump({"chunks": records, "statics": statics, "deck": deck}, f, indent=2)


def main():
    os.makedirs(CONFIG["out_dir"], exist_ok=True)
    tmpl_d, tmpl_m, models = import_parts()
    bm, mats = combine(models)
    inner_idx = make_inner(mats)
    rebar_idx = make_rebar(mats)
    u = axis_u()
    p0 = u * CONFIG["s0"]
    p1 = u * CONFIG["s1"]
    west = half(bm, p0, u, True, inner_idx)
    rest = half(bm, p0, u, False, inner_idx)
    bm.free()
    mid = half(rest, p1, u, True, inner_idx)
    east = half(rest, p1, u, False, inner_idx)
    rest.free()
    log("west %d mid %d east %d faces" % (len(west.faces), len(mid.faces), len(east.faces)))
    pieces = fracture(mid, inner_idx)
    tmpl_d.location = (0, 0, 0)
    records, statics, archetypes, col_mat = build_objects(tmpl_d, tmpl_m, pieces, [(CONFIG["remnant_w"], west), (CONFIG["remnant_e"], east)], mats, inner_idx, rebar_idx)
    deck, deck_arch = build_deckcol(tmpl_d, tmpl_m, mats, inner_idx)
    archetypes.append(deck_arch)
    write_ytyp(archetypes)
    write_lua(records, statics, deck)
    keep_prefix = (CONFIG["prefix"], CONFIG["remnant_w"], CONFIG["remnant_e"], CONFIG["deck_name"])
    for o in list(bpy.data.objects):
        root = o
        while root.parent:
            root = root.parent
        if not root.name.startswith(keep_prefix):
            bpy.data.objects.remove(o, do_unlink=True)
    blend = os.path.join(CONFIG["out_dir"], "pbr_fracture.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.wm.open_mainfile(filepath=blend)
    r = bpy.ops.sollumz.export_assets(directory=CONFIG["out_dir"] + os.sep, direct_export=True, use_custom_settings=True, target_formats={"CWXML"}, target_versions={"GEN8"}, limit_to_selected=False, apply_transforms=False)
    log("export " + str(r))
    log("done %d chunks" % len(records))


if __name__ == "__main__":
    main()
