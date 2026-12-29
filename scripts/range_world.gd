class_name RangeWorld
extends Node3D


const SUN_DIR: = Vector3(0.42, 0.72, 0.5)
const BENCHES: Array = [[-8.0, -0.25], [-4.5, -0.25], [4.5, -0.25], [8.0, -0.25]]
const POSTS: Array = [-11.6, -6.2, 6.2, 11.6]
const CRATES: Array = [[-10.0, 3.6, 0.8], [-10.1, 4.5, 0.6], [10.2, 3.2, 0.9], [-5.0, -13.0, 1.0], [7.0, -21.0, 1.1]]
const BARRELS: Array = [[10.6, 4.6], [9.9, 4.9], [-6.0, -22.0], [-5.3, -22.3], [11.0, -8.0]]

const WALLS: Array = [
	[14.0, -4.0, 2.0, 0.15, 0.0, 2.4], [18.4, -4.0, 4.0, 0.15, 0.0, 2.4], [23.7, -4.0, 3.8, 0.15, 0.0, 2.4],
	[13.0, -11.5, 0.15, 15.0, 0.0, 2.4], [25.6, -11.5, 0.15, 15.0, 0.0, 2.4], [19.3, -19.0, 12.75, 0.15, 0.0, 2.4],
	[15.0, -9.0, 4.0, 0.15, 0.0, 2.4], [21.0, -9.0, 1.2, 0.15, 0.0, 2.4], [24.0, -9.0, 3.2, 0.15, 0.0, 2.4],
	[19.0, -12.4, 0.15, 2.8, 0.0, 2.4], [19.0, -16.6, 0.15, 1.2, 0.0, 2.4],
	[22.3, -14.0, 1.4, 0.15, 0.0, 0.95], [20.3, -14.0, 2.6, 0.15, 0.0, 2.4], [24.3, -14.0, 2.6, 0.15, 0.0, 2.4],
	]
const SEGMENTS: Array = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]

var targets: Array[RangeTarget] = []
var sun: DirectionalLight3D
var environment: Environment
var clutter: Array[MultiMeshInstance3D] = []

var _lib: MaterialLibrary
var _rng: = RandomNumberGenerator.new()


func build(lib: MaterialLibrary) -> void:
	_lib = lib
	_rng.seed = 11
	_lighting()
	_ground()
	_near_structures()
	_kill_house()
	_props()
	_targets()
	_signs_and_frames()
	_vegetation()


func reset_targets() -> void:
	for t in targets:
		t.reset()


func update(delta: float) -> void:
	for t in targets:
		t.update(delta)


func _lighting() -> void:
	sun = DirectionalLight3D.new()
	sun.basis = Basis.looking_at(- SUN_DIR.normalized(), Vector3.UP)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_split_1 = 0.18
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	add_child(sun)
	var sky_material: = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.47, 0.68)
	sky_material.sky_horizon_color = Color(0.7, 0.74, 0.78)
	sky_material.ground_horizon_color = Color(0.62, 0.6, 0.54)
	sky_material.ground_bottom_color = Color(0.3, 0.27, 0.22)
	sky_material.sun_angle_max = 20.0
	var sky: = Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 1.1
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.68, 0.72, 0.76)
	environment.fog_density = 0.0009
	environment.fog_sky_affect = 0.15
	var holder: = WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)


func _mesh(kit: MeshKit, shadows: = true) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.mesh = kit.build(_lib)
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _solid(center: Vector3, size: Vector3, surface: String, thin: = false) -> void:
	var body: = StaticBody3D.new()
	body.position = center
	body.set_meta("surface", surface)
	if thin:
		body.set_meta("thin", true)
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _jitter(c: Color, amount: float) -> Color:
	var j: = _rng.randf_range(- amount, amount)
	return Color(clampf(c.r + j, 0.0, 1.0), clampf(c.g + j, 0.0, 1.0), clampf(c.b + j, 0.0, 1.0))


