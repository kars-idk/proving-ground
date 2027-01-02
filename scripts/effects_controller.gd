class_name EffectsController
extends Node3D


const FLASH_SHADER: = preload("res://shaders/flash.gdshader")
const CASINGS: = 30
const MARKS: = 90

const IMPACTS: Dictionary = {
	"concrete": [Color(0.7, 0.68, 0.63), 1.0, Color(0.48, 0.46, 0.42), false],
	"wood": [Color(0.68, 0.55, 0.38), 0.8, Color(0.5, 0.36, 0.2), false],
	"dirt": [Color(0.48, 0.39, 0.27), 1.7, Color(0.3, 0.23, 0.14), false],
	"metal": [Color(0.55, 0.55, 0.55), 0.35, Color(1.0, 0.68, 0.28), true],
	"steel": [Color(0.72, 0.72, 0.72), 0.45, Color(1.0, 0.76, 0.34), true],
	"paper": [Color(0.86, 0.83, 0.76), 0.3, Color(0.86, 0.83, 0.76), false],
	"dummy": [Color(0.62, 0.5, 0.34), 0.55, Color(0.46, 0.34, 0.2), false],
	}

var audio: AudioController
var heat: = 0.0
# true while looking through a magnified optic: the flash must not light the tube
var through_tube: = false

var _lib: MaterialLibrary
var _cards: Node3D
var _face: MeshInstance3D
var _card_materials: Array[ShaderMaterial] = []
var _light: OmniLight3D
var _smoke: CPUParticles3D
var _flash_frames: = 0
var _casings: Array = []
var _casing_next: = 0
var _marks: Array[MeshInstance3D] = []
var _mark_next: = 0
var _hole_material: StandardMaterial3D
var _scuff_material: StandardMaterial3D
var _dust: Array[CPUParticles3D] = []
var _debris: Array[CPUParticles3D] = []
var _dust_next: = 0
var _debris_next: = 0
var _laser: MeshInstance3D
var _beam: MeshInstance3D
var _beam_material: ShaderMaterial
var _soft: GradientTexture2D
var _rng: = RandomNumberGenerator.new()


func setup(lib: MaterialLibrary) -> void:
	_lib = lib
	_soft = _radial_texture()
	_build_particles()
	_build_casings()
	_build_marks()
	_build_laser()



func attach(rig: GunRig) -> void:
	var holder: = Node3D.new()
	holder.position = rig.muzzle
	rig.add_child(holder)
	_cards = Node3D.new()
	_cards.visible = false
	holder.add_child(_cards)
	_card_materials.clear()
	_face = _card(Vector2(0.17, 0.17), Basis.IDENTITY, Vector3(0, 0, -0.03), 0.0)
	_card(Vector2(0.26, 0.1), Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, - PI / 2.0), Vector3(0, 0, -0.11), 1.0)
	_card(Vector2(0.26, 0.1), Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, -0.11), 1.0)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.03, -0.09)
	_light.light_color = Color(1.0, 0.72, 0.4)
	_light.omni_range = 7.0
	_light.omni_attenuation = 1.4
	_light.visible = false
	holder.add_child(_light)
	_smoke = _emitter(26, 1.2, 0.05, 0.09, _soft_material())
	_smoke.one_shot = false
	_smoke.explosiveness = 0.0
	_smoke.direction = Vector3(0, 0.15, -1)
	_smoke.spread = 13.0
	_smoke.initial_velocity_min = 0.3
	_smoke.initial_velocity_max = 1.1
	_smoke.damping_min = 0.8
	_smoke.damping_max = 1.6
	_smoke.gravity = Vector3(0, 0.28, 0)
	_smoke.color = Color(0.78, 0.77, 0.75, 0.1)
	_smoke.layers = 2
	holder.add_child(_smoke)


func muzzle_flash(suppressed: bool, aiming: = 0.0) -> void:
	heat = minf(1.0, heat + (0.2 if suppressed else 0.12))
	if _cards == null:
		return
	_flash_frames = 2
	_cards.visible = true
	# every flash is its own shape, and some rounds throw a much bigger one
	var size: = (0.22 if suppressed else 1.0) * _rng.randf_range(0.55, 1.2) * (1.45 if _rng.randf() < 0.16 else 1.0) * lerpf(1.0, 0.7, aiming)
	_cards.scale = Vector3.ONE * size
	_face.rotation.z = _rng.randf() * TAU
	for material in _card_materials:
		material.set_shader_parameter("seed", _rng.randf())
	_light.light_energy = 0.15 if suppressed else _rng.randf_range(0.7, 1.9)
	# layer 2 is the rifle itself
	_light.light_cull_mask = 0xFFFFD if through_tube else 0xFFFFF
	_light.visible = true


