class_name BloodEffects
extends Node3D
# What a bullet does to a player: a quick spray and mist at the wound, spatter on
# whatever stands behind, and a slowly spreading pool under a body. All pooled.

const SPRAYS := 6
const MARKS := 40
const POOLS := 6

var _sprays: Array[CPUParticles3D] = []
var _mists: Array[CPUParticles3D] = []
var _marks: Array[MeshInstance3D] = []
var _pools: Array[MeshInstance3D] = []
var _growing: Array = []  # [node, age, size, start transform]
var _waiting: Array = []  # [soldier, seconds left] before a pool starts under them
var _spray_next := 0
var _mark_next := 0
var _pool_next := 0
var _rng := RandomNumberGenerator.new()
var _splats: Array[StandardMaterial3D] = []
var _pool_material: StandardMaterial3D


func _ready() -> void:
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color(0.32, 0.008, 0.008)
	drop_material.roughness = 0.25
	var drop := SphereMesh.new()
	drop.radius = 0.012
	drop.height = 0.038
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = drop_material
	var soft := StandardMaterial3D.new()
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soft.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	soft.billboard_keep_scale = true
	soft.vertex_color_use_as_albedo = true
	soft.albedo_texture = ImageTexture.create_from_image(_blot(64, 3, 0.16, 120, 0.8))
	var card := QuadMesh.new()
	card.material = soft
	for i in SPRAYS:
		var spray := _burst(34, 0.65, drop)
		spray.spread = 30.0
		spray.initial_velocity_min = 1.0
		spray.initial_velocity_max = 3.8
		spray.gravity = Vector3(0, -9.8, 0)
		spray.scale_amount_min = 0.5
		spray.scale_amount_max = 1.7
		spray.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
		_sprays.append(spray)
		var mist := _burst(12, 0.45, card)
		mist.spread = 38.0
		mist.initial_velocity_min = 0.3
		mist.initial_velocity_max = 1.3
		mist.damping_min = 2.0
		mist.damping_max = 4.0
		mist.gravity = Vector3(0, -0.8, 0)
		mist.scale_amount_min = 0.14
		mist.scale_amount_max = 0.36
		mist.color = Color(0.42, 0.015, 0.012, 0.95)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		mist.color_ramp = fade
		_mists.append(mist)

	for k in 4:
		_splats.append(_stain(_blot(128, 11 + k, 0.2, 46, 1.0)))
	_pool_material = _stain(_blot(128, 5, 0.52, 6, 1.0))
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	for i in MARKS:
		_marks.append(_flat(quad))
	for i in POOLS:
		_pools.append(_flat(quad))


func _burst(amount: int, lifetime: float, mesh: Mesh) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.mesh = mesh
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.one_shot = true
	emitter.explosiveness = 0.95
	emitter.local_coords = false
	emitter.emitting = false
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)
	return emitter