func _ground() -> void:
	var kit: = MeshKit.new()
	var xs: = [-96.0, -60.0, -39.0, -29.0, -24.0, -18.0, -12.0, -6.0, 0.0, 6.0, 12.0, 18.0, 24.0, 29.0, 39.0, 60.0, 96.0]
	var zs: = [-440.0, -380.0, -332.0, -312.0]
	var z: = -300.0
	while z <= 60.0:
		zs.append(z)
		z += 8.0
	zs.append(64.0)
	var grid: Array = []
	kit.use("ground", Color.WHITE)
	for zz in zs:
		var row: = PackedInt32Array()
		for x in xs:
			var lane: bool = absf(x) <= 24.0 and zz > -312.0 and zz < 12.0
			var patch: float = sin(x * 0.23 + sin(zz * 0.11)) * sin(zz * 0.17 + x * 0.07)
			var col: = Color("8a7a60") if patch < 0.35 else Color("77734d")
			if not lane:
				col = Color("5a653a") if patch > 0.0 else Color("676d42")
			kit.use("ground", _jitter(col, 0.03))
			row.append(kit.vertex(Vector3(x, 0.0, zz), Vector3.UP))
		grid.append(row)
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			kit.add_tri(grid[j][i], grid[j + 1][i], grid[j + 1][i + 1])
			kit.add_tri(grid[j][i], grid[j + 1][i + 1], grid[j][i + 1])
	_mesh(kit, false)
	_solid(Vector3(0, -0.5, -188), Vector3(196, 1.0, 508), "dirt")
	_berm(Vector3(-34, 0, -160), 10.0, 4.0, 340.0, false)
	_berm(Vector3(34, 0, -160), 10.0, 4.0, 340.0, false)
	_berm(Vector3(0, 0, -322), 20.0, 8.0, 78.0, true)


func _berm(center: Vector3, width: float, height: float, length: float, across: bool) -> void:
	var kit: = MeshKit.new()
	var half_w: = width / 2.0
	var half_l: = length / 2.0
	var points: Array = []
	for end in [-1.0, 1.0]:
		for corner in [[- half_w, 0.0], [-0.6, height], [0.6, height], [half_w, 0.0]]:
			var p: = Vector3(corner[0], corner[1], end * half_l)
			if across:
				p = Vector3(end * half_l, corner[1], corner[0])
			points.append(center + p)
	for k in 3:
		var a: Vector3 = points[k]
		var b: Vector3 = points[k + 1]
		var c: Vector3 = points[k + 5]
		var d: Vector3 = points[k + 4]
		var n: = (b - a).cross(d - a).normalized()
		if n.y < 0.0:
			n = - n
		kit.use("ground", _jitter(Color("7d6b4e"), 0.03))
		kit.quad(a, b, c, d, n)
	_mesh(kit, false)
	var body: = StaticBody3D.new()
	body.set_meta("surface", "dirt")
	var shape: = CollisionShape3D.new()
	var hull: = ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array(points)
	shape.shape = hull
	body.add_child(shape)
	add_child(body)


