class_name Mosque
# The building in the middle of the team map: a Cairo-style stone mosque with a
# pointed arch door on each of its four sides, a ribbed dome and four minarets.
# Architecture only (no scripture on walls that get shot). Faces are built for
# side +Z and turned for the other three.

const HALF := 8.0          # outside half width of the hall
const THICK := 0.6
const WALL := 6.0
const DOOR := 2.0          # half width of each door
const SPRING := 2.6        # where the arch starts
const ARC := 2.4           # arch radius; the two centres sit either side of the middle

const STONE := Color("cdb791")
const STONE_DARK := Color("a8714f")
const TRIM := Color("e8dcc0")
const SHADE := Color("3a3028")
const DOME := Color("b9a47e")
const CARPET := Color("7d2b27")
const CARPET_LINE := Color("c9a86a")
const GOLD := Color("d6ac4c")


static func create(lib: MaterialLibrary) -> Node3D:
	var root := Node3D.new()
	root.name = "Mosque"
	var solid := MeshKit.new()     # walls, columns, towers: stops bullets and players
	var decor := MeshKit.new()     # trim, carpet, dome: looks only
	for side in 4:
		for kit: MeshKit in [solid, decor]:
			kit.push()
			kit.rot_y(side * PI * 0.5)
		_wall(solid, decor)
		_minaret(solid, decor)
		for kit: MeshKit in [solid, decor]:
			kit.pop()
	_roof(solid, decor)
	_columns(solid, decor)
	_dome(decor)
	_floor(decor)

	var walls := MeshInstance3D.new()
	walls.mesh = solid.build(lib)
	root.add_child(walls)
	walls.create_trimesh_collision()
	for body in walls.find_children("*", "StaticBody3D", true, false):
		body.set_meta("surface", "concrete")
	var trim := MeshInstance3D.new()
	trim.mesh = decor.build(lib)
	root.add_child(trim)
	_lamps(root, lib)
	return root


# height of the pointed arch above x, for a door of half width DOOR
static func _arch(x: float) -> float:
	var d := absf(x) + (ARC - DOOR)
	return SPRING + sqrt(maxf(0.0, ARC * ARC - d * d))


static func _wall(solid: MeshKit, decor: MeshKit) -> void:
	var z := HALF - THICK * 0.5
	var out := HALF + 0.02
	# the wall either side of the door, and the spandrel over the arch in narrow strips
	for sign_ in [-1.0, 1.0]:
		solid.use("concrete", STONE).box(Vector3(sign_ * (HALF + DOOR) * 0.5, WALL * 0.5, z), Vector3(HALF - DOOR, WALL, THICK))
	var strips := 20
	for i in strips:
		var x := -DOOR + (i + 0.5) * DOOR * 2.0 / strips
		var low := _arch(x)
		solid.use("concrete", STONE).box(Vector3(x, (low + WALL) * 0.5, z), Vector3(DOOR * 2.0 / strips, WALL - low, THICK))
	# striped voussoirs round the arch
	var stones := 13
	for sign_ in [-1.0, 1.0]:
		var centre := Vector2(-sign_ * (ARC - DOOR), SPRING)
		var top := acos((ARC - DOOR) / ARC)
		for i in stones:
			var a := (i + 0.5) / stones * top
			var at := centre + Vector2(sign_ * cos(a), sin(a)) * (ARC + 0.17)
			decor.push()
			decor.move(Vector3(at.x, at.y, z))
			decor.rot_z(sign_ * a)
			decor.use("paint", STONE_DARK if i % 2 == 0 else TRIM).box(Vector3.ZERO, Vector3(0.36, ARC * top / stones, THICK + 0.07))
			decor.pop()
		# frame round the doorway
		decor.use("paint", TRIM).box(Vector3(sign_ * (DOOR + 0.55), 2.85, out), Vector3(0.13, 5.7, 0.07))
		# bands of darker stone
		for y in [0.75, 2.6, 4.55]:
			decor.use("concrete", STONE_DARK).box(Vector3(sign_ * (DOOR + 0.55 + HALF - 1.3) * 0.5, y, HALF + 0.005),
					Vector3(HALF - 1.3 - DOOR - 0.55, 0.42, 0.03))
		_window(decor, sign_ * 4.55)
	decor.use("paint", TRIM).box(Vector3(0.0, 5.7, out), Vector3(DOOR * 2.0 + 1.23, 0.13, 0.07))
	# marble step at the door
	decor.use("paint", TRIM).box(Vector3(0.0, 0.015, HALF + 0.35), Vector3(DOOR * 2.0 + 0.5, 0.03, 1.2))
	# cornice and stepped crenellations
	decor.use("paint", TRIM).box(Vector3(0.0, WALL + 0.08, HALF - THICK * 0.5), Vector3(HALF * 2.0 + 0.12, 0.18, THICK + 0.14))
	var x := -HALF + 1.5
	while x <= HALF - 1.4:
		decor.use("paint", TRIM).box(Vector3(x, WALL + 0.34, z + 0.15), Vector3(0.44, 0.34, 0.22))
		decor.box(Vector3(x, WALL + 0.63, z + 0.15), Vector3(0.24, 0.26, 0.2))
		x += 0.68


