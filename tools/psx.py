"""PSX versions of every model: few triangles, small pixel textures, one mesh per pickup.

While armor.py, powers.py and make_character.py build the detailed models, they also call the
small functions here to note a simple shape for each part. run() then paints the look of the
detailed model onto the simple one and cuts it into pieces a player can pick up.
"""
import math
from contextlib import contextmanager

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TAU = 2 * math.pi
SIZES = {"body": 256, "sticks": 256, "leather": 256, "trash": 256, "gun": 64}
entries, state = [], {"group": None, "mute": 0}
g = None


@contextmanager
def mute():
    """Parts built inside this are only painted on, they get no shape of their own."""
    state["mute"] += 1
    yield
    state["mute"] -= 1


def note(name, verts, faces, uvs, weights, target=None, under=False, flat=False, density=1.0, piece=None):
    if state["mute"] or not faces:
        return
    if weights and isinstance(weights[0], tuple):
        weights = [weights] * len(verts)
    entries.append(dict(group=state["group"], name=name, verts=[Vector(v) for v in verts], faces=[tuple(f) for f in faces],
                        uvs=uvs, weights=weights, target=target, under=under, flat=flat, density=density, piece=piece, project=False))


def grid(rows, closed):
    """Faces and flat texture layout, in metres, for rows of points."""
    n, faces, uvs = len(rows[0]), [], []
    down = np.concatenate([[0], np.cumsum([np.mean([(a - b).length for a, b in zip(r, q)]) for r, q in zip(rows, rows[1:])])])
    widest = max(rows, key=lambda r: sum((a - b).length for a, b in zip(r, r[1:])))
    ring = widest + widest[:1] if closed else widest
    along = np.concatenate([[0], np.cumsum([(a - b).length for a, b in zip(ring, ring[1:])])])
    for k in range(len(rows) - 1):
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            faces.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
            uvs += [(along[i], down[k]), (along[i + 1], down[k]), (along[i + 1], down[k + 1]), (along[i], down[k + 1])]
    return faces, uvs


def outward(verts, faces, uvs, out):
    """Turns the faces so they look away from the body. out(point) says which way that is."""
    turned, layout_, at = [], [], 0
    for f in faces:
        uv, pts = uvs[at:at + len(f)], [verts[i] for i in f]
        at += len(f)
        n = sum(((pts[i] - pts[0]).cross(pts[i + 1] - pts[0]) for i in range(1, len(f) - 1)), Vector())
        flip = n.dot(out(sum(pts, Vector()) / len(pts))) < 0
        turned.append(f[::-1] if flip else f)
        layout_ += uv[::-1] if flip else uv
    return turned, layout_


def fan(points):
    """Texture layout of a flat cap."""
    c = sum(points, Vector()) / len(points)
    x = (points[0] - c).normalized()
    y = x.cross((points[1] - c).normalized()).normalized().cross(x)
    return [((p - c).dot(x) + 50, (p - c).dot(y) + 50) for p in points]


def simplify(pts, radii, tol):
    keep, todo = {0, len(pts) - 1}, [(0, len(pts) - 1)]
    while todo:
        a, b = todo.pop()
        if b - a < 2:
            continue
        line, worst, at = pts[b] - pts[a], 0, None
        for i in range(a + 1, b):
            t = min(max((pts[i] - pts[a]).dot(line) / max(line.length_squared, 1e-9), 0), 1)
            off = (pts[i] - pts[a].lerp(pts[b], t)).length + abs(radii[i] - radii[a] * (1 - t) - radii[b] * t)
            if off > worst:
                worst, at = off, i
        if worst > tol:
            keep.add(at)
            todo += [(a, at), (at, b)]
    order = sorted(keep)
    return [pts[i] for i in order], [radii[i] for i in order]