func _near_structures() -> void:
	var kit: = MeshKit.new()
	kit.wear = 0.06
	kit.use("concrete", Color("9b9890")).chamfer_box(Vector3(0, 0.0, 2.8), Vector3(24, 0.05, 6.6), 0.008)
	kit.use("paint", Color("c9a227")).box(Vector3(0, 0.0262, -0.05), Vector3(24, 0.003, 0.14))
	kit.use("paint_metal", Color("49524d"))
	for x in POSTS:
		kit.chamfer_box(Vector3(x, 1.55, 0.15), Vector3(0.14, 3.1, 0.14), 0.015)
		kit.chamfer_box(Vector3(x, 1.55, 5.85), Vector3(0.14, 3.1, 0.14), 0.015)
		_solid(Vector3(x, 1.55, 0.15), Vector3(0.14, 3.1, 0.14), "metal")
		_solid(Vector3(x, 1.55, 5.85), Vector3(0.14, 3.1, 0.14), "metal")
	kit.chamfer_box(Vector3(0, 3.02, 0.15), Vector3(24.2, 0.18, 0.1), 0.01)
	kit.chamfer_box(Vector3(0, 3.02, 5.85), Vector3(24.2, 0.18, 0.1), 0.01)
	var x: = -11.6
	while x <= 11.7:
		kit.box(Vector3(x, 3.08, 3.0), Vector3(0.07, 0.1, 5.8))
		x += 2.9
	kit.use("corrugated", Color("7b807a")).chamfer_box(Vector3(0, 3.18, 2.9), Vector3(24.4, 0.08, 6.6), 0.01)
	_solid(Vector3(0, 3.18, 2.9), Vector3(24.4, 0.12, 6.6), "metal")

	for b in BENCHES:
		kit.use("plank", Color("96754c")).chamfer_box(Vector3(b[0], 0.87, b[1]), Vector3(1.5, 0.06, 0.55), 0.008)
		for i in [-1.0, 1.0]:
			kit.chamfer_box(Vector3(b[0] + i * 0.65, 0.42, b[1] - 0.2), Vector3(0.09, 0.84, 0.09), 0.01)
			kit.chamfer_box(Vector3(b[0] + i * 0.65, 0.42, b[1] + 0.2), Vector3(0.09, 0.84, 0.09), 0.01)
		kit.use("sandbag", Color("9a8860")).ellipsoid(Vector3(b[0], 0.96, b[1] - 0.05), Vector3(0.24, 0.07, 0.12), 8, 14)
		_solid(Vector3(b[0], 0.45, b[1]), Vector3(1.5, 0.9, 0.55), "wood")

	kit.use("concrete", Color("a5a298")).chamfer_box(Vector3(2.35, 0.55, -0.75), Vector3(1.3, 1.1, 0.25), 0.035)
	_solid(Vector3(2.35, 0.55, -0.75), Vector3(1.3, 1.1, 0.25), "concrete")
	kit.use("plank", Color("b08a5c")).chamfer_box(Vector3(-2.55, 1.0, -0.75), Vector3(0.9, 2.0, 0.12), 0.008)
	kit.use("plank", Color("66503a"))
	for i in 3:
		kit.chamfer_box(Vector3(-2.55, 0.2 + i * 0.78, -0.67), Vector3(0.92, 0.09, 0.04), 0.006)
	_solid(Vector3(-2.55, 1.0, -0.75), Vector3(0.9, 2.0, 0.12), "wood", true)
	_mesh(kit)
	var far: = MeshKit.new()
	far.wear = 0.05
	for block in [[-7.0, -33.0], [3.0, -47.0]]:
		far.use("concrete", Color("a5a298")).chamfer_box(Vector3(block[0], 0.45, block[1]), Vector3(2.2, 0.9, 0.6), 0.08)
		_solid(Vector3(block[0], 0.45, block[1]), Vector3(2.2, 0.9, 0.6), "concrete")
	_mesh(far)


func _kill_house() -> void:
	var kit: = MeshKit.new()
	kit.wear = 0.05
	for w in WALLS:
		var center: = Vector3(w[0], w[4] + w[5] / 2.0, w[1])
		var size: = Vector3(w[2], w[5], w[3])
		kit.use("plank", _jitter(Color("a8865c"), 0.04)).chamfer_box(center, size, 0.01)
		kit.use("plank", Color("63513b")).chamfer_box(Vector3(w[0], w[4] + w[5] + 0.03, w[1]), Vector3(w[2] + 0.02, 0.06, w[3] + 0.02), 0.008)
		_solid(center, size, "wood", true)
	_mesh(kit)