static func _window(decor: MeshKit, x: float) -> void:
	var face := HALF + 0.03
	decor.use("paint", TRIM).box(Vector3(x, 2.65, HALF + 0.005), Vector3(1.62, 2.65, 0.05))
	decor.use("dark", SHADE).box(Vector3(x, 2.65, HALF + 0.02), Vector3(1.36, 2.4, 0.04))
	# pointed head
	decor.use("dark", SHADE).tri_flat(Vector3(x - 0.68, 3.85, face + 0.01), Vector3(x + 0.68, 3.85, face + 0.01),
			Vector3(x, 4.65, face + 0.01), Vector3.BACK)
	decor.use("plank", Color("7a5636"))
	for i in 5:
		decor.box(Vector3(x - 0.52 + i * 0.26, 2.65, face + 0.02), Vector3(0.05, 2.4, 0.03))
	for i in 8:
		decor.box(Vector3(x, 1.6 + i * 0.3, face + 0.03), Vector3(1.36, 0.05, 0.03))
	decor.use("paint", TRIM).box(Vector3(x, 1.28, HALF + 0.08), Vector3(1.8, 0.14, 0.2))


static func _minaret(solid: MeshKit, decor: MeshKit) -> void:
	var at := Vector3(HALF - 0.25, 0.0, HALF - 0.25)
	solid.use("concrete", STONE).box(at + Vector3(0, 3.9, 0), Vector3(1.9, 7.8, 1.9))
	for y in [0.2, 3.1, 6.1, 7.75]:
		decor.use("concrete", STONE_DARK).box(at + Vector3(0, y, 0), Vector3(2.06, 0.24, 2.06))
	solid.use("concrete", STONE).cylinder(at + Vector3(0, 7.8, 0), at + Vector3(0, 11.4, 0), 0.7, 0.62, 8)
	# balcony with a rail
	decor.use("paint", DOME).cylinder(at + Vector3(0, 11.2, 0), at + Vector3(0, 11.55, 0), 0.65, 1.05, 12)
	for i in 12:
		var a := i * TAU / 12.0
		decor.use("paint", TRIM).box(at + Vector3(cos(a) * 0.96, 11.85, sin(a) * 0.96), Vector3(0.09, 0.6, 0.09))
	decor.use("paint", TRIM).torus(at + Vector3(0, 12.16, 0), Vector3.UP, 0.96, 0.06, 20, 6)
	decor.use("concrete", STONE).cylinder(at + Vector3(0, 11.5, 0), at + Vector3(0, 13.5, 0), 0.46, 0.4, 8)
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4.0
		decor.use("dark", SHADE).box(at + Vector3(cos(a) * 0.42, 12.55, sin(a) * 0.42), Vector3(0.14, 0.55, 0.14))
	decor.use("paint", DOME).ellipsoid(at + Vector3(0, 13.9, 0), Vector3(0.6, 0.66, 0.6), 8, 14)
	_finial(decor, at + Vector3(0, 14.5, 0), 0.6)


# pole, ball and crescent
static func _finial(decor: MeshKit, at: Vector3, size: float) -> void:
	decor.use("brass", GOLD).cylinder(at, at + Vector3(0, size * 0.9, 0), size * 0.06, size * 0.05, 8)
	decor.ellipsoid(at + Vector3(0, size * 0.4, 0), Vector3.ONE * size * 0.15, 6, 10)
	var centre := at + Vector3(0, size * 1.18, 0)
	for i in 12:
		var a := deg_to_rad(120.0 + i * 25.0)
		var b := deg_to_rad(120.0 + (i + 1) * 25.0)
		var thick: float = size * 0.085 * sin((i + 0.5) / 12.0 * PI) + size * 0.015
		decor.cylinder(centre + Vector3(cos(a), sin(a), 0) * size * 0.3, centre + Vector3(cos(b), sin(b), 0) * size * 0.3,
				thick, thick, 6)


# flat roof with a round opening up into the dome
static func _roof(solid: MeshKit, _decor: MeshKit) -> void:
	var edge := HALF - THICK
	var hole := 4.2
	var steps := 32
	for i in steps:
		var points: Array[Vector2] = []
		for k in [i, i + 1]:
			var a: float = k * TAU / steps
			var way := Vector2(cos(a), sin(a))
			points.append(way * hole)
			points.append(way * (edge / maxf(absf(way.x), absf(way.y))))
		for face in [[WALL, Vector3.UP], [WALL - 0.25, Vector3.DOWN]]:
			var y: float = face[0]
			solid.use("concrete", STONE).quad(Vector3(points[0].x, y, points[0].y), Vector3(points[1].x, y, points[1].y),
					Vector3(points[3].x, y, points[3].y), Vector3(points[2].x, y, points[2].y), face[1])