def rod(pts, radii, weights):
    biggest = max(radii)
    if state["mute"] or biggest < 0.0075 or weights is None:
        return
    pts = [Vector(p) for p in pts]
    if len(pts) > 6 and biggest < 0.02:
        return ribbon(pts, biggest * 2.2, weights, False)
    pts, radii = simplify(pts, list(radii), 0.012)
    sides = 3 if biggest < 0.03 else 5 if biggest < 0.045 else 7
    grow = 1 + 0.6 * (1 / math.cos(math.pi / sides) - 1) if sides > 3 else 1.25
    v, _ = g.tube(pts, [r * grow for r in radii], sides)
    rows = [v[k * sides:(k + 1) * sides] for k in range(len(pts))]
    faces, uvs = grid(rows, True)
    for k, row in ((0, rows[0]), (len(rows) - 1, rows[-1])):
        if (k or biggest > 0.03) and radii[k] > 0.006:
            loop = tuple(range(k * sides, (k + 1) * sides))
            faces.append(loop if k else loop[::-1])
            uvs += fan(row if k else row[::-1])
    note("rod", v, faces, uvs, weights, flat=sides == 3)


def ribbon(path, width, weights, closed, count=None):
    """A flat strip along a path, for ropes and straps."""
    if state["mute"]:
        return
    path = [Vector(p) for p in path]
    mid = sum(path, Vector()) / len(path)
    if closed:
        n = count or 10
        length = np.concatenate([[0], np.cumsum([(path[(i + 1) % len(path)] - p).length for i, p in enumerate(path)])])
        pts = [path[int(np.searchsorted(length, length[-1] * i / n, "right") - 1) % len(path)] for i in range(n)]
        pts = [mid + (p - mid) * (1 + 0.6 * (1 / math.cos(math.pi / n) - 1)) for p in pts]
    else:
        pts, _ = simplify(path, [0] * len(path), 0.014)
        n = len(pts)
    top, bottom = [], []
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if closed or i else p
        b = pts[(i + 1) % n] if closed or i < n - 1 else p
        d = (b - a).normalized()
        out = p - mid
        out = (out - d * out.dot(d)).normalized()
        side = d.cross(out).normalized() * width / 2
        p = p + out * width * 0.32
        top.append(p + side)
        bottom.append(p - side)
    faces, uvs = outward(bottom + top, *grid([bottom, top], closed), lambda p: p - mid)
    note("ribbon", bottom + top, faces, uvs, weights, density=1.15)


def sheet(name, place, weights, closed, nu, nv, middle, density=1.0):
    """A curved plate or band. place(v, u) gives its outer surface, middle(v) the bone line inside it."""
    rows = [[place(k / (nv - 1), i / (nu if closed else nu - 1)) for i in range(nu)] for k in range(nv)]
    if closed:
        grow = 0.6 * (1 / math.cos(math.pi / nu) - 1)
        rows = [[p + (p - sum(r, Vector()) / nu) * grow for p in r] for r in rows]
    verts = [p for r in rows for p in r]
    faces, uvs = outward(verts, *grid(rows, closed), lambda p: p - middle(0).lerp(middle(1), 0.5))
    note(name, verts, faces, uvs, weights, density=density)


def blob(rows, weights):
    faces, uvs = grid(rows, True)
    n, last = len(rows[0]), (len(rows) - 1) * len(rows[0])
    faces += [tuple(reversed(range(n))), tuple(range(last, last + n))]
    note("blob", [p for r in rows for p in r], faces, uvs + fan(rows[0][::-1]) + fan(rows[-1]), weights)


def cup(name, rows, weights):
    """Rings of points closed with a flat lid, for helmets and pots."""
    faces, uvs = grid(rows, True)
    n = len(rows[0])
    faces.append(tuple(range((len(rows) - 1) * n, len(rows) * n)))
    note(name, [p for r in rows for p in r], faces, uvs + fan(rows[-1]), weights, density=1.6)