func _props() -> void:
	var kit: = MeshKit.new()
	kit.wear = 0.06
	for c in CRATES:
		var s: float = c[2]
		kit.use("plank", _jitter(Color("88744f"), 0.03)).chamfer_box(Vector3(c[0], s / 2.0, c[1]), Vector3.ONE * s * 0.94, 0.01)
		kit.use("plank", Color("635236"))
		for i in [-1.0, 1.0]:
			for k in [-1.0, 1.0]:
				kit.chamfer_box(Vector3(c[0] + i * s * 0.47, s / 2.0, c[1] + k * s * 0.47), Vector3(0.06, s, 0.06), 0.008)
			kit.chamfer_box(Vector3(c[0], s / 2.0 + i * s * 0.47, c[1] + s * 0.47), Vector3(s, 0.06, 0.06), 0.008)
		_solid(Vector3(c[0], s / 2.0, c[1]), Vector3.ONE * s, "wood")
	for b in BARRELS:
		kit.use("paint_metal", _jitter(Color("46543c"), 0.03))
		kit.cylinder(Vector3(b[0], 0.0, b[1]), Vector3(b[0], 0.9, b[1]), 0.29, 0.29, 20, false, true)
		for h in [0.3, 0.6, 0.89]:
			kit.torus(Vector3(b[0], h, b[1]), Vector3.UP, 0.29, 0.013, 20, 6)
		_solid(Vector3(b[0], 0.45, b[1]), Vector3(0.56, 0.9, 0.56), "metal")
	kit.use("corrugated", Color("8a4434")).chamfer_box(Vector3(-17.5, 1.3, -9), Vector3(2.45, 2.6, 6.1), 0.04)
	_solid(Vector3(-17.5, 1.3, -9), Vector3(2.45, 2.6, 6.1), "metal")
	kit.use("tyre", Color("202020"))
	for t in [[-11.5, -5.0, 4], [-11.0, -6.0, 3], [11.5, -16.0, 4], [-9.0, -45.0, 2]]:
		for i in int(t[2]):
			kit.torus(Vector3(t[0], 0.11 + i * 0.21, t[1]), Vector3.UP, 0.25, 0.11, 18, 9)
		_solid(Vector3(t[0], t[2] * 0.11, t[1]), Vector3(0.62, t[2] * 0.21, 0.62), "dirt")
	_mesh(kit)


func _add_target(kind: int, pivot: Vector3, offset: float) -> void:
	var t: = RangeTarget.new()
	add_child(t)
	t.setup(kind, pivot, offset, _lib)
	targets.append(t)


func _steel(x: float, dist: float, centre: float, round_plate: bool) -> void:
	var chain: = 0.25
	if round_plate:
		var off: = - (chain + RangeTarget.PLATE_RADIUS)
		_add_target(RangeTarget.Kind.STEEL_PLATE, Vector3(x, centre - off, - dist), off)
	else:
		var off: = - (chain + 0.77)
		_add_target(RangeTarget.Kind.STEEL_SILHOUETTE, Vector3(x, centre - off - 0.385, - dist), off)


func _targets() -> void:
	_steel(-6.2, 25.0, 1.2, true)
	_steel(-5.4, 25.0, 1.2, true)
	_steel(-4.6, 25.0, 1.2, true)
	_steel(-1.2, 50.0, 1.25, false)
	_steel(1.4, 50.0, 1.25, true)
	_steel(0.0, 100.0, 1.3, false)
	_steel(4.0, 100.0, 1.3, false)
	_steel(-8.0, 150.0, 1.3, false)
	_steel(6.0, 200.0, 1.4, false)
	_steel(-3.0, 300.0, 1.5, false)
	_add_target(RangeTarget.Kind.PAPER, Vector3(-9.0, 1.45, -10.0), 0.0)
	_add_target(RangeTarget.Kind.PAPER, Vector3(-2.4, 1.45, -25.0), 0.0)
	_add_target(RangeTarget.Kind.PAPER, Vector3(8.5, 1.45, -15.0), 0.0)
	for p in [[-7.0, -18.0], [3.2, -16.0], [9.0, -30.0], [-3.0, -40.0], [5.5, -55.0], [-11.0, -28.0]]:
		_add_target(RangeTarget.Kind.DUMMY, Vector3(p[0], 0.6, p[1]), 0.0)
	_add_target(RangeTarget.Kind.MOVER, Vector3(0.0, 0.7, -70.0), 0.0)
	for p in [[15.2, -13.0], [23.6, -11.4], [17.0, -17.6], [22.3, -17.2]]:
		_add_target(RangeTarget.Kind.DUMMY, Vector3(p[0], 0.65, p[1]), 0.0)