func eject_casing(position_world: Vector3, velocity: Vector3, orientation: Basis) -> void:
	var casing: Dictionary = _casings[_casing_next]
	_casing_next = (_casing_next + 1) % CASINGS
	var node: MeshInstance3D = casing["node"]
	node.global_transform = Transform3D(orientation * Basis(Vector3.RIGHT, - PI / 2.0) * Basis.from_scale(Vector3.ONE * 0.88), position_world)
	node.visible = true
	casing["velocity"] = velocity
	casing["axis"] = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	casing["spin"] = _rng.randf_range(12.0, 30.0)
	casing["life"] = 8.0
	casing["bounces"] = 0
	casing["resting"] = false



# a little dust thrown up by muzzle blast
func puff(point: Vector3, normal: Vector3) -> void:
	var dust: = _dust[_dust_next]
	_dust_next = (_dust_next + 1) % _dust.size()
	dust.global_position = point + normal * 0.03
	dust.direction = (normal + Vector3.UP * 0.3).normalized()
	dust.color = Color(0.7, 0.66, 0.58, 0.22)
	dust.scale_amount_min = 0.08
	dust.scale_amount_max = 0.22
	dust.restart()
	dust.emitting = true


func impact(point: Vector3, normal: Vector3, surface: String, direction: Vector3, leave_mark: bool) -> void:
	var look: Array = IMPACTS.get(surface, IMPACTS["concrete"])
	var dust: = _dust[_dust_next]
	_dust_next = (_dust_next + 1) % _dust.size()
	dust.global_position = point + normal * 0.02
	dust.direction = (normal * 1.5 + Vector3.UP * 0.4).normalized()
	dust.color = look[0]
	dust.scale_amount_min = 0.06 * look[1]
	dust.scale_amount_max = 0.16 * look[1]
	dust.restart()
	dust.emitting = true
	var debris: = _debris[_debris_next]
	_debris_next = (_debris_next + 1) % _debris.size()
	debris.global_position = point + normal * 0.01
	debris.direction = (direction.bounce(normal) + normal).normalized()
	debris.color = look[2]
	var hot: bool = look[3]
	debris.initial_velocity_min = 3.0 if hot else 1.2
	debris.initial_velocity_max = 9.0 if hot else 4.0
	debris.lifetime = 0.28 if hot else 0.55
	debris.restart()
	debris.emitting = true
	if not leave_mark:
		return
	var mark: = _marks[_mark_next]
	_mark_next = (_mark_next + 1) % MARKS
	var up: = Vector3.UP if absf(normal.y) < 0.98 else Vector3.FORWARD
	var facing: = Basis.looking_at(- normal, up) * Basis(Vector3.BACK, _rng.randf() * TAU)
	var size: = _rng.randf_range(0.85, 1.2) * (1.6 if surface == "dirt" else 1.0)
	mark.global_transform = Transform3D(facing.scaled_local(Vector3.ONE * size), point + normal * 0.006)
	mark.material_override = _scuff_material if surface == "metal" or surface == "steel" else _hole_material
	mark.visible = true


# A real laser is invisible in clean air: you see a small hot dot where it lands, a
# grainy glow around it, and only a faint thread of the beam near the module and in smoke.
func set_laser(on: bool, from: Vector3, direction: Vector3, camera_position: Vector3) -> void:
	_laser.visible = false
	_beam.visible = false
	if not on:
		return
	var query: = PhysicsRayQueryParameters3D.create(from, from + direction * 300.0, 9 | Soldier.HIT_LAYER)
	query.collide_with_areas = true
	var hit: = get_world_3d().direct_space_state.intersect_ray(query)
	var reach: = 60.0
	if not hit.is_empty():
		var normal: Vector3 = hit["normal"]
		if normal.dot(direction) > 0.0:
			normal = - normal
		var point: Vector3 = hit["position"] + normal * 0.004
		reach = from.distance_to(point)
		# a real spot: small, and it looks smaller the further away it lands
		var size: = 0.009 + camera_position.distance_to(point) * 0.0016
		var side: = normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
		_laser.global_transform = Transform3D(Basis(side, normal.cross(side), normal) * Basis.from_scale(Vector3.ONE * size), point)
		_laser.visible = true
	var length: = minf(reach, 45.0)
	if length < 0.15:
		return
	var middle: = from + direction * length * 0.5
	var across: = direction.cross(camera_position - middle).normalized()
	if across.length() < 0.5:
		return
	var face: = across.cross(direction).normalized()
	_beam.global_transform = Transform3D(Basis(across * 0.0028, direction * length, face), middle)
	_beam_material.set_shader_parameter("strength", 0.2 + heat * 0.35)
	_beam_material.set_shader_parameter("metres", length)
	_beam.visible = true



