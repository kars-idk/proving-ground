class_name ScopeController
extends Node


const REFLEX_SHADER: = preload("res://shaders/reflex.gdshader")
const SCOPE_SHADER: = preload("res://shaders/scope.gdshader")

var viewport: SubViewport
var camera: Camera3D
var material: ShaderMaterial
var optic: = 0
var high_zoom: = true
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
	if optic == WeaponData.PRISM:
		return 4.0
	if optic == WeaponData.VARIABLE:
		return 6.0 if high_zoom else 1.0
	return 1.0


func is_magnified() -> bool:
	return optic == WeaponData.PRISM or optic == WeaponData.VARIABLE


func toggle_zoom() -> void:
	high_zoom = not high_zoom
	_apply_zoom()


func equip(rig: GunRig, stats: Dictionary, zero: float) -> void:
	optic = rig.optic
	material = null
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if optic == WeaponData.IRONS:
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
		material.set_shader_parameter("reticle", 2 if optic == WeaponData.PRISM else 3)
		material.set_shader_parameter("lens_radius", rig.lens_half.x)
		material.set_shader_parameter("eye_relief", rig.eye_z - rig.lens_center.z)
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
	var active: = aiming > 0.02
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	material.set_shader_parameter("aligned", smoothstep(0.45, 0.92, aiming))
	if active:
		camera.global_transform = Transform3D(anim.sight_basis(), eye.global_position)
