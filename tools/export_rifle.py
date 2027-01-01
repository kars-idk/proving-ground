"""Turns the rifle in AEMEATH_COMBAT.blend into game meshes (game axes: muzzle -Z, up +Y, bore at y=0).
usage: export_rifle.py combat.blend out_dir
Geometry, part placement, colours and normal maps are the author's, at full detail. The changes
made for the game: the glass inside the scope is removed so the game can draw its own view
there, and the rifle is split into parts so that attachments can be taken off."""
import bpy, bmesh, sys, os, math, random, collections
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

blend, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=blend, load_ui=False, use_scripts=False)
col = [c for c in bpy.data.collections if c.name.startswith("50")][0]
root = [o for o in col.all_objects if o.name.startswith("50") and o.type == "EMPTY"][0]
Z0, BORE = 0.06, 0.0075
# rifle space (x up, y right, z forward) -> Blender space that glTF turns into game axes
T = Matrix(((0, 1, 0, 0), (0, 0, 1, -Z0), (1, 0, 0, -BORE), (0, 0, 0, 1)))
TO_GAME = T @ root.matrix_world.inverted()

GLASS = ("Scope • objective glass", "Scope • iris")   # replaced by the game's scope
NORMAL_OF = {"anod": "RFL  01 Receiver anodise", "mould": "RFL  10 Moulded stock", "stip": "RFL  11 Stippled grip"}
GROUP = {"01": "anod", "02": "anod", "05": "anod", "08": "anod", "09": "anod", "10": "mould", "12": "mould",
         "13": "mould", "11": "stip", "15": "clear"}

