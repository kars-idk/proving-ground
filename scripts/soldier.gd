class_name Soldier
extends Node3D
# A visible player: CC0 mannequin and animations by Quaternius (art/soldier),
# painted as a uniform, with helmet and vest built here and one of the game's rifles.
# The node faces -Z and stands with its feet at the origin, like the player body.

const MODEL := "res://art/soldier/AnimationLibrary_Godot_Standard.gltf"
const SHADER := preload("res://shaders/soldier.gdshader")
const HIT_LAYER := 4  # physics layer for body hit boxes
const PALETTES := [
	[Color("3b4029"), Color("544a2e"), Color("1f2617"), Color("2a1f14")],   # green
	[Color("8a7652"), Color("a8966f"), Color("5e4d33"), Color("6d6a55")],   # tan
	[Color("4c545c"), Color("687078"), Color("2f353c"), Color("3d434a")],   # grey
	[Color("17181a"), Color("25272a"), Color("0d0e10"), Color("1d1f22")],   # black
]
# zone, bone, radius, length (0 = ball), offset along the bone, lies across the body
const BOXES := [
	["head", "DEF-head", 0.13, 0.0, 0.11],
	["neck", "DEF-neck", 0.09, 0.2, 0.04],
	["torso", "DEF-spine.003", 0.135, 0.52, 0.02, true],
	["torso", "DEF-spine.002", 0.19, 0.44, 0.06],
	["torso", "DEF-spine.001", 0.175, 0.38, 0.05],
	["pelvis", "DEF-hips", 0.175, 0.4, 0.01],
	["arm", "DEF-upper_arm.L", 0.085, 0.0, 0.02], ["arm", "DEF-upper_arm.R", 0.085, 0.0, 0.02],
	["arm", "DEF-upper_arm.L", 0.075, 0.34, 0.15], ["arm", "DEF-upper_arm.R", 0.075, 0.34, 0.15],
	["arm", "DEF-forearm.L", 0.065, 0.34, 0.14], ["arm", "DEF-forearm.R", 0.065, 0.34, 0.14],
	["arm", "DEF-hand.L", 0.065, 0.0, 0.06], ["arm", "DEF-hand.R", 0.065, 0.0, 0.06],
	["leg", "DEF-thigh.L", 0.115, 0.5, 0.2], ["leg", "DEF-thigh.R", 0.115, 0.5, 0.2],
	["leg", "DEF-shin.L", 0.09, 0.54, 0.22], ["leg", "DEF-shin.R", 0.09, 0.54, 0.22],
	["leg", "DEF-foot.L", 0.095, 0.0, 0.07], ["leg", "DEF-foot.R", 0.095, 0.0, 0.07],
]

static var _painted: ArrayMesh

var alive := true
var skeleton: Skeleton3D
var anim: AnimationPlayer
var pose: SoldierPose
var rifle: Node3D
var muzzle_point := Vector3(0, 0, -0.47)
var _lib: MaterialLibrary
var _pivot: Node3D     # lets the whole body tip over for prone
var _model: Node3D
var _boxes: Array[Area3D] = []
var _playing := ""
var _speed := 0.0
var _last := Vector3.ZERO
var _placed := false
var _prone := 0.0
var _jolt := 0.0
var _flash: MeshInstance3D
var _flash_left := 0.0
var _drop := 0.0
var _hit_point := Vector3.ZERO
var _hit_way := Vector3.ZERO
var _hit_age := 10.0
var _velocity := Vector3.ZERO
var _crawl := 0.0
var _gun_fall := 0.0
var light_on := false
var _torch: SpotLight3D
var _glare: MeshInstance3D
var _cloth: ShaderMaterial
var _wounds := PackedVector4Array()
var _wound_next := 0


static func create(lib: MaterialLibrary, team: int, loadout: Dictionary) -> Soldier:
	var s := Soldier.new()
	s._lib = lib
	s._build(team, loadout)
	return s


func _build(team: int, loadout: Dictionary) -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	_model = (load(MODEL) as PackedScene).instantiate()
	_model.rotation.y = PI
	_pivot.add_child(_model)
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_paint(team)
	_gear()
	pose = SoldierPose.new()
	skeleton.add_child(pose)
	for spec in BOXES:
		_hit_box(spec)
	set_weapon(loadout)
	_play("Idle", 1.0, 0.0)