def slab(name, ring, thick, weight_of):
    """A flat sole under a foot, cut down to eight corners."""
    mid = sum(ring, Vector((0, 0))) / len(ring)
    corners = [max(ring, key=lambda p: (p - mid).dot(Vector((math.cos(a), math.sin(a))))) for a in (TAU * (i + 0.5) / 8 for i in range(8))]
    corners = [p for i, p in enumerate(corners) if p != corners[i - 1]]
    rows = [[Vector((p.x, p.y, z)) for p in corners] for z in (-thick, 0.006)]
    faces, uvs = grid(rows, True)
    n = len(corners)
    faces += [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    verts = rows[0] + rows[1]
    note(name, verts, faces, uvs + fan(rows[0][::-1]) + fan(rows[1]), [weight_of(v) for v in verts])


def box_layout(verts, faces):
    uvs = []
    for f in faces:
        n = (verts[f[1]] - verts[f[0]]).cross(verts[f[2]] - verts[f[0]])
        axis = max(range(3), key=lambda k: abs(n[k]))
        shift = 10 * (axis * 2 + (n[axis] > 0)) + (100 if verts[f[0]].x > 0 else 0)
        a, b = [k for k in range(3) if k != axis]
        uvs += [(verts[i][a] + shift, verts[i][b]) for i in f]
    return uvs


# ------------------------------------------------------------------- finishing
def decimated(e):
    obj = g.skinned("temporary", e["verts"], e["faces"], e["weights"], [], e["uvs"])
    obj.modifiers.clear()
    count = sum(len(f) - 2 for f in e["faces"])
    mod = obj.modifiers.new("fewer", "DECIMATE")
    mod.ratio = min(1.0, e["target"] / count)
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(deps), preserve_all_data_layers=True, depsgraph=deps)
    names = [v.name for v in obj.vertex_groups]
    e["verts"] = [v.co.copy() for v in mesh.vertices]
    e["weights"] = [[(names[w.group], w.weight) for w in v.groups] or [("pelvis", 1.0)] for v in mesh.vertices]
    e["faces"] = [tuple(p.vertices) for p in mesh.polygons]
    layer = mesh.uv_layers[0].data
    e["uvs"] = [tuple(layer[i].uv) for p in mesh.polygons for i in p.loop_indices]
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(mesh)


def piece_of(group, e, face):
    if e["piece"]:
        return e["piece"](e, face) if callable(e["piece"]) else e["piece"]
    if group.startswith("power") or group == "gun":
        return group
    name = e["name"].lower()
    for words, piece in ((("pants", "shorts", "belt cloth"), "pants"), (("shirt", "vest"), "chest"), (("boots", "shoe", "sole", "sandal"), "boots")):
        if any(w in name for w in words):
            return f"{group}_{piece}"
    total = {}
    for i in face:
        for b, w in e["weights"][i]:
            total[b] = total.get(b, 0) + w
    bone = max(total, key=total.get)
    if bone == "Head":
        return f"{group}_helmet"
    if any(bone.startswith(b) for b in ("clavicle", "upperarm", "lowerarm", "hand")):
        return f"{group}_arms"
    if bone.startswith("calf") and group == "leather" and e["verts"][face[0]].z < g.new_heads["foot_l"].z + 0.13:
        return f"{group}_boots"
    if any(bone.startswith(b) for b in ("thigh", "calf", "pelvis")):
        return f"{group}_pants"
    return f"{group}_boots" if bone.startswith(("foot", "ball")) else f"{group}_chest"