static func _columns(solid: MeshKit, decor: MeshKit) -> void:
	for x in [-3.6, 3.6]:
		for z in [-3.6, 3.6]:
			var at := Vector3(x, 0.0, z)
			solid.use("concrete", STONE).cylinder(at, at + Vector3(0, WALL - 0.25, 0), 0.34, 0.28, 12)
			decor.use("paint", TRIM).box(at + Vector3(0, 0.14, 0), Vector3(0.85, 0.28, 0.85))
			decor.use("concrete", STONE_DARK).box(at + Vector3(0, WALL - 0.55, 0), Vector3(0.8, 0.22, 0.8))
			decor.cylinder(at + Vector3(0, WALL - 0.95, 0), at + Vector3(0, WALL - 0.66, 0), 0.3, 0.42, 12)


static func _dome(decor: MeshKit) -> void:
	var base := WALL + 1.75
	var radius := 4.4
	decor.use("concrete", STONE).cylinder(Vector3(0, WALL, 0), Vector3(0, base, 0), radius, radius, 32, false, false)
	for i in 16:
		var a := i * TAU / 16.0
		decor.push()
		decor.rot_y(a)
		decor.use("dark", SHADE).box(Vector3(0, WALL + 0.95, radius + 0.01), Vector3(0.36, 0.8, 0.04))
		decor.pop()
	decor.use("paint", TRIM).torus(Vector3(0, base, 0), Vector3.UP, radius + 0.05, 0.14, 40, 6)
	# a pointed, slightly swelling profile turned about the middle, in alternating ribs
	var profile: Array[Vector2] = []
	for j in 13:
		var t := j / 12.0
		var r := radius * cos(t * PI * 0.5) * (1.0 + 0.2 * sin(t * PI))
		profile.append(Vector2(r, base + 4.3 * (0.75 * sin(t * PI * 0.5) + 0.25 * t * t)))
	var ribs := 24
	for i in ribs:
		var a := i * TAU / ribs
		var b := (i + 1) * TAU / ribs
		for j in profile.size() - 1:
			var p := profile[j]
			var q := profile[j + 1]
			var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
			var n := Vector3(cos((a + b) * 0.5) * slope.x, slope.y, sin((a + b) * 0.5) * slope.x)
			var corners := [Vector3(cos(a) * p.x, p.y, sin(a) * p.x), Vector3(cos(b) * p.x, p.y, sin(b) * p.x),
					Vector3(cos(b) * q.x, q.y, sin(b) * q.x), Vector3(cos(a) * q.x, q.y, sin(a) * q.x)]
			decor.use("concrete", DOME if i % 2 == 0 else TRIM).quad(corners[0], corners[1], corners[2], corners[3], n)
			# and the inside, seen from the floor
			decor.use("concrete", STONE).quad(corners[0] * 0.999, corners[1] * 0.999, corners[2] * 0.999, corners[3] * 0.999, -n)
	_finial(decor, Vector3(0, base + 4.25, 0), 1.3)


static func _floor(decor: MeshKit) -> void:
	var side := (HALF - THICK) * 2.0
	decor.use("card", CARPET).box(Vector3(0, 0.012, 0), Vector3(side, 0.024, side))
	var z := -HALF + 1.5
	while z < HALF - 1.0:
		decor.use("card", CARPET_LINE).box(Vector3(0, 0.026, z), Vector3(side - 0.3, 0.004, 0.08))
		z += 1.15


static func _lamps(root: Node3D, lib: MaterialLibrary) -> void:
	var ring := MeshKit.new()
	ring.use("brass", GOLD).torus(Vector3(0, 4.0, 0), Vector3.UP, 1.5, 0.05, 36, 8)
	for i in 4:
		var a := i * TAU / 4.0
		ring.cylinder(Vector3(cos(a) * 1.5, 4.0, sin(a) * 1.5), Vector3(0, 6.4, 0), 0.015, 0.015, 6)
	for i in 16:
		var a := i * TAU / 16.0
		ring.use("tritium", Color("ffd98a")).ellipsoid(Vector3(cos(a) * 1.5, 4.13, sin(a) * 1.5), Vector3(0.06, 0.1, 0.06), 6, 8)
	var node := MeshInstance3D.new()
	node.mesh = ring.build(lib)
	root.add_child(node)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 3.8, 0)
	light.omni_range = 11.0
	light.light_energy = 1.6
	light.light_color = Color(1.0, 0.85, 0.6)
	light.shadow_enabled = false
	root.add_child(light)