func _paint(team: int) -> void:
	var mesh_node: MeshInstance3D = _model.find_children("*", "MeshInstance3D", true, false)[0]
	if _painted == null:
		var source := mesh_node.mesh
		var made := ArrayMesh.new()
		for k in source.get_surface_count():
			var arrays := source.surface_get_arrays(k)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var rest := PackedFloat32Array()
			rest.resize(points.size() * 3)
			for i in points.size():
				rest[i * 3] = points[i].x
				rest[i * 3 + 1] = points[i].y
				rest[i * 3 + 2] = points[i].z
			arrays[Mesh.ARRAY_CUSTOM0] = rest
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
					Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		_painted = made
	mesh_node.mesh = _painted
	var cloth := ShaderMaterial.new()
	cloth.shader = SHADER
	var colours: Array = PALETTES[team % PALETTES.size()]
	for i in 4:
		cloth.set_shader_parameter(["base", "patch_a", "patch_b", "patch_c"][i], colours[i])
	mesh_node.material_override = cloth
	_cloth = cloth
	_heal()


func _heal() -> void:
	_wounds.resize(6)
	_wounds.fill(Vector4.ZERO)
	_wound_next = 0
	_cloth.set_shader_parameter("wounds", _wounds)


# Stains the uniform where a bullet went in; the stain then moves with the body.
func wound(point: Vector3, direction: Vector3) -> void:
	var inside := point + direction.normalized() * 0.035
	var holder: Node3D = null
	var nearest := INF
	for area in _boxes:
		var shape: CollisionShape3D = area.get_child(0)
		var xf := shape.global_transform
		var half := 0.0
		var radius := 0.0
		if shape.shape is CapsuleShape3D:
			radius = shape.shape.radius
			half = shape.shape.height * 0.5 - radius
		else:
			radius = shape.shape.radius
		var axis := xf.basis.y.normalized()
		var along := clampf((inside - xf.origin).dot(axis), -half, half)
		var gap := inside.distance_to(xf.origin + axis * along) - radius
		if gap < nearest:
			nearest = gap
			holder = area.get_parent()
	if holder == null:
		return
	var bone := skeleton.find_bone((holder as BoneAttachment3D).bone_name)
	var rest := skeleton.get_bone_global_rest(bone) * (holder.global_transform.affine_inverse() * inside)
	_wounds[_wound_next] = Vector4(rest.x, rest.y, rest.z, randf_range(0.065, 0.105))
	_wound_next = (_wound_next + 1) % _wounds.size()
	_cloth.set_shader_parameter("wounds", _wounds)


# Where the chest is now, for the pool that forms under a body.
func torso_position() -> Vector3:
	return (_boxes[3].get_child(0) as Node3D).global_position


# The equipment from SPMK2's SpacetrekPMC (MIT, see art/friend_gear/NOTICE.txt): helmet with
# ear defenders and glasses, plate carrier, belt, thigh holster, knee pads and boots, refitted
# to this soldier's build. Each piece: bone, size on this body, nudge from the bone (metres).
const GEAR := preload("res://art/friend_gear/gear.glb")
const FIT := {
	"helmet": ["DEF-head", Vector3(0.96, 0.93, 0.97), Vector3(0.0, 0.073, -0.012)],
	"glasses": ["DEF-head", Vector3(1.0, 0.95, 1.0), Vector3(0.0, 0.071, 0.022)],
	"carrier": ["DEF-spine.002", Vector3(1.08, 1.17, 1.08), Vector3(0.0, 0.053, -0.008)],
	"belt": ["DEF-hips", Vector3(1.03, 1.0, 1.1), Vector3(0.0, 0.03, 0.045)],
	"thigh": ["DEF-thigh.R", Vector3(1.08, 1.05, 1.12), Vector3(0.0, 0.0, 0.0)],
	"knee_r": ["DEF-shin.R", Vector3(1.15, 1.12, 1.15), Vector3(0.0, -0.005, 0.01)],
	"knee_l": ["DEF-shin.L", Vector3(1.15, 1.12, 1.15), Vector3(0.0, -0.005, 0.01)],
	"boot_r": ["DEF-foot.R", Vector3(1.18, 1.04, 1.22), Vector3(0.0, 0.01, 0.02)],
	"boot_l": ["DEF-foot.L", Vector3(1.18, 1.04, 1.22), Vector3(0.0, 0.01, 0.02)],
}
static var _gear_meshes: Dictionary = { }


func _gear() -> void:
	if _gear_meshes.is_empty():
		var source: Node = GEAR.instantiate()
		var cloth := ShaderMaterial.new()
		cloth.shader = load("res://shaders/rifle.gdshader")
		cloth.set_shader_parameter("z_clip", 1.0)
		cloth.set_shader_parameter("lift", 1.25)
		cloth.set_shader_parameter("thermal_warm", 1.0)
		for node in source.find_children("*", "MeshInstance3D", true, false):
			for i in node.mesh.get_surface_count():
				node.mesh.surface_set_material(i, cloth)
			_gear_meshes[String(node.name)] = node.mesh
		source.free()
	for piece in FIT:
		var bone: String = FIT[piece][0]
		var holder := BoneAttachment3D.new()
		holder.bone_name = bone
		skeleton.add_child(holder)
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
		var node := MeshInstance3D.new()
		node.name = piece
		node.mesh = _gear_meshes[piece]
		node.transform = rest.affine_inverse() * Transform3D(Basis.from_scale(FIT[piece][1]), rest.origin + FIT[piece][2])
		holder.add_child(node)