func update(delta: float) -> void:
	if _flash_frames > 0:
		_flash_frames -= 1
	elif _cards:
		_cards.visible = false
		_light.visible = false
	heat = maxf(0.0, heat - delta * 0.28)
	if _smoke:
		_smoke.emitting = heat > 0.16
		_smoke.color.a = clampf(heat * 0.14, 0.02, 0.13)
	for casing in _casings:
		_move_casing(casing, delta)


func clear() -> void:
	heat = 0.0
	for mark in _marks:
		mark.visible = false
	for casing in _casings:
		casing["life"] = 0.0
		casing["node"].visible = false


func _move_casing(casing: Dictionary, delta: float) -> void:
	var node: MeshInstance3D = casing["node"]
	if not node.visible:
		return
	casing["life"] -= delta
	if casing["life"] <= 0.0:
		node.visible = false
		return
	if casing["resting"]:
		return
	var velocity: Vector3 = casing["velocity"]
	velocity.y -= Ballistics.GRAVITY * delta
	var at: = node.global_position + velocity * delta

	var floor_height: = 0.03 if absf(at.x) < 12.0 and at.z > -0.5 and at.z < 6.1 else 0.006
	if at.y < floor_height:
		at.y = floor_height
		if casing["bounces"] == 0 and audio:
			audio.play_at("casing", at, -8.0, _rng.randf_range(0.9, 1.12))
		casing["bounces"] += 1
		if velocity.y < -0.5 and casing["bounces"] < 4:
			velocity = Vector3(velocity.x * 0.55, - velocity.y * 0.32, velocity.z * 0.55)
			casing["spin"] *= 0.7
		else:
			casing["resting"] = true
			node.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3.ONE * 0.88), at)
			return
	casing["velocity"] = velocity
	var basis: = Basis(casing["axis"], casing["spin"] * delta) * node.global_transform.basis
	node.global_transform = Transform3D(basis.orthonormalized().scaled_local(Vector3.ONE * 0.88), at)


func _card(size: Vector2, facing: Basis, offset: Vector3, stretch: float) -> MeshInstance3D:
	var mesh: = QuadMesh.new()
	mesh.size = size
	var material: = ShaderMaterial.new()
	material.shader = FLASH_SHADER
	material.set_shader_parameter("stretch", stretch)
	material.set_shader_parameter("z_clip", MaterialLibrary.VIEW_Z_CLIP)
	_card_materials.append(material)
	var node: = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = Transform3D(facing, offset)
	node.layers = 2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cards.add_child(node)
	return node


func _radial_texture() -> GradientTexture2D:
	var gradient: = Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.55, Color(1, 1, 1, 0.6))
	var texture: = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _soft_material() -> StandardMaterial3D:
	var material: = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _soft
	return material


func _emitter(amount: int, lifetime: float, scale_min: float, scale_max: float, material: Material, mesh: PrimitiveMesh = null) -> CPUParticles3D:
	if mesh == null:
		mesh = QuadMesh.new()
	mesh.material = material
	var emitter: = CPUParticles3D.new()
	emitter.mesh = mesh
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.one_shot = true
	emitter.explosiveness = 0.92
	emitter.local_coords = false
	emitter.emitting = false
	emitter.scale_amount_min = scale_min
	emitter.scale_amount_max = scale_max
	var fade: = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	emitter.color_ramp = fade
	var grow: = Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	emitter.scale_amount_curve = grow
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter


