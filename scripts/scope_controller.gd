class_name ScopeController
extends Node


const REFLEX_SHADER: = preload("res://shaders/reflex.gdshader")
const SCOPE_SHADER: = preload("res://shaders/scope.gdshader")
const THERMAL_LAYER: = 1 << 10   # the thermal sight's camera; warm things light up for it

var viewport: SubViewport
var camera: Camera3D
var material: ShaderMaterial
var optic: = 0
var zoom_step: = 0
var _spec: Dictionary = { }
var resolution: = 640


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(resolution, resolution)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.positional_shadow_atlas_size = 0
	add_child(viewport)
	camera = Camera3D.new()
	camera.cull_mask = 1
	camera.near = 0.35
	camera.far = 900.0
	viewport.add_child(camera)


func set_resolution(pixels: int) -> void:
	resolution = pixels
	viewport.size = Vector2i(pixels, pixels)


func magnification() -> float:
	if _spec.is_empty():
		return 1.0
	return _spec["zooms"][zoom_step]


func is_magnified() -> bool:
	return not _spec.is_empty()


func toggle_zoom() -> void:
	if _spec.is_empty():
		return
	zoom_step = (zoom_step + 1) % _spec["zooms"].size()
	_apply_zoom()


func has_zoom_steps() -> bool:
	return not _spec.is_empty() and _spec["zooms"].size() > 1


func equip(rig: GunRig, stats: Dictionary, zero: float) -> void:
	if optic != rig.optic:
		zoom_step = int(WeaponData.SCOPES.get(rig.optic, { }).get("start", 0))
	optic = rig.optic
	_spec = WeaponData.SCOPES.get(optic, { })
	camera.cull_mask = 1 | (THERMAL_LAYER if optic == WeaponData.THERMAL else 0)
	material = null
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if optic == WeaponData.IRONS:
		_spec = { }
		return
	var lens: = MeshInstance3D.new()
	var quad: = QuadMesh.new()
	quad.size = rig.lens_half * 2.0
	lens.mesh = quad
	lens.position = rig.lens_center
	lens.layers = 2
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material = ShaderMaterial.new()
	if is_magnified():
		material.shader = SCOPE_SHADER
		material.set_shader_parameter("scope_image", viewport.get_texture())
		material.set_shader_parameter("reticle", _spec["reticle"])
		material.set_shader_parameter("thermal", 1.0 if optic == WeaponData.THERMAL else 0.0)
		material.set_shader_parameter("lens_radius", rig.lens_half.x)
	else:
		material.shader = REFLEX_SHADER
		material.set_shader_parameter("reticle", 0 if optic == WeaponData.RED_DOT else 1)
		material.set_shader_parameter("round_lens", 1.0 if optic == WeaponData.RED_DOT else 0.0)
	material.set_shader_parameter("z_clip", MaterialLibrary.VIEW_Z_CLIP)
	lens.material_override = material
	rig.add_child(lens)
	rig.lens = lens
	set_meta("tan_apparent", rig.tan_apparent)
	_apply_zoom()
	set_holdovers(stats, rig.axis_y, zero)


func _apply_zoom() -> void:
	if material == null or not is_magnified():
		return
	var tan_true: float = float(get_meta("tan_apparent")) / magnification()
	material.set_shader_parameter("tan_true", tan_true)
	# the lowest power of a variable sight shows no magnification at all
	camera.fov = rad_to_deg(2.0 * atan(tan_true))



func set_holdovers(stats: Dictionary, sight_height: float, zero: float) -> void:
	if material == null or optic != WeaponData.PRISM:
		return
	var v0: float = stats["velocity"]
	var bc: float = stats["bc"]
	var angle: = Ballistics.zero_angle(v0, bc, sight_height, zero)
	var marks: = Vector3.ZERO
	var distances: = [300.0, 400.0, 500.0]
	for i in 3:
		marks[i] = maxf(0.0, - Ballistics.sample(v0, bc, sight_height, angle, distances[i]).x / distances[i])
	material.set_shader_parameter("drops", marks)


func update(anim: WeaponAnimationController, eye: Camera3D, aiming: float) -> void:
	if material == null or not is_magnified():
		return
	material.set_shader_parameter("eyebox", anim.eye_shift)
	material.set_shader_parameter("squeeze", anim.eye_squeeze)
	var active: = aiming > 0.02
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	material.set_shader_parameter("aligned", smoothstep(0.45, 0.92, aiming))
	if active:
		camera.global_transform = Transform3D(anim.sight_basis(), eye.global_position)