func _hit_box(spec: Array) -> void:
	var holder := BoneAttachment3D.new()
	holder.bone_name = spec[1]
	skeleton.add_child(holder)
	var area := Area3D.new()
	area.collision_layer = HIT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("soldier", self)
	area.set_meta("zone", spec[0])
	area.set_meta("surface", "flesh")
	var shape := CollisionShape3D.new()
	if spec[3] <= 0.0:
		var ball := SphereShape3D.new()
		ball.radius = spec[2]
		shape.shape = ball
	else:
		var capsule := CapsuleShape3D.new()
		capsule.radius = spec[2]
		capsule.height = maxf(spec[3], spec[2] * 2.0)
		shape.shape = capsule
	shape.position.y = spec[4]
	if spec.size() > 5:
		shape.rotation.z = PI / 2.0
	area.add_child(shape)
	holder.add_child(area)
	_boxes.append(area)


func hit_rids() -> Array[RID]:
	var out: Array[RID] = []
	for area in _boxes:
		out.append(area.get_rid())
	return out


func set_weapon(loadout: Dictionary) -> void:
	if rifle:
		rifle.queue_free()
	var clean := WeaponData.clean(loadout)
	var rig := GunModels.build(WeaponData.stats(clean), clean, _lib, true)
	muzzle_point = rig.muzzle
	rifle = rig
	add_child(rifle)
	rifle.add_child(Flashlight.body(muzzle_point, 1))
	_torch = Flashlight.beam()
	_torch.position = Vector3(-0.036, -0.004, muzzle_point.z + 0.12)
	rifle.add_child(_torch)
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://shaders/flare.gdshader")
	var card := QuadMesh.new()
	card.size = Vector2(1.0, 1.0)
	card.material = halo
	_glare = MeshInstance3D.new()
	_glare.mesh = card
	_glare.position = _torch.position
	_glare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glare.visible = false
	rifle.add_child(_glare)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(1.0, 0.7, 0.3, 0.9)
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	quad.material = glow
	_flash = MeshInstance3D.new()
	_flash.mesh = quad
	_flash.position = muzzle_point + Vector3(0, 0, -0.04)
	_flash.visible = false
	rifle.add_child(_flash)


func set_light(on: bool) -> void:
	light_on = on and alive
	_torch.visible = light_on
	_glare.visible = light_on


# where the torch is and which way it points, for blinding whoever looks into it
func light_from() -> Vector3:
	return _torch.global_position


func light_way() -> Vector3:
	return -_torch.global_transform.basis.z.normalized()


func flash() -> void:
	_flash_left = 0.05


func flinch(point := Vector3.ZERO, direction := Vector3.ZERO) -> void:
	_jolt = 1.0
	if direction != Vector3.ZERO:
		_hit_point = point
		_hit_way = direction
		_hit_age = 0.0


func die() -> void:
	if not alive:
		return
	alive = false
	set_light(false)
	var way := _hit_way
	var point := _hit_point
	if _hit_age > 1.0:          # nothing recent to go by: fall backwards
		way = global_transform.basis.z
		point = torso_position()
	var doll := Ragdoll.new()
	doll.setup(point, way, _velocity, global_position.y)
	pose.ragdoll = doll
	anim.speed_scale = 0.0
	for area in _boxes:
		area.collision_layer = 0
	_gun_fall = 0.0


func revive() -> void:
	_heal()
	alive = true
	pose.ragdoll = null
	pose.active = true
	_hit_age = 10.0
	_placed = false
	_playing = ""
	_play("Idle", 1.0, 0.0)
	for area in _boxes:
		area.collision_layer = HIT_LAYER


func _play(name_: String, rate: float, blend: float = 0.3) -> void:
	if _playing != name_:
		_playing = name_
		anim.play(name_, blend)
	anim.speed_scale = rate


