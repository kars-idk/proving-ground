class_name ImportedRifle
# The 416 A5 from SPMK2's SpacetrekPMC (MIT, see art/friend_416/NOTICE.txt), built into a
# GunRig so that it aims, recoils and reloads like the other rifles. The model is used as
# its author made it; the scope picture is drawn by ScopeController behind his eyepiece.

const FOLDER := "res://art/friend_416/"
const RIFLE := preload("res://art/friend_416/rifle.glb")
# normal map and its strength in the author's materials
const RELIEF := { "game_anod": ["normal_anod", 0.276], "game_mould": ["normal_mould", 0.64], "game_stip": ["normal_stip", 0.78] }

# his pistol grip and trigger sit this much further back than on the built rifles
const GRIP_SHIFT := 0.022
const BARREL_END := -0.355
const FRONT_HINGE := Vector3(0.0, 0.041, -0.267)
const REAR_HINGE := Vector3(0.0, 0.041, 0.066)
const IRON_LINE := 0.0645
const RAIL_TOP := 0.034

# where his cartridges lie in the magazine, top first: [y, z, angle] (tools/export_rifle.py)
const ROUND_SLOTS := [
	[-0.0508, -0.0460, 0.0451], [-0.0620, -0.0465, 0.0702], [-0.0731, -0.0472, 0.0951], [-0.0841, -0.0481, 0.1200],
	[-0.0949, -0.0493, 0.1447], [-0.1056, -0.0508, 0.1693], [-0.1162, -0.0525, 0.1936], [-0.1268, -0.0545, 0.2177],
	[-0.1372, -0.0567, 0.2416], [-0.1475, -0.0592, 0.2652], [-0.1577, -0.0619, 0.2885], [-0.1679, -0.0649, 0.3114],
]

static var _materials: Dictionary = { }
static var _rounds: Dictionary = { }


static func build(stats: Dictionary, lib: MaterialLibrary, world: bool) -> GunRig:
	var rig := GunRig.new()
	rig.optic = stats["optic"]
	var source: Node = RIFLE.instantiate()
	var meshes := { }
	for node in source.find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name)] = node.mesh
	source.free()
	# which of his parts are on, from the fitted attachments
	var scoped: bool = stats["optic"] != WeaponData.IRONS
	var suppressed: bool = stats["suppressed"]
	var gripped: bool = stats["grip_fitted"] == 1
	var stocked: bool = stats["stock_fitted"] == 0

	rig.body = _part(rig, "body", meshes["body"], world)
	rig.bolt = _part(rig, "bolt", null, world)
	rig.magazine = _part(rig, "magazine", meshes["magazine"], world)
	var cartridge := "world" if world else "view"
	if not _rounds.has(cartridge):
		var mesh: Mesh = meshes["round"].duplicate()
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _material(mesh.surface_get_material(i).resource_name, world))
		_rounds[cartridge] = mesh
	rig.rounds = MagRounds.create(ROUND_SLOTS, _rounds[cartridge], 30, 0.0052, lib, world)
	rig.magazine.add_child(rig.rounds)
	rig.handle = _part(rig, "handle", meshes["handle"], world)
	rig.trigger = _part(rig, "trigger", meshes["trigger"], world)
	# his ACOG is the 4x prism; any other sight is clamped on the top rail instead
	var acog: bool = stats["optic"] == WeaponData.PRISM
	for extra in [["optic", acog], ["muzzle", suppressed], ["grip", gripped], ["stock", stocked]]:
		if extra[1]:
			_part(rig, extra[0], meshes[extra[0]], world, rig.body)

	# his flip-up sights lie folded under the scope; without it they are stood up
	for sight in [["front_sight", FRONT_HINGE], ["rear_sight", REAR_HINGE]]:
		var node := _part(rig, sight[0], meshes[sight[0]], world, rig.body)
		if not scoped:
			var hinge: Vector3 = sight[1]
			var upright := Basis(Vector3.RIGHT, -PI / 2.0)
			node.transform = Transform3D(upright, hinge - upright * hinge)

	rig.muzzle = Vector3(0.0, 0.0, -0.498)
	if not suppressed:  # the bare barrel ends under where the suppressor was
		var tip := MeshKit.new()
		tip.wear = 0.085
		rig.muzzle = Vector3(0.0, 0.0, BARREL_END)
		GunModels._muzzle_device(rig, { "muzzle": 0 }, tip)
		GunModels._part(rig, tip, lib, "flash_hider", world)

	var hand := MeshKit.new()
	hand.wear = 0.085
	if not world:
		var right := MeshKit.new()
		right.wear = 0.085
		GunModels._right_hand(right)
		var held := MeshInstance3D.new()
		held.mesh = right.build(lib, true)
		held.layers = 2
		held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		held.position = Vector3(0.0, 0.0, GRIP_SHIFT)
		rig.body.add_child(held)
		if gripped:
			_hand_on_tilted_grip(hand)
		else:
			GunModels._left_hand(hand, 0)
	rig.support = GunModels._part(rig, hand, lib, "support", world)

	if scoped and not acog:
		var sight := MeshKit.new()
		sight.wear = 0.085
		GunModels._head(rig, sight, RAIL_TOP)
		GunModels._part(rig, sight, lib, "sight", world)
	elif scoped:
		# the ACOG: the picture sits just inside the eyepiece, in place of the removed glass
		rig.axis_y = 0.064
		rig.lens_center = Vector3(0.0, 0.064, 0.0785)
		rig.lens_half = Vector2(0.0145, 0.0145)
		rig.tan_apparent = 0.0145 / 0.06
		rig.eye_z = 0.0785 + 0.06
	else:
		# over the two cross bars, between the ears
		rig.axis_y = IRON_LINE
		rig.eye_z = REAR_HINGE.z + 0.105
	rig.port = Vector3(0.022, 0.0, -0.03)
	return rig


