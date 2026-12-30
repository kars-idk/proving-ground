class_name Soldier
extends Node3D
# A visible player: CC0 mannequin and animations by Quaternius (art/soldier),
# painted as a uniform, with helmet and vest built here and one of the game's rifles.
# The node faces -Z and stands with its feet at the origin, like the player body.

const MODEL := "res://art/soldier/AnimationLibrary_Godot_Standard.gltf"
const SHADER := preload("res://shaders/soldier.gdshader")
const HIT_LAYER := 4  # physics layer for body hit boxes
const PALETTES := [
	[Color("3b4029"), Color("544a2e"), Color("1f2617"), Color("2a1f14")],
	[Color("8a7652"), Color("a8966f"), Color("5e4d33"), Color("6d6a55")],
]
# zone, bone, radius, length (0 = ball), offset along the bone
const BOXES := [
	["head", "DEF-head", 0.13, 0.0, 0.12],
	["torso", "DEF-spine.002", 0.17, 0.5, 0.08],
	["pelvis", "DEF-hips", 0.16, 0.3, 0.03],
	["arm", "DEF-upper_arm.L", 0.065, 0.3, 0.14], ["arm", "DEF-upper_arm.R", 0.065, 0.3, 0.14],
	["arm", "DEF-forearm.L", 0.055, 0.32, 0.15], ["arm", "DEF-forearm.R", 0.055, 0.32, 0.15],
	["leg", "DEF-thigh.L", 0.095, 0.44, 0.2], ["leg", "DEF-thigh.R", 0.095, 0.44, 0.2],
	["leg", "DEF-shin.L", 0.075, 0.5, 0.23], ["leg", "DEF-shin.R", 0.075, 0.5, 0.23],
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
	return (_boxes[1].get_child(0) as Node3D).global_position


# Adds a mesh that follows a bone. The kit is written in the standing rest pose.
func _strap(bone: String, kit: MeshKit) -> void:
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	skeleton.add_child(holder)
	var node := MeshInstance3D.new()
	node.mesh = kit.build(_lib)
	node.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse()
	holder.add_child(node)


func _gear() -> void:
	var vest := Color("464a34")
	var webbing := Color("2c2e22")
	var shell := Color("3a3f2c")
	var head := MeshKit.new()
	head.use("paint", shell).ellipsoid(Vector3(0, 1.755, -0.004), Vector3(0.122, 0.088, 0.138), 10, 20)
	head.use("polymer", webbing).torus(Vector3(0, 1.728, -0.004), Vector3.UP, 0.12, 0.009, 24, 6)
	head.use("polymer", webbing).chamfer_box(Vector3(0, 1.765, 0.128), Vector3(0.05, 0.035, 0.02), 0.005)
	for side in [-1.0, 1.0]:
		head.use("polymer", webbing).ellipsoid(Vector3(0.102 * side, 1.665, -0.005), Vector3(0.028, 0.048, 0.04), 6, 12)
	_strap("DEF-head", head)

	var chest := MeshKit.new()
	chest.use("sleeve", vest).chamfer_box(Vector3(0, 1.265, 0.112), Vector3(0.29, 0.32, 0.075), 0.028)
	chest.use("sleeve", vest).chamfer_box(Vector3(0, 1.28, -0.118), Vector3(0.3, 0.34, 0.075), 0.028)
	for side in [-1.0, 1.0]:
		chest.use("sleeve", webbing).chamfer_box(Vector3(0.163 * side, 1.18, 0.0), Vector3(0.035, 0.12, 0.2), 0.012)
		chest.use("sleeve", webbing).chamfer_box(Vector3(0.09 * side, 1.445, 0.052), Vector3(0.055, 0.06, 0.09), 0.012)
		chest.use("sleeve", webbing).chamfer_box(Vector3(0.09 * side, 1.445, -0.065), Vector3(0.055, 0.06, 0.09), 0.012)
	for k in [-1.0, 0.0, 1.0]:
		chest.use("sleeve", webbing).chamfer_box(Vector3(0.086 * k, 1.19, 0.17), Vector3(0.074, 0.15, 0.052), 0.014)
		chest.use("polymer", Color("151513")).chamfer_box(Vector3(0.086 * k, 1.275, 0.17), Vector3(0.055, 0.03, 0.03), 0.006)
	chest.use("sleeve", webbing).chamfer_box(Vector3(0, 1.375, 0.158), Vector3(0.16, 0.055, 0.022), 0.008)
	chest.use("sleeve", shell).chamfer_box(Vector3(0, 1.27, -0.2), Vector3(0.24, 0.29, 0.1), 0.045)
	chest.use("rubber", Color("161616")).chamfer_box(Vector3(-0.115, 1.34, 0.155), Vector3(0.045, 0.09, 0.035), 0.008)
	chest.use("rubber", Color("161616")).cylinder(Vector3(-0.105, 1.385, 0.155), Vector3(-0.105, 1.47, 0.15), 0.006, 0.004, 8)
	_strap("DEF-spine.002", chest)

	var belt := MeshKit.new()
	belt.use("sleeve", webbing).chamfer_box(Vector3(0, 0.985, -0.01), Vector3(0.325, 0.07, 0.235), 0.03)
	for side in [-1.0, 1.0]:
		belt.use("sleeve", vest).chamfer_box(Vector3(0.175 * side, 0.94, -0.02), Vector3(0.055, 0.14, 0.12), 0.018)
	belt.use("sleeve", vest).chamfer_box(Vector3(0, 0.945, -0.14), Vector3(0.19, 0.12, 0.07), 0.028)
	_strap("DEF-hips", belt)

	for side in ["L", "R"]:
		var x := 0.089 if side == "L" else -0.089
		var knee := MeshKit.new()
		knee.use("rubber", Color("1c1d18")).ellipsoid(Vector3(x, 0.52, 0.06), Vector3(0.06, 0.075, 0.035), 7, 14)
		_strap("DEF-shin." + side, knee)
		var boot := MeshKit.new()
		boot.use("rubber", Color("1a150f")).chamfer_box(Vector3(x, 0.04, 0.045), Vector3(0.115, 0.075, 0.27), 0.03)
		boot.use("polymer", Color("241c13")).cylinder(Vector3(x, 0.07, -0.035), Vector3(x, 0.22, -0.032), 0.06, 0.068, 14)
		_strap("DEF-foot." + side, boot)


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


func flash() -> void:
	_flash_left = 0.05


func flinch() -> void:
	_jolt = 1.0


func die() -> void:
	if not alive:
		return
	alive = false
	pose.active = false
	_play("Death01", 1.3, 0.1)
	for area in _boxes:
		area.collision_layer = 0
	_drop = 0.0


func revive() -> void:
	_heal()
	alive = true
	pose.active = true
	_placed = false
	_playing = ""
	_play("Idle", 1.0, 0.0)
	for area in _boxes:
		area.collision_layer = HIT_LAYER


func _play(name_: String, rate: float, blend: float = 0.2) -> void:
	if _playing != name_:
		_playing = name_
		anim.play(name_, blend)
	anim.speed_scale = rate


# Call every frame: where the player is and how they stand.
func drive(delta: float, at: Vector3, yaw: float, pitch: float, stance: int, lean: float) -> void:
	if delta <= 0.0:
		return
	_jolt = move_toward(_jolt, 0.0, delta * 5.0)
	_flash_left -= delta
	_flash.visible = _flash_left > 0.0
	if not alive:
		_drop = minf(1.0, _drop + delta * 2.2)
		# the rifle slips out of the hands to the ground
		rifle.position = rifle.position.lerp(Vector3(0.35, 0.05, -0.35), _drop * 0.25)
		rifle.rotation.z = lerp_angle(rifle.rotation.z, PI / 2.0, _drop * 0.25)
		rifle.rotation.x = lerp_angle(rifle.rotation.x, 0.0, _drop * 0.25)
		return
	if not _placed or at.distance_to(_last) > 4.0:
		_placed = true
		_last = at
		_speed = 0.0
	var moved := at - _last
	_last = at
	position = at
	rotation.y = yaw
	var flat := Vector2(moved.x, moved.z).length() / delta
	_speed = lerpf(_speed, flat, minf(1.0, delta * 10.0))
	var backwards := moved.dot(-global_transform.basis.z) < -0.004
	var prone := stance == PlayerBody.Stance.PRONE
	_prone = move_toward(_prone, 1.0 if prone else 0.0, delta * 3.0)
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
	var look := Basis(Vector3.RIGHT, aim) * Basis(Vector3.BACK, -lean * 0.3)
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
	pose.left_target = into * (gun * Vector3(-0.03, -0.062, -0.17))
	pose.forward = (into.basis * -gun.basis.z).normalized()
	var crouched := _playing.begins_with("Crouch")
	pose.pitch = 0.0 if running else aim + (0.3 if crouched else 0.0)
	pose.lean = lean
	pose.blade = 0.1 if running else 0.38
	pose.head_up = 1.1 * _prone + (0.25 if crouched else 0.0)
	pose.jolt = _jolt