def merge(group):
    """Puts every simple part of a group in one list, dropping cloth that armor fully covers."""
    parts = [e for e in entries if e["group"] == group]
    for e in parts:
        if e["target"]:
            decimated(e)
        if e["project"]:  # face paint sits on the simple face
            for i, v in enumerate(e["verts"]):
                far = Vector((v.x, v.y - e["project"], 0)).normalized() * 0.3
                hit = state["skin"].ray_cast(Vector((0, e["project"], v.z)) + far, -far, 0.3)
                if hit[0]:
                    e["verts"][i] = hit[0] + far.normalized() * 0.0035
    solid = {}
    for e in parts:
        if not e["under"]:
            for f in e["faces"]:
                sv, sf = solid.setdefault(piece_of(group, e, f), ([], []))
                sf.append(list(range(len(sv), len(sv) + len(f))))
                sv += [e["verts"][i] for i in f]
    covers = {piece: BVHTree.FromPolygons(*x) for piece, x in solid.items()}
    out = dict(verts=[], weights=[], faces=[], uvs=[], piece=[], flat=[], density=[])
    for number, e in enumerate(parts):
        off, at = len(out["verts"]), 0
        out["verts"] += e["verts"]
        out["weights"] += e["weights"]
        for f in e["faces"]:
            uv = e["uvs"][at:at + len(f)]
            at += len(f)
            pts = [e["verts"][i] for i in f]
            mid = sum(pts, Vector()) / len(pts)
            cover = covers.get(piece_of(group, e, f)) if e["under"] else None
            if cover:
                n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
                if all(cover.ray_cast(mid.lerp(p, 0.85) - n * 0.012, n, 0.055)[0] for p in pts + [mid]):
                    continue
            out["faces"].append(tuple(i + off for i in f))
            out["uvs"] += [(u + 1000 * number, v) for u, v in uv]
            out["piece"].append(piece_of(group, e, f))
            out["flat"].append(e["flat"])
            out["density"].append(e["density"](mid) if callable(e["density"]) else e["density"])
    return out


def layout(m):
    """Gives every island of the texture layout the same pixels per metre, times its density."""
    parent = list(range(len(m["faces"])))

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    seen, at, spans = {}, 0, []
    for k, f in enumerate(m["faces"]):
        spans.append(at)
        for j, i in enumerate(f):
            u, v = m["uvs"][at + j]
            other = seen.setdefault((i, round(u, 5), round(v, 5)), k)
            parent[root(k)] = root(other)
        at += len(f)
    islands = {}
    for k in range(len(m["faces"])):
        islands.setdefault(root(k), []).append(k)
    uvs = np.array(m["uvs"], dtype=float)
    for faces in islands.values():
        real = flat = 0.0
        loops = []
        for k in faces:
            f, ids = m["faces"][k], list(range(spans[k], spans[k] + len(m["faces"][k])))
            loops += ids
            for a in range(1, len(f) - 1):
                p = [m["verts"][f[x]] for x in (0, a, a + 1)]
                q = uvs[[ids[0], ids[a], ids[a + 1]]]
                real += (p[1] - p[0]).cross(p[2] - p[0]).length / 2
                flat += abs((q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[1][1] - q[0][1]) * (q[2][0] - q[0][0])) / 2
        scale = math.sqrt(real / max(flat, 1e-10)) * np.mean([m["density"][k] for k in faces])
        corner = uvs[loops].min(0)
        uvs[loops] = (uvs[loops] - corner) * min(scale, 50)
    return uvs