def look(mat):
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = next((n for n in mat.node_tree.nodes if n.type == "RGB"), None)
    tint = list(rgb.outputs[0].default_value[:3]) if rgb and bsdf.inputs["Base Color"].is_linked else list(bsdf.inputs["Base Color"].default_value[:3])
    vals = []
    for key in ("Roughness", "Metallic"):
        s = bsdf.inputs[key]
        if s.is_linked and s.links[0].from_node.type == "TEX_IMAGE":
            px = s.links[0].from_node.image.pixels[:]
            step = max(1, len(px) // 4 // 4096)
            v = [px[i * 4] for i in range(0, len(px) // 4, step)]
            vals.append(sum(v) / len(v))
        else:
            vals.append(float(s.default_value))
    return tint, vals[0], vals[1]

SUPPRESSOR = ("Endcap • bevel", "Faux aperture", "Can • sealed stack", "Suppressor", "Non-slip ribs")

def part_of(o):
    if o.name.startswith("Prop • inert brass silhouette"):
        return "round"
    if o.name.startswith("Charging"):
        return "handle"
    if o.name.startswith("Bow • interior"):
        return "trigger"
    chain, p = [], o
    while p:
        chain.append(p.name); p = p.parent
    for name in chain:
        if name.startswith("Magazine • smoked"):
            return "magazine"
        if name.startswith("ACOG • prism sight"):
            return "optic"
        if name.startswith("B25 Tilt"):
            return "grip"
        if name.startswith("Stock • telescoping display shell") and len(chain) > 1:
            return "stock"
    if any(n.startswith("Front • slotted handguard") for n in chain) and o.name.startswith(SUPPRESSOR):
        return "muzzle"
    if any(n.startswith("Front • slotted handguard") for n in chain) and o.name.startswith(("Sight • ears", "Sight • crosspost")):
        centre = sum((o.matrix_world @ Vector(c) for c in o.bound_box), Vector()) / 8
        return "front_sight" if (root.matrix_world.inverted() @ centre).z > 0.2 else "rear_sight"  # they hinge
    return "body"

looks, chunks = {}, collections.defaultdict(list)
dg = bpy.context.evaluated_depsgraph_get()
def eyepiece(o):
    centre = sum((o.matrix_world @ Vector(c) for c in o.bound_box), Vector()) / 8
    return o.name.startswith(GLASS) and (root.matrix_world.inverted() @ centre).z < 0.04
ROUND = "Prop • inert brass silhouette"
def middle(o):
    return sum((TO_GAME @ o.matrix_world @ Vector(c) for c in o.bound_box), Vector()) / 8
def lean(o):   # how far a cartridge is tipped about the game's X axis
    pts = [TO_GAME @ o.matrix_world @ v.co for v in o.data.vertices]
    c = sum(pts, Vector()) / len(pts)
    yy = sum((p.y - c.y) ** 2 for p in pts); zz = sum((p.z - c.z) ** 2 for p in pts)
    yz = sum((p.y - c.y) * (p.z - c.z) for p in pts)
    return 0.5 * math.atan2(2 * yz, yy - zz)
cartridges = sorted((o for o in col.all_objects if o.name.startswith(ROUND)), key=lambda o: o.name)
proto = cartridges[0]
for o in cartridges[:12]:   # one side of the stack, top first: the slots the game feeds along
    m = middle(o)
    print("slot [%.4f, %.4f, %.4f]," % (m.z, -m.y, lean(o)))   # game y, game z, angle
objs = [o for o in col.all_objects if o.type in ("MESH", "FONT") and not eyepiece(o)
        and "Spacetrek" not in o.name and (o == proto or not o.name.startswith(ROUND))]
print("removed", [o.name for o in col.all_objects if o.type == "MESH" and eyepiece(o)])
for o in objs:
    ev = o.evaluated_get(dg)
    me = ev.to_mesh()
    if not me.polygons:
        continue
    me.calc_loop_triangles()
    mw = TO_GAME @ o.matrix_world
    nm = mw.to_3x3().inverted_safe().transposed()
    flip = mw.determinant() < 0
    uv = None
    if me.uv_layers:
        uv = next((l for l in me.uv_layers if l.name.startswith("RFL")), me.uv_layers.active).data
    co = [mw @ v.co for v in me.vertices]
    normals = [(nm @ Vector(n.vector)).normalized() for n in me.corner_normals]
    for tri in me.loop_triangles:
        mat = o.material_slots[tri.material_index].material if o.material_slots else None
        name = mat.name if mat else "RFL  03 Black oxide steel"
        if name not in looks:
            looks[name] = look(bpy.data.materials[name])
        group = GROUP.get(name[5:7], "plain")
        order = (0, 2, 1) if flip else (0, 1, 2)
        chunks[part_of(o)].append((group, name,
            [co[tri.vertices[k]].copy() for k in order],
            [normals[tri.loops[k]] for k in order],
            [tuple(uv[tri.loops[k]].uv) if uv else (co[tri.vertices[k]].y * 20, co[tri.vertices[k]].z * 20) for k in order]))
    ev.to_mesh_clear()

# the single cartridge is stored lying level at the origin
c, back = middle(proto), Matrix.Rotation(-lean(proto), 3, "X")
chunks["round"] = [(g, n, [back @ (p - c) for p in ps], [back @ v for v in ns], u) for g, n, ps, ns, u in chunks["round"]]

# soft contact shadows baked into the vertex colours (the game has no ambient occlusion).
# A part that can be taken off must not leave its shadow behind, so it is not an occluder
# for the rest of the rifle.
CORE = ("body", "handle", "trigger")
def tree(parts):
    verts, faces = [], []
    for part in parts:
        for t in chunks.get(part, []):
            if t[0] != "clear":
                faces.append((len(verts), len(verts) + 1, len(verts) + 2)); verts.extend(t[2])
    return BVHTree.FromPolygons(verts, faces)
rng = random.Random(3)
rays = []
while len(rays) < 20:
    v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
    if 0.05 < v.length <= 1: rays.append(v.normalized())
def shader(bvh):
    cache = {}
    def shade(p, n):
        key = (round(p.x * 2000), round(p.y * 2000), round(p.z * 2000), round(n.x * 4), round(n.y * 4), round(n.z * 4))
        if key not in cache:
            start, hit = p + n * 0.0006, 0.0
            for r in rays:
                d = r if r.dot(n) > 0 else -r
                h = bvh.ray_cast(start, d, 0.018)
                if h[0] is not None: hit += 1.0 - h[3] / 0.018
            cache[key] = 1.0 - 0.75 * hit / len(rays)
        return cache[key]
    return shade

def material(name):
    return bpy.data.materials.get("game_" + name) or bpy.data.materials.new("game_" + name)

made, total = [], 0
for part, tris in chunks.items():
    pts, nrms, uvs, cols, pbr, mats, index, seen = [], [], [], [], [], [], [], {}
    groups = sorted({t[0] for t in tris})
    shade = shader(tree(CORE if part in CORE else CORE + (part,)))
    for group, name, p, n, u in tris:
        tint, rough, metal = looks[name]
        face = []
        for k in range(3):
            key = (name, round(p[k].x, 5), round(p[k].y, 5), round(p[k].z, 5), round(n[k].x, 2), round(n[k].y, 2),
                   round(n[k].z, 2), round(u[k][0], 3), round(u[k][1], 3))
            if key not in seen:
                seen[key] = len(pts)
                a = shade(p[k], n[k])
                pts.append(p[k]); nrms.append(n[k]); uvs.append(u[k])
                cols.append((tint[0] * a, tint[1] * a, tint[2] * a, 1.0))
                pbr.append((rough, 1.0 - metal))   # exporter flips V
            face.append(seen[key])
        if len(set(face)) == 3:
            index.append(tuple(face)); mats.append(groups.index(group))
    me = bpy.data.meshes.new(part)
    me.from_pydata(pts, [], index)
    for g in groups:
        me.materials.append(material(g))
    me.polygons.foreach_set("material_index", mats)
    corner = [l.vertex_index for l in me.loops]
    a = me.uv_layers.new(name="UVMap").data
    for i, v in enumerate(corner):
        a[i].uv = uvs[v]
    b = me.uv_layers.new(name="pbr").data
    for i, v in enumerate(corner):
        b[i].uv = pbr[v]
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for i, v in enumerate(corner):
        c.data[i].color = cols[v]
    me.color_attributes.active_color = c
    me.normals_split_custom_set([nrms[v] for v in corner])
    o = bpy.data.objects.new(part, me)
    bpy.context.scene.collection.objects.link(o)
    made.append(o)
    total += len(index)
    print("part", part, len(index), "vertices", len(pts), groups)
print("triangles", total)

def export(objects, path):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_normals=True,
        export_tangents=True, export_texcoords=True, export_materials="EXPORT", export_vertex_color="ACTIVE",
        export_all_vertex_colors=False, export_apply=False, export_yup=True, export_animations=False)

export(made, os.path.join(out, "rifle.glb"))

for key, name in NORMAL_OF.items():
    bsdf = next(n for n in bpy.data.materials[name].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    nmap = bsdf.inputs["Normal"].links[0].from_node
    img = nmap.inputs["Color"].links[0].from_node.image.copy()
    img.scale(512, 512)
    img.filepath_raw = os.path.join(out, "normal_%s.png" % key); img.file_format = "PNG"; img.save()
    print("normal", key, "strength", round(nmap.inputs["Strength"].default_value, 3))

# is anything left in the line of sight through the scope?
bvh = tree(("body", "optic"))
axis = 0.0715 - BORE
for dx, dy in ((0, 0), (0.008, 0), (-0.008, 0), (0, 0.008), (0, -0.008)):
    start = Vector((dx, -0.14, axis + dy))          # Blender space: -gz = y
    hit = bvh.ray_cast(start, Vector((0, 1, 0)), 1.0)
    print("sight ray", dx, dy, "blocked at game z", None if hit[0] is None else round(-hit[0].y, 3))

# where the flip-up sights sit, for aiming with the scope taken off
for o in col.all_objects:
    if o.name.startswith("Sight •") and o.parent and o.parent.name.startswith("Front"):
        pts = [TO_GAME @ o.matrix_world @ Vector(c) for c in o.bound_box]
        print("iron", o.name, "height", round(min(p.z for p in pts), 4), round(max(p.z for p in pts), 4),
              "z", round(min(-p.y for p in pts), 3), round(max(-p.y for p in pts), 3))