# Call every frame: where the player is and how they stand.
func drive(delta: float, at: Vector3, yaw: float, pitch: float, stance: int, lean: float) -> void:
	if delta <= 0.0:
		return
	_jolt = move_toward(_jolt, 0.0, delta * 5.0)
	_hit_age += delta
	_flash_left -= delta
	_flash.visible = _flash_left > 0.0
	if not alive:
		if pose.ragdoll:
			pose.ragdoll.update(delta, get_world_3d().direct_space_state)
		# the rifle slips out of the hands and drops to the ground
		if rifle.position.y > 0.06:
			_gun_fall += 9.8 * delta
			rifle.position.y = maxf(0.06, rifle.position.y - _gun_fall * delta)
			rifle.position.x += 0.35 * delta
			rifle.rotation.z = lerp_angle(rifle.rotation.z, PI / 2.0, minf(1.0, delta * 6.0))
			rifle.rotation.x = lerp_angle(rifle.rotation.x, 0.0, minf(1.0, delta * 6.0))
		return
	if not _placed or at.distance_to(_last) > 4.0:
		_placed = true
		_last = at
		_speed = 0.0
	var moved := at - _last
	_last = at
	_velocity = _velocity.lerp(moved / delta, minf(1.0, delta * 10.0))
	position = at
	rotation.y = yaw
	var flat := Vector2(moved.x, moved.z).length() / delta
	_speed = lerpf(_speed, flat, minf(1.0, delta * 10.0))
	var backwards := moved.dot(-global_transform.basis.z) < -0.004
	var prone := stance == PlayerBody.Stance.PRONE
	_prone = move_toward(_prone, 1.0 if prone else 0.0, delta * 2.4)
	if _prone > 0.5 and _speed > 0.1:
		_crawl = fmod(_crawl + delta * clampf(_speed * 1.8, 0.4, 1.6), 1.0)
	pose.prone = smoothstep(0.0, 1.0, _prone)
	pose.crawl = _crawl
	pose.crawling = move_toward(pose.crawling, 1.0 if _speed > 0.1 else 0.0, delta * 4.0)
	_pivot.rotation.x = -PI * 0.5 * smoothstep(0.0, 1.0, _prone)
	_pivot.position = Vector3(0, 0.16 * _prone, 0.85 * _prone)

	var airborne := absf(moved.y) / delta > 1.6
	if prone:
		_play("Idle", 0.6)
	elif airborne:
		_play("Jump", 1.0)
	elif stance == PlayerBody.Stance.CROUCH:
		if _speed > 0.25:
			_play("Crouch_Fwd", (-1.0 if backwards else 1.0) * clampf(_speed / 1.2, 0.6, 1.8))
		else:
			_play("Crouch_Idle", 1.0)
	elif _speed < 0.25:
		_play("Idle", 1.0)
	elif _speed < 2.4:
		_play("Walk", (-1.0 if backwards else 1.0) * clampf(_speed / 1.4, 0.6, 1.7))
	elif _speed < 4.8:
		_play("Jog_Fwd", (-1.0 if backwards else 1.0) * clampf(_speed / 3.3, 0.7, 1.4))
	else:
		_play("Sprint", clampf(_speed / 5.8, 0.8, 1.2))
	_hold_rifle(delta, pitch, lean, _speed >= 4.8)


func _hold_rifle(delta: float, pitch: float, lean: float, running: bool) -> void:
	var aim := clampf(pitch, -1.1, 1.1) * (1.0 - _prone * 0.6)
	var chest := to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("DEF-spine.003")).origin)
	var hinge := to_local(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("DEF-spine.001")).origin)
	var over := Basis(Vector3.BACK, -lean * SoldierPose.LEAN)
	chest = hinge + over * (chest - hinge)
	var look := Basis(Vector3.RIGHT, aim) * over
	var butt := chest + Basis(Vector3.RIGHT, aim * 0.6) * Vector3(0.105, 0.085, -0.035)
	var basis := look
	if running:
		# low ready while sprinting
		basis = Basis.from_euler(Vector3(-0.65, 0.55, 0.15))
		butt = chest + Vector3(0.14, -0.05, -0.08)
	var want := Transform3D(basis, butt - basis * Vector3(0.0, -0.012, 0.215))
	rifle.transform = rifle.transform.interpolate_with(want, minf(1.0, delta * 18.0))

	var into := skeleton.global_transform.affine_inverse() * global_transform
	var gun := rifle.transform
	pose.right_target = into * (gun * Vector3(0.028, -0.09, 0.105))
	# C clamp: support hand far forward with the thumb over the top, elbow out
	pose.left_target = into * (gun * (Vector3(-0.03, -0.062, -0.17) if running else Vector3(-0.045, -0.012, -0.235)))
	pose.clamp = not running
	pose.forward = (into.basis * -gun.basis.z).normalized()
	var crouched := _playing.begins_with("Crouch")
	pose.pitch = 0.0 if running else aim + (0.3 if crouched else 0.0)
	pose.lean = lean
	pose.blade = 0.1 if running else 0.38
	pose.head_up = 1.1 * _prone + (0.25 if crouched else 0.0)
	pose.jolt = _jolt