func _number(kit: MeshKit, value: int, x: float, y: float, z: float) -> void:
	var text: = str(value)
	var w: = 0.28
	var h: = 0.48
	var t: = 0.065
	var total: = text.length() * w + (text.length() - 1) * 0.1
	kit.use("paint", Color("23231f")).chamfer_box(Vector3(x, y, z - 0.04), Vector3(total + 0.24, h + 0.24, 0.05), 0.01)
	kit.use("paint", Color("f0e9d8"))
	var cx: = x - total / 2.0 + w / 2.0
	var shapes: = [[0.0, h / 2 - t / 2, w, t], [w / 2 - t / 2, h / 4, t, h / 2], [w / 2 - t / 2, - h / 4, t, h / 2],
			[0.0, - h / 2 + t / 2, w, t], [- w / 2 + t / 2, - h / 4, t, h / 2], [- w / 2 + t / 2, h / 4, t, h / 2], [0.0, 0.0, w, t]]
	for i in text.length():
		var bits: int = SEGMENTS[int(text[i])]
		for k in 7:
			if bits & (1 << k):
				var s: Array = shapes[k]
				kit.box(Vector3(cx + s[0], y + s[1], z), Vector3(s[2], s[3], 0.02))
		cx += w + 0.1


func _signs_and_frames() -> void:
	var kit: = MeshKit.new()
	for d in [10, 25, 50, 100, 150, 200, 300]:
		for x in [-13.2, 13.2 if d >= 30 else 11.6]:
			kit.use("plank", Color("5c4d3c")).chamfer_box(Vector3(x, 0.5, - d - 0.08), Vector3(0.09, 1.0, 0.09), 0.01)
			_number(kit, d, x, 1.35, - d)
	for t in targets:
		var p: = t.position
		match t.kind:
			RangeTarget.Kind.STEEL_PLATE, RangeTarget.Kind.STEEL_SILHOUETTE:
				kit.use("paint_metal", Color("3c403e"))
				var half: = 0.3 if t.kind == RangeTarget.Kind.STEEL_PLATE else 0.4
				for side in [- half, half]:
					kit.cylinder(Vector3(p.x + side, 0.0, p.z - 0.03), Vector3(p.x + side, p.y + 0.04, p.z - 0.03), 0.025, 0.025, 8, false, true)
				kit.cylinder(Vector3(p.x - half, p.y + 0.02, p.z - 0.03), Vector3(p.x + half, p.y + 0.02, p.z - 0.03), 0.025, 0.025, 8)
				var top: = p.y + t.offset_y + (RangeTarget.PLATE_RADIUS if t.kind == RangeTarget.Kind.STEEL_PLATE else 0.56)
				for side in [-0.06, 0.06]:
					kit.cylinder(Vector3(p.x + side, top, p.z), Vector3(p.x + side, p.y, p.z - 0.02), 0.006, 0.006, 6, false, false)
			RangeTarget.Kind.PAPER:
				kit.use("plank", Color("705a3e"))
				for side in [-0.22, 0.22]:
					kit.chamfer_box(Vector3(p.x + side, p.y / 2.0, p.z - 0.04), Vector3(0.05, p.y, 0.05), 0.006)
			RangeTarget.Kind.DUMMY:
				kit.use("paint_metal", Color("33352f")).chamfer_box(Vector3(p.x, p.y / 2.0, p.z - 0.05), Vector3(0.5, p.y, 0.1), 0.015)
			RangeTarget.Kind.MOVER:
				kit.use("paint_metal", Color("33352f")).chamfer_box(Vector3(0, 0.04, p.z - 0.05), Vector3(19, 0.08, 0.1), 0.01)
				kit.chamfer_box(Vector3(0, 0.3, p.z + 0.6), Vector3(20, 0.6, 0.4), 0.05)
	_mesh(kit)


