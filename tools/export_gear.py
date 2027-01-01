"""Turns the equipment in AEMEATH_COMBAT.blend into meshes for the game's own soldier.
usage: export_gear.py combat.blend out_dir
Only the equipment collections are read: no character, no body suit, no insignia. Each piece is
un-posed with the bone it was fitted to and written relative to that bone, in game axes."""
import bpy, bmesh, sys, os, math, collections
from mathutils import Vector, Matrix

blend, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=blend, load_ui=False, use_scripts=False)

PIECES = {   # piece: (collections, bone the author fitted it to)
    "helmet": (("10", "11"), "Bip001Head"),
    "glasses": (("12",), "Bip001Head"),
    "carrier": (("20",), "Bip001Spine2"),
    "belt": (("21",), "Bip001Pelvis"),
    "thigh": (("22", "51"), "Bip001RThigh"),
    "knee_r": (("31",), "Bip001RCalf"),
    "knee_l": (("32",), "Bip001LCalf"),
    "boot_r": (("41",), "Bip001RFoot"),
    "boot_l": (("42",), "Bip001LFoot"),
}
SKIP = ("Spacetrek", "Insignia")
KEEP = 0.4
STITCH = ("stitch", "twin needle", "bartack")

arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
def unpose(bone):
    pb = arm.pose.bones[bone]
    rest = arm.matrix_world @ pb.bone.matrix_local
    pose = arm.matrix_world @ pb.matrix
    return Matrix.Translation(-rest.translation) @ rest @ pose.inverted()

objects = {}
for piece, (numbers, bone) in PIECES.items():
    objs = []
    for c in bpy.data.collections:
        if c.name[:2] in numbers:
            objs += [o for o in c.all_objects if o.type in ("MESH", "FONT")
                     and not any(k in o.name for k in SKIP) and not any(k in o.name.lower() for k in STITCH)]
    objs = [o for o in objs if max(o.dimensions) > 0.007]   # screw recesses and the like
    objects[piece] = objs
    for o in objs:
        for m in o.modifiers:
            if m.type in ("BEVEL", "WEIGHTED_NORMAL"):
                m.show_viewport = False
# phones draw several soldiers at once, so the finely subdivided pieces are thinned
dg = bpy.context.evaluated_depsgraph_get()
dense = []
for objs in objects.values():
    for o in objs:
        ev = o.evaluated_get(dg); me = ev.to_mesh(); me.calc_loop_triangles()
        if len(me.loop_triangles) > 150:
            dense.append(o)
        ev.to_mesh_clear()
for o in dense:
    if o.type == "MESH":
        m = o.modifiers.new("thin", "DECIMATE")
        m.ratio = KEEP
        m.use_collapse_triangulate = True
dg = bpy.context.evaluated_depsgraph_get()

def look(mat):
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    tint = list(bsdf.inputs["Base Color"].default_value[:3])
    rough = 0.8 if bsdf.inputs["Roughness"].is_linked and bsdf.inputs["Metallic"].default_value < 0.3 else bsdf.inputs["Roughness"].default_value
    return tint, float(rough), float(bsdf.inputs["Metallic"].default_value)

looks, made, total = {}, [], 0
for piece, (numbers, bone) in PIECES.items():
    move = unpose(bone)
    pts, nrms, cols, pbr, faces, seen = [], [], [], [], [], {}
    for o in objects[piece]:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        if not me.polygons:
            ev.to_mesh_clear(); continue
        # merge the many coplanar subdivisions of straps and panels: same shape, far fewer faces
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(5.0), verts=bm.verts[:], edges=bm.edges[:], delimit={"MATERIAL"})
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        mw = move @ o.matrix_world
        nm = mw.to_3x3().inverted_safe().transposed()
        flip = mw.determinant() < 0
        bm.normal_update()
        for e in bm.edges:
            e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3.2) < math.radians(38.0)
        fan = {}
        for f in bm.faces:
            mat = o.material_slots[f.material_index].material if o.material_slots else None
            name = mat.name if mat else "Housing • matte black"
            if name not in looks:
                looks[name] = look(bpy.data.materials[name])
            tint, rough, metal = looks[name]
            face = []
            loops = list(f.loops)
            if flip:
                loops = [loops[0], loops[2], loops[1]]
            for l in loops:
                n = Vector()
                for g in l.vert.link_faces:
                    if g.normal.angle(f.normal, 0.0) < math.radians(38.0):
                        n += g.normal * g.calc_area()
                n = (nm @ (n if n.length > 1e-12 else f.normal)).normalized()
                p = mw @ l.vert.co
                key = (round(p.x * 20000), round(p.y * 20000), round(p.z * 20000),
                       round(n.x * 8), round(n.y * 8), round(n.z * 8), name)
                if key not in seen:
                    seen[key] = len(pts)
                    pts.append(p); nrms.append(n)
                    cols.append((tint[0], tint[1], tint[2], 1.0))
                    pbr.append((rough, 1.0 - metal))
                face.append(seen[key])
            if len(set(face)) == 3:
                faces.append(tuple(face))
        bm.free()
        ev.to_mesh_clear()
    me = bpy.data.meshes.new(piece)
    me.from_pydata(pts, [], faces)
    me.materials.append(bpy.data.materials.get("game_gear") or bpy.data.materials.new("game_gear"))
    corner = [l.vertex_index for l in me.loops]
    a = me.uv_layers.new(name="UVMap").data
    for i, v in enumerate(corner):
        a[i].uv = (0.0, 0.0)
    b = me.uv_layers.new(name="pbr").data
    for i, v in enumerate(corner):
        b[i].uv = pbr[v]
    c = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for i, v in enumerate(corner):
        c.data[i].color = cols[v]
    me.color_attributes.active_color = c
    me.normals_split_custom_set([nrms[v] for v in corner])
    o = bpy.data.objects.new(piece, me)
    bpy.context.scene.collection.objects.link(o)
    made.append(o)
    total += len(faces)
    lo = [min(p[i] for p in pts) for i in range(3)]; hi = [max(p[i] for p in pts) for i in range(3)]
    # printed in game axes (x, up, forward = +z as the character faces)
    print("piece %-8s tris %7d  x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f" % (piece, len(faces), lo[0], hi[0], lo[2], hi[2], -hi[1], -lo[1]))
print("triangles", total)
bpy.ops.object.select_all(action="DESELECT")
for o in made:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "gear.glb"), export_format="GLB", use_selection=True,
    export_normals=True, export_tangents=False, export_texcoords=True, export_materials="EXPORT",
    export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_yup=True, export_animations=False)
