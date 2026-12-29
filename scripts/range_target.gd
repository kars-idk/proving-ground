class_name RangeTarget
extends Node3D


enum Kind { STEEL_PLATE, STEEL_SILHOUETTE, PAPER, DUMMY, MOVER }


const SILHOUETTE: Array = [-0.2, 0.0, 0.2, 0.0, 0.225, 0.4, 0.17, 0.52, 0.08, 0.56, 0.08, 0.73,
		0.05, 0.77, -0.05, 0.77, -0.08, 0.73, -0.08, 0.56, -0.17, 0.52, -0.225, 0.4]
const PLATE_RADIUS: = 0.15
const PAPER_HALF: = 0.25
const ZONE_MULTIPLIER: Dictionary = { "HEAD": 3.0, "THORAX": 1.0, "STOMACH": 0.85, "ARM": 0.55 }

var kind: int = Kind.STEEL_PLATE
var health: = 100.0
var down: = false
var angle: = 0.0
var omega: = 0.0
var offset_y: = 0.0
var _timer: = 0.0
var _travel: = 0.0
var plate: Node3D
var _holes: Array[MeshInstance3D] = []


func setup(target_kind: int, pivot: Vector3, outline_offset: float, lib: MaterialLibrary) -> void:
	kind = target_kind
	position = pivot
	offset_y = outline_offset
	plate = Node3D.new()
	add_child(plate)
	var kit: = MeshKit.new()
	var steel: = kind == Kind.STEEL_PLATE or kind == Kind.STEEL_SILHOUETTE
	match kind:
		Kind.STEEL_PLATE:
			kit.use("paint", Color("e8e4da"))
			kit.cylinder(Vector3(0, offset_y, -0.008), Vector3(0, offset_y, 0.008), PLATE_RADIUS, PLATE_RADIUS, 28)
			kit.use("paint", Color("d8552e"))
			kit.disc(Vector3(0, offset_y, 0.0085), Vector3.BACK, 0.0, 0.05, 24)
		Kind.PAPER:
			kit.use("card", Color("d9cdb0"))
			kit.box(Vector3(0, offset_y, 0), Vector3(PAPER_HALF * 2 + 0.04, PAPER_HALF * 2 + 0.04, 0.006))
			for k in range(9, 0, -1):
				var r: = k * 0.025
				kit.use("card", Color("1c1c1c") if k <= 4 else Color("e9e2cc"))
				kit.disc(Vector3(0, offset_y, 0.0035 + (10 - k) * 0.0001), Vector3.BACK, r - 0.025, r - 0.002, 32)
		_:
			var profile: = []
			for i in range(0, SILHOUETTE.size(), 2):
				profile.append(SILHOUETTE[i])
				profile.append(SILHOUETTE[i + 1] + offset_y)
			var paint: = Color("e3ded2") if steel else Color("b08a56")
			kit.use("paint" if steel else "card", paint)
			kit.plate(profile, 0.009, 0.002)
			kit.use("paint", Color("c9452a"))
			kit.disc(Vector3(0, offset_y + 0.4, 0.0095), Vector3.BACK, 0.055, 0.066, 24)
			kit.disc(Vector3(0, offset_y + 0.65, 0.0095), Vector3.BACK, 0.03, 0.038, 20)
	var mesh: = MeshInstance3D.new()
	mesh.mesh = kit.build(lib)
	plate.add_child(mesh)
	var body: = StaticBody3D.new()
	body.set_meta("target", self)
	body.set_meta("surface", "steel" if steel else ("paper" if kind == Kind.PAPER else "dummy"))
	var shape: = CollisionShape3D.new()
	var faces: ConcavePolygonShape3D = mesh.mesh.create_trimesh_shape()
	faces.backface_collision = true
	shape.shape = faces
	body.add_child(shape)
	plate.add_child(body)


func reset() -> void:
	health = 100.0
	down = false
	angle = 0.0
	omega = 0.0
	plate.rotation = Vector3.ZERO
	for hole in _holes:
		hole.queue_free()
	_holes.clear()


func update(delta: float) -> void:
	match kind:
		Kind.STEEL_PLATE, Kind.STEEL_SILHOUETTE:
			if absf(angle) < 0.0005 and absf(omega) < 0.005:
				angle = 0.0
				omega = 0.0
			else:
				var length: = 0.45 if kind == Kind.STEEL_PLATE else 0.62
				for i in 4:
					var h: = delta / 4.0
					omega += (- (9.81 / length) * sin(angle) - 1.2 * omega) * h
					angle += omega * h
			plate.rotation.x = angle
		Kind.DUMMY, Kind.MOVER:
			if down:
				_timer -= delta
				if _timer <= 0.0:
					down = false
					health = 100.0
			var goal: = -1.5 if down else 0.0
			angle = lerpf(angle, goal, 1.0 - exp(-11.0 * delta))
			plate.rotation.x = angle
			if kind == Kind.MOVER:
				_travel += delta
				position.x = 9.0 * sin(_travel * 0.26)



func hit(point: Vector3, direction: Vector3, momentum: float, base_damage: float, lib: MaterialLibrary) -> Dictionary:
	var local: = plate.global_transform.affine_inverse() * point
	var x: = local.x
	var y: = local.y - offset_y
	var result: = { "zone": "", "damage": 0.0, "killed": false, "score": 0 }
	match kind:
		Kind.STEEL_PLATE:
			result["zone"] = "CENTRE" if Vector2(x, y).length() < 0.05 else "PLATE"
			omega += momentum * 0.55
			if local.z > 0.0:
				_add_mark(local, 0.0093, 0.011, Color("55585c"), lib)
		Kind.PAPER:
			var score: = maxi(0, 10 - int(Vector2(x, y).length() / 0.025))
			result["zone"] = "RING %d" % score
			result["score"] = score
			_add_mark(local, 0.0052, 0.0045, Color("050505"), lib)
		_:
			var zone: = "STOMACH"
			if y > 0.56:
				zone = "HEAD"
			elif absf(x) > 0.16:
				zone = "ARM"
			elif y > 0.3:
				zone = "THORAX"
			result["zone"] = zone
			result["damage"] = base_damage * ZONE_MULTIPLIER[zone]
			if kind == Kind.STEEL_SILHOUETTE:
				omega += momentum * 0.45
				if local.z > 0.0:
					_add_mark(local, 0.0102, 0.011, Color("55585c"), lib)
			elif not down:
				health -= result["damage"]
				if health <= 0.0:
					down = true
					_timer = 4.0
					result["killed"] = true
	return result



func _add_mark(local: Vector3, depth: float, radius: float, color: Color, lib: MaterialLibrary) -> void:
	var kit: = MeshKit.new()
	kit.use("dark", color)
	kit.disc(Vector3(local.x, local.y, depth), Vector3.BACK, 0.0, radius, 9)
	var hole: = MeshInstance3D.new()
	hole.mesh = kit.build(lib)
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.add_child(hole)
	_holes.append(hole)
	if _holes.size() > 60:
		_holes.pop_front().queue_free()