func _flat(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.visible = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _stain(image: Image) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.albedo_color = Color(0.17, 0.004, 0.0)
	m.roughness = 0.16
	m.metallic_specular = 0.35
	return m


# A ragged blot with stray droplets, white with the shape in the alpha channel.
func _blot(size: int, seed_value: int, core: float, drops: int, softness: float) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var half := size * 0.5
	var spots: Array = []
	if core > 0.0:
		spots.append([Vector2(half, half), size * core * 0.62])
		for i in 9:
			var a := rng.randf() * TAU
			spots.append([Vector2(half, half) + Vector2(cos(a), sin(a)) * size * core * 0.55,
					size * core * rng.randf_range(0.18, 0.36)])
	for i in drops:
		var a := rng.randf() * TAU
		var r := pow(rng.randf(), 0.8) * half * 0.9
		spots.append([Vector2(half, half) + Vector2(cos(a), sin(a)) * r,
				rng.randf_range(0.008, 0.05) * size * (1.15 - r / half)])
	for spot in spots:
		var centre: Vector2 = spot[0]
		var radius: float = maxf(spot[1], 0.8)
		for y in range(maxi(0, int(centre.y - radius - 1)), mini(size, int(centre.y + radius + 2))):
			for x in range(maxi(0, int(centre.x - radius - 1)), mini(size, int(centre.x + radius + 2))):
				var d := Vector2(x, y).distance_to(centre) / radius
				# softness 1 = crisp edge about a pixel wide, lower = faded puff
				var a := clampf((1.0 - d) * radius, 0.0, 1.0) if softness >= 1.0 else clampf(1.0 - d, 0.0, 1.0) * softness
				if a > image.get_pixel(x, y).a:
					image.set_pixel(x, y, Color(1, 1, 1, a))
	image.generate_mipmaps()
	return image


func _place(node: MeshInstance3D, point: Vector3, normal: Vector3, size: float) -> void:
	var up := Vector3.UP if absf(normal.y) < 0.98 else Vector3.FORWARD
	var facing := Basis.looking_at(-normal, up) * Basis(Vector3.BACK, _rng.randf() * TAU)
	node.global_transform = Transform3D(facing.scaled_local(Vector3.ONE * size), point + normal * 0.008)
	node.visible = true


func hit(point: Vector3, direction: Vector3, heavy: bool) -> void:
	if not Settings.flag("blood"):
		return
	var spray := _sprays[_spray_next]
	var mist := _mists[_spray_next]
	_spray_next = (_spray_next + 1) % SPRAYS
	# most leaves with the bullet, a little comes back at the shooter
	spray.global_position = point + direction * 0.12
	spray.direction = (direction + Vector3.UP * 0.25).normalized()
	spray.restart()
	spray.emitting = true
	mist.global_position = point - direction * 0.03
	mist.direction = (-direction + Vector3.UP * 0.3).normalized()
	mist.restart()
	mist.emitting = true

	var space := get_world_3d().direct_space_state
	for k in (3 if heavy else 2):
		var spread := Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(-0.3, 0.06), _rng.randf_range(-0.16, 0.16))
		var query := PhysicsRayQueryParameters3D.create(point, point + (direction + spread).normalized() * 3.0, 1)
		var found := space.intersect_ray(query)
		if not found.is_empty():
			var mark := _marks[_mark_next]
			_mark_next = (_mark_next + 1) % MARKS
			mark.material_override = _splats[_rng.randi() % _splats.size()]
			_place(mark, found["position"], found["normal"], _rng.randf_range(0.2, 0.5) * (1.4 if heavy else 1.0))
	# drips on the ground under the wound
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 2.5, 1))
	if not below.is_empty():
		var drip := _marks[_mark_next]
		_mark_next = (_mark_next + 1) % MARKS
		drip.material_override = _splats[_rng.randi() % _splats.size()]
		_place(drip, below["position"], below["normal"], _rng.randf_range(0.18, 0.32))


func pool(at: Vector3) -> void:
	if not Settings.flag("blood"):
		return
	var below := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 2.0, 1))
	if below.is_empty():
		return
	var node := _pools[_pool_next]
	_pool_next = (_pool_next + 1) % POOLS
	_growing = _growing.filter(func(entry): return entry[0] != node)
	node.material_override = _pool_material
	_place(node, below["position"] + Vector3.UP * 0.001, below["normal"], 0.1)
	_growing.append([node, 0.0, _rng.randf_range(1.3, 1.7), node.global_transform])


# The pool starts once the body has finished falling.
func pool_under(man: Soldier) -> void:
	_waiting.append([man, 1.1])


func clear() -> void:
	_waiting.clear()
	_growing.clear()
	for node in _marks + _pools:
		node.visible = false


func _process(delta: float) -> void:
	for entry in _waiting:
		entry[1] -= delta
		if entry[1] <= 0.0 and is_instance_valid(entry[0]) and not entry[0].alive:
			pool(entry[0].torso_position())
	_waiting = _waiting.filter(func(entry): return entry[1] > 0.0 and is_instance_valid(entry[0]))
	for entry in _growing:
		entry[1] += delta
		var t: float = clampf((entry[1] - 0.5) / 5.0, 0.0, 1.0)
		var size: float = lerpf(1.0, entry[2] / 0.1, 1.0 - pow(1.0 - t, 2.0))
		var start: Transform3D = entry[3]
		entry[0].global_transform = Transform3D(start.basis.scaled_local(Vector3(size, size, 1.0)), start.origin)
	_growing = _growing.filter(func(entry): return entry[1] < 6.0)