func _scatter(mesh: ArrayMesh, transforms: Array, shadows: bool) -> MultiMeshInstance3D:
	var multi: = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var node: = MultiMeshInstance3D.new()
	node.multimesh = multi
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _placed(x: float, z: float, scale: float) -> Transform3D:
	var basis: = Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * scale)
	return Transform3D(basis, Vector3(x, 0.0, z))


func _vegetation() -> void:

	var tree: = MeshKit.new()
	tree.use("bark", Color("5a4734")).cylinder(Vector3.ZERO, Vector3(0, 3.5, 0), 0.25, 0.2, 6, false, false)
	tree.use("foliage", Color("41543a"))
	for i in 3:
		var base: = 2.2 + 2.2 * i
		tree.cylinder(Vector3(0, base, 0), Vector3(0, base + 4.2 - 0.5 * i, 0), 2.2 - 0.45 * i, 0.02, 9, false, false)
	var trees: Array = []
	for i in 300:
		var side: = 1.0 if _rng.randf() < 0.5 else -1.0
		trees.append(_placed(side * _rng.randf_range(40.0, 82.0), _rng.randf_range(-365.0, 55.0), _rng.randf_range(0.7, 1.35)))
	for i in 90:
		trees.append(_placed(_rng.randf_range(-85.0, 85.0), _rng.randf_range(-420.0, -340.0), _rng.randf_range(0.8, 1.4)))
	for i in 50:
		trees.append(_placed(_rng.randf_range(-40.0, 40.0), _rng.randf_range(22.0, 57.0), _rng.randf_range(0.7, 1.3)))
	_scatter(tree.build(_lib), trees, false)

	var tuft: = MeshKit.new()
	tuft.use("paint", Color("7c8450"))
	for k in 6:
		var ox: = _rng.randf_range(-0.06, 0.06)
		var oz: = _rng.randf_range(-0.06, 0.06)
		var tip: = Vector3(ox + _rng.randf_range(-0.04, 0.04), _rng.randf_range(0.06, 0.13), oz)
		var a: = Vector3(ox - 0.007, 0, oz)
		var b: = Vector3(ox + 0.007, 0, oz)
		tuft.tri_flat(a, b, tip, Vector3(0, 0.6, 0.8))
		tuft.tri_flat(a, b, tip, Vector3(0, 0.6, -0.8))
	var pebble: = MeshKit.new()
	pebble.use("concrete", Color("8d867a")).ellipsoid(Vector3(0, 0.008, 0), Vector3(0.03, 0.017, 0.038), 4, 6)
	var grass: Array = []
	var stones: Array = []
	for i in 1500:
		var x: = _rng.randf_range(-24.0, 24.0)
		var z: = -0.8 - _rng.randf() * _rng.randf() * 70.0
		if x > 12.6 and x < 26.0 and z > -19.5 and z < -3.5:
			continue
		if _rng.randf() < 0.3:
			stones.append(_placed(x, z, _rng.randf_range(0.4, 1.4)))
		else:
			grass.append(_placed(x, z, _rng.randf_range(0.6, 1.4)))
	clutter.append(_scatter(tuft.build(_lib), grass, false))
	clutter.append(_scatter(pebble.build(_lib), stones, false))
