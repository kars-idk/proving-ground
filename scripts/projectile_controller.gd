class_name ProjectileController
extends Node3D



const MAX_STEP: = 1.0 / 120.0
const MAX_LIFE: = 4.0
const TRACERS: = 10
const PATHS_KEPT: = 14
const PATH_SECONDS: = 10.0
const MOA: = 0.000290888


class Bullet:
	var position: = Vector3.ZERO
	var velocity: = Vector3.ZERO
	var bc: = 0.15
	var damage: = 40.0
	var v0: = 800.0
	var age: = 0.0
	var travelled: = 0.0
	var origin: = Vector3.ZERO
	var tracer: = false
	var penetrations: = 0
	var bounces: = 0
	var exclude: Array[RID] = []
	var path: = PackedVector3Array()
	var dead: = false


var hits: HitDetectionController
var bullets: Array[Bullet] = []
var last_range: = 0.0

var _tracers: Array[MeshInstance3D] = []
var _paths: Array = []
var _lines: = ImmediateMesh.new()
var _line_node: MeshInstance3D
var _rng: = RandomNumberGenerator.new()


func _ready() -> void:
	var glow: = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.62, 0.22)
	glow.disable_fog = true
	var rod: = BoxMesh.new()
	rod.size = Vector3(1, 1, 1)
	rod.material = glow
	for i in TRACERS:
		var node: = MeshInstance3D.new()
		node.mesh = rod
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_tracers.append(node)
	var line_material: = StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(0.2, 1.0, 0.9)
	line_material.disable_fog = true
	_line_node = MeshInstance3D.new()
	_line_node.mesh = _lines
	_line_node.material_override = line_material
	_line_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line_node)



func fire(eye: Vector3, muzzle: Vector3, direction: Vector3, stats: Dictionary, tracer: bool,
		speed_scale: float, show_path: bool) -> void:
	var spread: float = stats["moa"] * MOA * 0.32
	var side: = direction.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	var up: = side.cross(direction).normalized()
	var aim: = (direction + side * _rng.randfn(0.0, spread) + up * _rng.randfn(0.0, spread)).normalized()
	var bullet: = Bullet.new()
	bullet.v0 = stats["velocity"] * speed_scale
	bullet.velocity = aim * (bullet.v0 * _rng.randf_range(0.994, 1.006))
	bullet.bc = stats["bc"]
	bullet.damage = stats["damage"]
	bullet.position = muzzle
	bullet.origin = muzzle
	bullet.tracer = tracer
	if show_path:
		bullet.path.append(muzzle)
	if hits.trace(bullet, eye, muzzle):
		return
	bullets.append(bullet)


func update(delta: float, gravity_scale: float, camera_position: Vector3) -> void:
	var gravity: = Ballistics.GRAVITY * gravity_scale
	for bullet in bullets:
		var left: = delta
		while left > 1e-06 and not bullet.dead:
			var step: = minf(left, MAX_STEP)
			left -= step
			_advance(bullet, step, gravity)
	var alive: Array[Bullet] = []
	for bullet in bullets:
		if not bullet.dead:
			alive.append(bullet)
		elif bullet.path.size() > 1:
			_paths.append([bullet.path, PATH_SECONDS])
	bullets = alive
	_draw_tracers(camera_position)
	_draw_paths(delta)


func _advance(bullet: Bullet, step: float, gravity: float) -> void:
	var mid: = bullet.velocity + Ballistics.acceleration(bullet.velocity, bullet.bc, gravity) * step * 0.5
	var from: = bullet.position
	var to: = from + mid * step
	bullet.velocity += Ballistics.acceleration(mid, bullet.bc, gravity) * step
	bullet.age += step
	if hits.trace(bullet, from, to):
		bullet.dead = true
		return

	if bullet.position == from:
		bullet.position = to
	bullet.travelled += from.distance_to(bullet.position)
	if not bullet.path.is_empty():
		bullet.path.append(bullet.position)
	if bullet.age > MAX_LIFE or bullet.position.y < -5.0 or bullet.velocity.length() < 40.0:
		bullet.dead = true


func clear() -> void:
	bullets.clear()
	_paths.clear()
	_lines.clear_surfaces()
	for node in _tracers:
		node.visible = false


func _draw_tracers(camera_position: Vector3) -> void:
	var used: = 0
	for bullet in bullets:
		if not bullet.tracer or used >= TRACERS or bullet.travelled < 6.0:
			continue
		var direction: = bullet.velocity.normalized()
		var length: = minf(bullet.travelled - 4.0, 7.0)
		var centre: = bullet.position - direction * length * 0.5
		var width: = maxf(0.008, centre.distance_to(camera_position) * 0.0011)
		var up: = Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
		var node: = _tracers[used]
		node.global_transform = Transform3D(Basis.looking_at(direction, up).scaled_local(Vector3(width, width, length)), centre)
		node.visible = true
		used += 1
	for i in range(used, TRACERS):
		_tracers[i].visible = false


func _draw_paths(delta: float) -> void:
	for entry in _paths:
		entry[1] -= delta
	while _paths.size() > PATHS_KEPT or (not _paths.is_empty() and _paths[0][1] <= 0.0):
		_paths.pop_front()
	_lines.clear_surfaces()
	var lines: Array = []
	for entry in _paths:
		lines.append(entry[0])
	for bullet in bullets:
		if bullet.path.size() > 1:
			lines.append(bullet.path)
	if lines.is_empty():
		return
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for path in lines:
		for i in range(1, path.size()):
			_lines.surface_add_vertex(path[i - 1])
			_lines.surface_add_vertex(path[i])
	_lines.surface_end()