def paint(group, low, high, size, base):
    """Bakes the detailed model, with soft light, onto the simple one."""
    scene = bpy.context.scene
    image = bpy.data.images.new(f"psx_{group}", size, size)
    image.pixels.foreach_set(np.tile(np.array([*base, 1], np.float32), size * size))
    mat = bpy.data.materials.new(f"psx_{group}")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image, node.interpolation = image, "Closest"
    mat.node_tree.nodes.active = node
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 1.0
    shader.inputs["Specular IOR Level"].default_value = 0.0
    low.data.materials.append(mat)
    for o in bpy.data.objects:
        o.hide_render = o not in high and o is not low
        o.select_set(False)
    for o in high + [low]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type="COMBINED", use_selected_to_active=True, cage_extrusion=0.03 if group != "gun" else 0.006,
                        max_ray_distance=0.075 if group != "gun" else 0.02, margin=2, use_clear=False)
    px = np.empty(size * size * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(size, size, 4)
    color = np.clip(px[..., :3], 0, 1)
    for _ in range(14):  # spots where parts touch come out pure black: fill them from the pixels around
        dark = color.max(2) < 0.02
        if not dark.any():
            break
        total, count = np.zeros_like(color), np.zeros(dark.shape)
        for axis, way in ((0, 1), (0, -1), (1, 1), (1, -1)):
            ok = np.roll(~dark, way, axis)
            total += np.roll(color, way, axis) * ok[..., None]
            count += ok
        fill = dark & (count > 0)
        color[fill] = total[fill] / count[fill][:, None]
    grey = color.mean(2, keepdims=True)
    color = np.clip((grey + (color - grey) * 1.12) * 1.04, 0, 1)
    order = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47
    pattern = np.tile(order, (size // 4, size // 4))[..., None]
    px[..., :3] = np.clip(np.round(color * 31 + pattern * 0.8), 0, 31) / 31  # 15-bit colour, like the console
    px[..., 3] = 1
    image.pixels.foreach_set(px.ravel())
    image.pack()
    mat.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    return mat


def quiet_materials(objects):
    """Paint only: no shine, no see-through, so the light can be baked in."""
    for m in {m for o in objects for m in o.data.materials if m}:
        shader = m.node_tree.nodes.get("Principled BSDF")
        if not shader:
            continue
        for name, value in (("Metallic", 0.0), ("Alpha", 1.0), ("Roughness", 1.0), ("Specular IOR Level", 0.0)):
            for link in list(shader.inputs[name].links):
                m.node_tree.links.remove(link)
            shader.inputs[name].default_value = value


def run(helpers, high_by_group, bases):
    """Returns {piece name: object}. Every piece follows the same skeleton."""
    global g
    g = helpers
    scene, pieces = bpy.context.scene, {}
    engine, world = scene.render.engine, scene.world
    scene.render.engine, scene.cycles.samples, scene.cycles.device = "CYCLES", 24, "CPU"
    scene.cycles.use_denoising = False
    scene.world = bpy.data.worlds.new("bake")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (1, 1, 1, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.85
    lamp = bpy.data.objects.new("bake sun", bpy.data.lights.new("bake sun", "SUN"))
    lamp.data.energy, lamp.data.angle = 1.1, 0.8
    lamp.rotation_euler = (math.radians(28), 0, math.radians(-12))
    scene.collection.objects.link(lamp)
    for group, high in high_by_group.items():
        quiet_materials(high)
        m = merge(group)
        if group == "body":
            state["skin"] = BVHTree.FromPolygons(m["verts"], m["faces"])
        uvs = layout(m)
        low = g.skinned(f"psx {group}", m["verts"], m["faces"], m["weights"], [], [tuple(u) for u in uvs])
        armature = low.modifiers[0]
        armature.show_viewport = armature.show_render = False
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        size = SIZES.get(group, 128)
        bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=1.2 / size, shape_method="AABB")
        bpy.ops.object.mode_set(mode="OBJECT")
        mat = paint(group, low, high, size, bases.get(group, (0.16, 0.12, 0.09)))
        final = [tuple(d.uv) for d in low.data.uv_layers.active.data]
        normals = [v.normal.copy() for v in low.data.vertices]
        starts = np.concatenate([[0], np.cumsum([len(f) for f in m["faces"]])])
        for piece in dict.fromkeys(m["piece"]):
            ids = [k for k, p in enumerate(m["piece"]) if p == piece]
            used = {i: n for n, i in enumerate(sorted({i for k in ids for i in m["faces"][k]}))}
            obj = g.skinned(piece, [m["verts"][i] for i in used], [tuple(used[i] for i in m["faces"][k]) for k in ids],
                            [m["weights"][i] for i in used], [mat], [final[j] for k in ids for j in range(starts[k], starts[k + 1])])
            flat = [m["flat"][k] for k in ids]
            obj.data.polygons.foreach_set("use_smooth", [not x for x in flat])
            loops = []
            for k, poly in zip(ids, obj.data.polygons):
                loops += [poly.normal if m["flat"][k] else normals[i] for i in m["faces"][k]]
            obj.data.normals_split_custom_set(loops)
            pieces[piece] = obj
        bpy.data.objects.remove(low)
    bpy.data.objects.remove(lamp)
    scene.render.engine, scene.world = engine, world
    for o in bpy.data.objects:
        o.hide_render = False
    return pieces


def triangles(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)