# The B-25 cants 45 degrees to the left of the handguard, so the hand is wrapped round that
# line: palm up against it from the left, fingers round the front, thumb behind.
static func _hand_on_tilted_grip(m: MeshKit) -> void:
	var tilt := -PI / 4.0
	var pivot := Vector3(0.0005, -0.04, 0.009)   # where the grip's axis leaves the handguard
	var slide := Vector3(0.0, 0.04 - 0.008, 0.0)  # from the upright grip the fingers were made for
	var place := Transform3D(Basis(Vector3.BACK, tilt), pivot).translated_local(slide)
	m.use("glove", GunModels.GLOVE)
	m.push()
	m.move(pivot)
	m.rot_z(tilt)
	m.move(slide)
	GunModels._finger(m, 0.016, 0.017, [Vector3(-0.0215, -0.052, -0.186), Vector3(-0.0235, -0.108, -0.184)])
	for k in 4:
		var y := -0.052 - k * 0.0185
		GunModels._finger(m, 0.0096, 0.0078, [Vector3(-0.022, y, -0.19), Vector3(-0.012, y, -0.219),
				Vector3(0.012, y, -0.22), Vector3(0.019, y, -0.203)])
	m.pop()
	# C clamp: the thumb comes up the left of the handguard and lies over the top rail
	m.use("glove", GunModels.GLOVE)
	GunModels._finger(m, 0.0135, 0.0088, [Vector3(-0.03, -0.04, -0.184), Vector3(-0.031, 0.02, -0.204),
			Vector3(-0.014, 0.0455, -0.222), Vector3(0.008, 0.046, -0.24)])
	# the forearm keeps its natural line from the wrist down to the elbow
	GunModels._arm(m, place * Vector3(-0.028, -0.088, -0.172), Vector3(-0.098, -0.112, -0.105),
			Vector3(-0.28, -0.22, 0.1))


static func _part(rig: GunRig, part_name: String, mesh: Mesh, world: bool, parent: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	if mesh:
		for i in mesh.get_surface_count():
			node.set_surface_override_material(i, _material(mesh.surface_get_material(i).resource_name, world))
	if not world:
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.lod_bias = 128.0  # in the player's own hands: always the full model
	(parent if parent else rig).add_child(node)
	return node


static func _material(surface: String, world: bool) -> ShaderMaterial:
	var key := surface + ("" if world else "#v")
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	if surface == "game_clear":
		m.shader = load("res://shaders/rifle_clear.gdshader")
	else:
		m.shader = load("res://shaders/rifle.gdshader")
		if RELIEF.has(surface):
			m.set_shader_parameter("normal_map", load(FOLDER + RELIEF[surface][0] + ".png"))
			m.set_shader_parameter("normal_depth", RELIEF[surface][1])
	m.set_shader_parameter("z_clip", 1.0 if world else MaterialLibrary.VIEW_Z_CLIP)
	_materials[key] = m
	return m