func _build_particles() -> void:
	var soft: = _soft_material()
	for i in 8:
		var dust: = _emitter(12, 0.9, 0.06, 0.16, soft)
		dust.spread = 40.0
		dust.initial_velocity_min = 0.4
		dust.initial_velocity_max = 1.9
		dust.damping_min = 1.5
		dust.damping_max = 3.0
		dust.gravity = Vector3(0, -0.7, 0)
		add_child(dust)
		_dust.append(dust)
	var flat: = StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.vertex_color_use_as_albedo = true
	for i in 8:
		var shard: = BoxMesh.new()
		shard.size = Vector3(0.008, 0.038, 0.008)
		var debris: = _emitter(9, 0.4, 0.5, 1.2, flat, shard)
		debris.color_ramp = null
		debris.scale_amount_curve = null
		debris.spread = 48.0
		debris.gravity = Vector3(0, -9.8, 0)
		debris.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
		add_child(debris)
		_debris.append(debris)


func _build_casings() -> void:
	var kit: = MeshKit.new()
	kit.use("brass", Color("c49a45"))
	kit.cylinder(Vector3(0, -0.022, 0), Vector3(0, 0.012, 0), 0.005, 0.0048, 8, true, false)
	kit.cylinder(Vector3(0, 0.012, 0), Vector3(0, 0.022, 0), 0.0048, 0.0033, 8, false, true)
	var mesh: = kit.build(_lib)
	for i in CASINGS:
		var node: = MeshInstance3D.new()
		node.mesh = mesh
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_casings.append({ "node": node, "velocity": Vector3.ZERO, "axis": Vector3.UP, "spin": 0.0,
				"life": 0.0, "bounces": 0, "resting": true })


func _mark_material(core: Color, rim: Color) -> StandardMaterial3D:
	var image: = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d: = Vector2(x - 15.5, y - 15.5).length() / 15.5
			d *= 1.0 + 0.18 * sin(atan2(y - 15.5, x - 15.5) * 5.0)
			var colour: = Color(rim.r, rim.g, rim.b, rim.a * clampf((1.0 - d) * 2.5, 0.0, 1.0))
			if d < 0.42:
				colour = core
			image.set_pixel(x, y, colour)
	image.generate_mipmaps()
	var material: = StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	return material


func _build_marks() -> void:
	_hole_material = _mark_material(Color(0.05, 0.04, 0.03, 1.0), Color(0.24, 0.2, 0.15, 0.9))
	_scuff_material = _mark_material(Color(0.22, 0.22, 0.23, 1.0), Color(0.72, 0.72, 0.74, 0.8))
	var quad: = QuadMesh.new()
	quad.size = Vector2(0.036, 0.036)
	for i in MARKS:
		var node: = MeshInstance3D.new()
		node.mesh = quad
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_marks.append(node)


func _build_laser() -> void:
	var quad: = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var dot: = Shader.new()
	dot.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
float grain(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// speckle: the sparkle coherent light makes on any rough surface
	float speckle = grain(floor(UV * 11.0) + floor(TIME * 24.0) * 7.13);
	float core = exp(-r * r * 17.0);
	float glow = exp(-r * r * 4.2) * (0.3 + 0.65 * speckle) * (1.0 - smoothstep(0.75, 1.0, r));
	ALBEDO = mix(vec3(1.6, 0.03, 0.02), vec3(2.4, 0.9, 0.8), smoothstep(0.55, 1.0, core));
	ALPHA = clamp(core * 1.25 + glow, 0.0, 1.0);
}"""
	var skin: = ShaderMaterial.new()
	skin.shader = dot
	skin.render_priority = 2
	quad.material = skin
	_laser = MeshInstance3D.new()
	_laser.mesh = quad
	_laser.visible = false
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_laser)

	var strip: = QuadMesh.new()
	strip.size = Vector2(1.0, 1.0)
	var beam: = Shader.new()
	beam.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
uniform float strength = 0.1;
uniform float metres = 10.0;
void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - UV.y;
	ALBEDO = vec3(1.0, 0.05, 0.03);
	ALPHA = across * across * strength * (1.0 - along * 0.75) * smoothstep(0.08, 0.7, along * metres);
}"""
	_beam_material = ShaderMaterial.new()
	_beam_material.shader = beam
	strip.material = _beam_material
	_beam = MeshInstance3D.new()
	_beam.mesh = strip
	_beam.visible = false
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)

