class_name GunModels


const ALLOY: = Color("393c40")
const STEEL: = Color("494b4f")
const BRIGHT: = Color("9a9892")
const POLY: = Color("33342f")
const RUBBER: = Color("181818")
const GLOVE: = Color("7d6344")
const GUARD: = Color("4c3b27")
const GAUNTLET: = Color("a9966f")
const SLEEVE: = Color("6a7050")
const DARK: = Color("080808")
const EDGE: = Color("5a5d61")
const PAINT: = Color("c9c6bb")
const RED: = Color("a0241a")
const BRASS: = Color("b8893a")


# world = a rifle carried by another player: no first-person hands, normal depth and shadows
static func build(stats: Dictionary, loadout: Dictionary, lib: MaterialLibrary, world: bool = false) -> GunRig:
	if stats.has("model"):
		return ImportedRifle.build(stats, lib, world)
	var rig: = GunRig.new()
	rig.optic = stats["optic"]
	var body: = _kit()
	var bolt: = _kit()
	var mag: = _kit()
	var handle: = _kit()
	var trig: = _kit()
	var hand: = _kit()
	_rifle(rig, stats, loadout, body, bolt, handle, trig)
	var clear: bool = int(loadout["magazine"]) == WeaponData.CLEAR_MAG
	if not clear:
		_magazine(int(loadout["magazine"]), Color(stats["furniture"]), mag)
	_muzzle_device(rig, loadout, body)
	_foregrip(loadout, body)
	_sights(rig, stats, body)
	if stats["laser"]:
		_laser(rig, stats, body)
	_details(body, stats, loadout)
	if not world:
		_right_hand(body)
		_left_hand(hand, loadout["grip"])
	rig.body = _part(rig, body, lib, "body", world)
	rig.bolt = _part(rig, bolt, lib, "bolt", world)
	rig.magazine = _part(rig, mag, lib, "magazine", world)
	rig.handle = _part(rig, handle, lib, "handle", world)
	rig.trigger = _part(rig, trig, lib, "trigger", world)
	rig.support = _part(rig, hand, lib, "support", world)
	if clear:
		_clear_magazine(rig, Color(stats["furniture"]), lib, world)
	return rig


# a smoked body with the rounds showing through: opaque collar, spine and floor plate
static func _clear_magazine(rig: GunRig, furniture: Color, lib: MaterialLibrary, world: bool) -> void:
	var frame := _kit()
	frame.use("polymer", furniture).extrude([0.053, -0.213, 0.111, -0.196, 0.115, -0.209, 0.057, -0.227], 0.0122, 0.002)
	for side in [-1.0, 1.0]:
		frame.ridge(side * 0.0112, [0.027, -0.05, 0.083, -0.05, 0.084, -0.08, 0.028, -0.08], 0.0008)
		frame.ridge(side * 0.0112, [0.028, -0.08, 0.031, -0.08, 0.032, -0.108, 0.042, -0.165, 0.057, -0.215, 0.054, -0.216, 0.039, -0.165, 0.029, -0.108], 0.0007)
		frame.ridge(side * 0.0112, [0.082, -0.08, 0.085, -0.095, 0.093, -0.145, 0.109, -0.201, 0.106, -0.202, 0.090, -0.146, 0.082, -0.096, 0.079, -0.08], 0.0007)
	rig.magazine.mesh = frame.build(lib, not world)

	var smoke := _kit()
	smoke.use("polymer", Color("20241a")).extrude([0.027, -0.05, 0.083, -0.05, 0.085, -0.095, 0.093, -0.145, 0.109, -0.201,
			0.055, -0.217, 0.04, -0.165, 0.03, -0.108], 0.0108, 0.0025)
	var shell := MeshInstance3D.new()
	shell.name = "shell"
	shell.mesh = smoke.build(lib, not world)
	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/rifle_clear.gdshader")
	glass.set_shader_parameter("opacity", 0.42)
	glass.set_shader_parameter("z_clip", 1.0 if world else MaterialLibrary.VIEW_Z_CLIP)
	shell.material_override = glass
	if not world:
		shell.layers = 2
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.magazine.add_child(shell)

	var cartridge := _kit()
	cartridge.use("steel", BRASS).cylinder(Vector3(0, 0, 0.026), Vector3(0, 0, -0.011), 0.0047, 0.0047, 12)
	cartridge.cylinder(Vector3(0, 0, -0.011), Vector3(0, 0, -0.015), 0.0047, 0.0031, 12, false, false)
	cartridge.use("steel", Color("9c5a34")).cylinder(Vector3(0, 0, -0.015), Vector3(0, 0, -0.027), 0.0031, 0.0009, 12, false, true)
	cartridge.use("dark", DARK).disc(Vector3(0, 0, 0.0262), Vector3.BACK, 0.0, 0.0016, 8)
	rig.rounds = MagRounds.create(_magazine_slots(), cartridge.build(lib, not world), 30, 0.0048, lib, world)
	rig.magazine.add_child(rig.rounds)


# the centre line of the curved body, one place per round in a column: [y, z, angle]
static func _magazine_slots() -> Array:
	var line := [Vector2(-0.05, -0.055), Vector2(-0.095, -0.056), Vector2(-0.145, -0.066), Vector2(-0.2, -0.081)]  # y, z
	var out := []
	for i in 15:
		var y := -0.056 - i * 0.0103
		var k := 0
		while k < line.size() - 2 and y < line[k + 1].x:
			k += 1
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		var t := (y - a.x) / (b.x - a.x)
		out.append([y, lerpf(a.y, b.y, t), atan2(a.y - b.y, a.x - b.x)])
	return out


static func _kit() -> MeshKit:
	var m: = MeshKit.new()
	m.wear = 0.085
	return m


static func _part(rig: GunRig, kit: MeshKit, lib: MaterialLibrary, part_name: String, world: bool = false) -> MeshInstance3D:
	var node: = MeshInstance3D.new()
	node.name = part_name
	node.mesh = kit.build(lib, not world)
	if not world:
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(node)
	return node


static func _rail(m: MeshKit, y: float, z_from: float, z_to: float) -> void:
	m.use("alloy", ALLOY)
	m.chamfer_box(Vector3(0, y - 0.0035, (z_from + z_to) / 2.0), Vector3(0.016, 0.005, z_from - z_to), 0.001)
	var z: = z_from - 0.006
	while z > z_to + 0.004:
		m.chamfer_box(Vector3(0, y - 0.0012, z), Vector3(0.0212, 0.0036, 0.0052), 0.0009)
		z -= 0.01



static func _face_rail(m: MeshKit, direction: Vector3, offset: float, z_from: float, z_to: float) -> void:
	m.use("alloy", ALLOY)
	var sideways: = absf(direction.x) > 0.5
	var base: = Vector3(0.005, 0.016, z_from - z_to) if sideways else Vector3(0.016, 0.005, z_from - z_to)
	var tooth: = Vector3(0.0036, 0.0212, 0.0052) if sideways else Vector3(0.0212, 0.0036, 0.0052)
	var mid: = (z_from + z_to) / 2.0
	m.chamfer_box(direction * offset + Vector3(0, 0, mid), base, 0.001)
	var z: = z_from - 0.006
	while z > z_to + 0.004:
		m.chamfer_box(direction * (offset + 0.0028) + Vector3(0, 0, z), tooth, 0.0009)
		z -= 0.01


static func _pin(m: MeshKit, half: float, y: float, z: float, r: float) -> void:
	m.cylinder(Vector3(- half, y, z), Vector3(half, y, z), r, r, 10)


static func _rifle(rig: GunRig, stats: Dictionary, loadout: Dictionary, body: MeshKit, bolt: MeshKit, handle: MeshKit, trig: MeshKit) -> void:
	var hg_end: float = stats["handguard_end"]
	var barrel_end: float = stats["barrel_end"]
	var furniture: = Color(stats["furniture"])

	body.use("alloy", ALLOY)
	body.extrude([-0.095, -0.01, -0.095, -0.042, -0.03, -0.05, 0.018, -0.05, 0.022, -0.078,
			0.09, -0.072, 0.094, -0.03, 0.108, -0.01], 0.0158, 0.0028)

	body.push()
	body.move(Vector3(0, 0, -0.008))
	body.plate([-0.0155, -0.012, 0.0155, -0.012, 0.0168, 0.004, 0.012, 0.027, -0.012, 0.027, -0.0168, 0.004], 0.1, 0.002)
	body.pop()
	_rail(body, 0.034, 0.09, -0.108)

	body.use("dark", DARK).chamfer_box(Vector3(0.0166, 0.006, -0.036), Vector3(0.002, 0.019, 0.07), 0.0004)
	body.use("alloy", ALLOY).chamfer_box(Vector3(0.0175, -0.008, -0.036), Vector3(0.004, 0.006, 0.076), 0.001)
	body.chamfer_box(Vector3(0.019, 0.006, 0.012), Vector3(0.008, 0.02, 0.014), 0.004)
	body.cylinder(Vector3(0.012, 0.012, 0.045), Vector3(0.028, 0.016, 0.075), 0.008, 0.008, 12)
	body.use("steel", STEEL).cylinder(Vector3(0.028, 0.016, 0.075), Vector3(0.03, 0.0165, 0.079), 0.0065, 0.0065, 12)
	for p in [[0.085, -0.022], [-0.082, -0.022], [-0.02, -0.03], [0.0, -0.038]]:
		_pin(body, 0.0172, p[1], - p[0], 0.0036)
	body.chamfer_box(Vector3(0.0175, -0.033, -0.038), Vector3(0.004, 0.012, 0.012), 0.002)
	body.chamfer_box(Vector3(-0.0175, -0.018, -0.03), Vector3(0.004, 0.03, 0.008), 0.0015)
	body.chamfer_box(Vector3(-0.0185, -0.029, 0.03), Vector3(0.004, 0.006, 0.026), 0.0015)

	body.use("alloy", ALLOY).chamfer_box(Vector3(0, -0.0795, 0.004), Vector3(0.01, 0.0035, 0.058), 0.001)
	body.chamfer_box(Vector3(0, -0.064, -0.0225), Vector3(0.01, 0.034, 0.004), 0.001)

	body.use("polymer", furniture).extrude([-0.064, -0.044, -0.022, -0.049, -0.03, -0.066, -0.033, -0.082, -0.052, -0.128,
			-0.096, -0.119, -0.078, -0.07, -0.08, -0.052], 0.0143, 0.006)

	body.use("alloy", ALLOY).cylinder(Vector3(0, 0.002, 0.092), Vector3(0, 0.002, 0.285), 0.0152, 0.0152, 18)
	body.use("steel", STEEL).cylinder(Vector3(0, 0.002, 0.094), Vector3(0, 0.002, 0.106), 0.0185, 0.0185, 18)
	_stock(loadout["stock"], furniture, body)

	if stats.get("quad_rail", false):
		body.use("alloy", ALLOY)
		body.push()
		body.move(Vector3(0, 0, (-0.108 + hg_end) / 2.0))
		body.plate([-0.012, -0.024, 0.012, -0.024, 0.022, -0.014, 0.022, 0.014, 0.012, 0.028, -0.012, 0.028,
				-0.022, 0.014, -0.022, -0.014], (-0.108 - hg_end) / 2.0, 0.0022)
		body.pop()
		_rail(body, 0.034, -0.108, hg_end)
		_face_rail(body, Vector3.RIGHT, 0.0235, -0.116, hg_end)
		_face_rail(body, Vector3.LEFT, 0.0235, -0.116, hg_end)
		_face_rail(body, Vector3.DOWN, 0.025, -0.116, hg_end)

		body.use("steel", STEEL).cylinder(Vector3(0, 0.016, hg_end + 0.004), Vector3(0, 0.016, hg_end - 0.022), 0.0085, 0.0085, 14)
		body.chamfer_box(Vector3(0, 0.008, hg_end - 0.012), Vector3(0.02, 0.028, 0.02), 0.004)
	elif furniture == POLY:
		body.use("alloy", ALLOY)
	else:
		body.use("polymer", furniture)
	if not stats.get("quad_rail", false):
		_slotted_guard(body, hg_end)

	body.use("steel", STEEL).cylinder(Vector3(0, 0, hg_end + 0.002), Vector3(0, 0, barrel_end + 0.003), 0.0093, 0.009, 16, false, true)
	body.cylinder(Vector3(0, 0, hg_end + 0.002), Vector3(0, 0, hg_end - 0.02), 0.0125, 0.0125, 16)
	_controls(rig, barrel_end, bolt, handle, trig)


static func _slotted_guard(body: MeshKit, hg_end: float) -> void:
	body.push()
	body.move(Vector3(0, 0, (-0.108 + hg_end) / 2.0))
	body.plate([-0.012, -0.028, 0.012, -0.028, 0.0245, -0.014, 0.0245, 0.012, 0.013, 0.027, -0.013, 0.027,
			-0.0245, 0.012, -0.0245, -0.014], (-0.108 - hg_end) / 2.0, 0.0022)
	body.pop()
	_rail(body, 0.034, -0.108, hg_end)
	body.use("dark", DARK)
	var z: = -0.135
	while z > hg_end + 0.012:
		body.chamfer_box(Vector3(0.0245, -0.001, z), Vector3(0.0012, 0.0095, 0.034), 0.0004)
		body.chamfer_box(Vector3(-0.0245, -0.001, z), Vector3(0.0012, 0.0095, 0.034), 0.0004)
		body.chamfer_box(Vector3(0, -0.028, z), Vector3(0.0095, 0.0012, 0.034), 0.0004)
		z -= 0.05


static func _controls(rig: GunRig, barrel_end: float, bolt: MeshKit, handle: MeshKit, trig: MeshKit) -> void:

	bolt.use("bright", BRIGHT).chamfer_box(Vector3(0.0168, 0.007, -0.038), Vector3(0.0026, 0.0135, 0.064), 0.001)
	bolt.use("steel", STEEL).chamfer_box(Vector3(0.0184, 0.007, -0.03), Vector3(0.0016, 0.006, 0.016), 0.0006)

	handle.use("alloy", ALLOY).chamfer_box(Vector3(0, 0.0215, 0.0995), Vector3(0.046, 0.0075, 0.012), 0.0018)
	handle.chamfer_box(Vector3(-0.022, 0.0215, 0.0935), Vector3(0.008, 0.0085, 0.016), 0.002)
	handle.chamfer_box(Vector3(0, 0.0215, 0.088), Vector3(0.012, 0.006, 0.02), 0.001)
	handle.use("alloy", EDGE).chamfer_box(Vector3(0.0215, 0.0215, 0.0995), Vector3(0.006, 0.009, 0.013), 0.0016)
	handle.use("alloy", DARK)
	for side in [-1.0, 1.0]:
		for i in 3:
			handle.box(Vector3(side * (0.011 + i * 0.0042), 0.0254, 0.0995), Vector3(0.0014, 0.0006, 0.009))
	bolt.use("steel", DARK)
	for i in 2:
		bolt.disc(Vector3(0.0183, 0.007, -0.052 - i * 0.008), Vector3.RIGHT, 0.0, 0.0022, 8)
	trig.use("steel", STEEL).extrude([-0.002, -0.049, 0.006, -0.049, 0.003, -0.06, 0.004, -0.072, -0.001, -0.074, -0.004, -0.062], 0.0035, 0.001)
	rig.muzzle = Vector3(0, 0, barrel_end)
	rig.port = Vector3(0.022, 0.006, -0.036)


static func _stock(kind: int, furniture: Color, body: MeshKit) -> void:
	body.use("polymer", furniture)
	if kind == 2:
		body.extrude([-0.15, 0.02, -0.33, 0.022, -0.33, 0.004, -0.15, -0.004], 0.015, 0.004)
		body.extrude([-0.2, -0.008, -0.18, -0.008, -0.318, -0.092, -0.334, -0.08], 0.008, 0.003)
		body.extrude([-0.318, 0.012, -0.336, 0.012, -0.34, -0.098, -0.318, -0.098], 0.015, 0.004)
	else:
		var w: = 0.025 if kind == 1 else 0.019
		body.extrude([-0.16, 0.023, -0.335, 0.027, -0.344, 0.018, -0.344, -0.104, -0.322, -0.11,
				-0.285, -0.07, -0.225, -0.038, -0.16, -0.024], w, 0.007)
		if kind == 1:
			body.use("steel", STEEL).cylinder(Vector3(0, 0.002, 0.15), Vector3(0, 0.002, 0.175), 0.027, 0.027, 16)
		body.use("steel", STEEL).chamfer_box(Vector3(0, -0.04, 0.215), Vector3(0.012, 0.008, 0.04), 0.002)
	body.use("rubber", RUBBER).extrude([-0.344, 0.02, -0.358, 0.016, -0.36, -0.1, -0.342, -0.106], 0.0185, 0.005)


static func _magazine(kind: int, furniture: Color, mag: MeshKit) -> void:
	var shell: = Color("3a3c35")
	var rib: = Color("474a41")
	if kind == 2:

		mag.use("steel", shell)
		mag.extrude([0.029, -0.05, 0.083, -0.05, 0.086, -0.112, 0.033, -0.112], 0.011, 0.0025)
		mag.use("polymer", furniture)
		for side in [-1.0, 1.0]:
			mag.cylinder(Vector3(side * 0.043, -0.142, -0.03), Vector3(side * 0.043, -0.142, -0.098), 0.046, 0.046, 24)
		mag.chamfer_box(Vector3(0, -0.142, -0.064), Vector3(0.05, 0.06, 0.06), 0.006)
		mag.use("steel", rib)
		for side in [-1.0, 1.0]:
			mag.torus(Vector3(side * 0.043, -0.142, -0.099), Vector3.BACK, 0.03, 0.003, 24, 6)
			mag.torus(Vector3(side * 0.043, -0.142, -0.029), Vector3.BACK, 0.03, 0.003, 24, 6)
		return
	mag.use("steel", shell)
	if kind == 1:
		mag.extrude([0.027, -0.05, 0.083, -0.05, 0.085, -0.095, 0.093, -0.145, 0.109, -0.201, 0.13, -0.258,
				0.077, -0.275, 0.055, -0.217, 0.04, -0.165, 0.03, -0.108], 0.0108, 0.0025)
		mag.use("polymer", furniture).extrude([0.075, -0.271, 0.132, -0.253, 0.137, -0.266, 0.079, -0.285], 0.0122, 0.002)
	else:
		mag.extrude([0.027, -0.05, 0.083, -0.05, 0.085, -0.095, 0.093, -0.145, 0.109, -0.201, 0.055, -0.217,
				0.04, -0.165, 0.03, -0.108], 0.0108, 0.0025)
		mag.use("polymer", furniture).extrude([0.053, -0.213, 0.111, -0.196, 0.115, -0.209, 0.057, -0.227], 0.0122, 0.002)
	mag.use("steel", rib)
	for i in [-1.0, 1.0]:
		mag.ridge(i * 0.0112, [0.062, -0.08, 0.069, -0.08, 0.081, -0.15, 0.095, -0.197, 0.088, -0.199, 0.074, -0.152], 0.0006)
		mag.ridge(i * 0.0112, [0.043, -0.08, 0.05, -0.08, 0.061, -0.15, 0.076, -0.2, 0.069, -0.202, 0.054, -0.152], 0.0006)
		mag.ridge(i * 0.0112, [0.029, -0.076, 0.082, -0.076, 0.082, -0.082, 0.029, -0.082], 0.0006)
	mag.use("steel", DARK)
	for i in 4:
		for side in [-1.0, 1.0]:
			mag.box(Vector3(side * 0.0111, -0.108 - i * 0.022, -0.0525 - i * 0.0045), Vector3(0.0006, 0.005, 0.005))
	for i in 2:
		var x: float = -0.0035 + i * 0.007
		mag.use("steel", BRASS).cylinder(Vector3(x, -0.0485 - i * 0.004, -0.034), Vector3(x, -0.0485 - i * 0.004, -0.069), 0.0047, 0.0047, 8)
		mag.cylinder(Vector3(x, -0.0485 - i * 0.004, -0.069), Vector3(x, -0.0485 - i * 0.004, -0.079), 0.0047, 0.0014, 8)


static func _muzzle_device(rig: GunRig, loadout: Dictionary, body: MeshKit) -> void:
	var z: float = rig.muzzle.z
	var kind: int = loadout["muzzle"]
	var end: = z
	body.use("steel", STEEL)
	if kind == WeaponData.SUPPRESSOR:
		body.use("steel", Color("2a2a28"))
		body.cylinder(Vector3(0, 0, z + 0.02), Vector3(0, 0, z - 0.17), 0.0195, 0.0195, 22, true, false)
		body.tube(Vector3(0, 0, z - 0.17), Vector3(0, 0, z - 0.18), 0.0195, 0.006, 22)
		body.torus(Vector3(0, 0, z - 0.012), Vector3.BACK, 0.0195, 0.0015, 22, 6)
		body.torus(Vector3(0, 0, z - 0.15), Vector3.BACK, 0.0195, 0.0015, 22, 6)
		end = z - 0.182
	elif kind == 1:
		body.chamfer_box(Vector3(0, 0, z - 0.028), Vector3(0.03, 0.024, 0.06), 0.007)
		body.use("dark", DARK)
		for i in 3:
			var cz: = z - 0.012 - i * 0.016
			body.chamfer_box(Vector3(0, 0.0118, cz), Vector3(0.012, 0.001, 0.007), 0.0003)
			body.chamfer_box(Vector3(0.0148, 0, cz), Vector3(0.001, 0.012, 0.007), 0.0003)
			body.chamfer_box(Vector3(-0.0148, 0, cz), Vector3(0.001, 0.012, 0.007), 0.0003)
		end = z - 0.06
	else:
		body.cylinder(Vector3(0, 0, z), Vector3(0, 0, z - 0.014), 0.0112, 0.0112, 16)
		body.tube(Vector3(0, 0, z - 0.014), Vector3(0, 0, z - 0.048), 0.0108, 0.005, 16)
		body.use("dark", DARK)
		for i in 6:
			var a: = TAU * i / 6.0 + 0.5
			body.push()
			body.move(Vector3(cos(a) * 0.0106, sin(a) * 0.0106, z - 0.031))
			body.rot_z(a)
			body.box(Vector3.ZERO, Vector3(0.0014, 0.003, 0.024))
			body.pop()
		end = z - 0.05
	rig.muzzle = Vector3(0, 0, end)


static func _foregrip(loadout: Dictionary, body: MeshKit) -> void:
	var floor_y: = -0.029
	if loadout["grip"] == 1:
		body.use("polymer", POLY).chamfer_box(Vector3(0, floor_y - 0.005, -0.2), Vector3(0.022, 0.012, 0.05), 0.003)
		body.cylinder(Vector3(0, floor_y - 0.008, -0.2), Vector3(0, floor_y - 0.082, -0.196), 0.014, 0.0152, 18)
		body.use("rubber", RUBBER)
		for i in 4:
			body.torus(Vector3(0, floor_y - 0.026 - i * 0.015, -0.199), Vector3.UP, 0.0146, 0.0016, 18, 6)
	elif loadout["grip"] == 2:
		body.use("polymer", POLY).extrude([0.16, floor_y + 0.002, 0.265, floor_y + 0.002, 0.24, floor_y - 0.012, 0.172, floor_y - 0.04, 0.158, floor_y - 0.032], 0.014, 0.005)


static func _sights(rig: GunRig, stats: Dictionary, body: MeshKit) -> void:
	var mount: = 0.034
	var front_z: float = stats["handguard_end"] + 0.016
	if rig.optic == WeaponData.IRONS:
		_irons(rig, body, front_z)
		return

	body.use("alloy", ALLOY).chamfer_box(Vector3(0, 0.039, 0.074), Vector3(0.022, 0.01, 0.024), 0.002)
	body.chamfer_box(Vector3(0, 0.039, front_z), Vector3(0.022, 0.01, 0.024), 0.002)
	_head(rig, body, mount)


static func _head(rig: GunRig, body: MeshKit, mount: float) -> void:
	if WeaponData.SCOPES.has(rig.optic):
		var spec: Dictionary = WeaponData.SCOPES[rig.optic]
		var k: float = spec["size"]
		match spec["body"]:
			"prism":
				_prism(rig, body, mount, k)
			"tube":
				_variable(rig, body, mount, k)
			"hybrid":
				_hybrid(rig, body, mount)
			"thermal":
				_thermal(rig, body, mount)
		return
	match rig.optic:
		WeaponData.RED_DOT:
			_red_dot(rig, body, mount)
		WeaponData.HOLO:
			_holographic(rig, body, mount)
		WeaponData.REFLEX:
			_reflex(rig, body, mount)


static func _laser(rig: GunRig, stats: Dictionary, body: MeshKit) -> void:
	var z: float = stats["handguard_end"] + 0.05
	body.use("polymer", POLY).chamfer_box(Vector3(0.0325, 0.002, z), Vector3(0.017, 0.028, 0.062), 0.004)
	body.use("dark", DARK).disc(Vector3(0.0325, 0.006, z - 0.0312), Vector3.FORWARD, 0.0, 0.005, 14)
	body.use("steel", STEEL).chamfer_box(Vector3(0.0325, 0.0185, z + 0.008), Vector3(0.008, 0.006, 0.018), 0.0015)
	rig.laser_origin = Vector3(0.0325, 0.006, z - 0.034)
	rig.has_laser = true


static func _lens(rig: GunRig, y: float, z: float, half_w: float, half_h: float) -> void:
	rig.lens_center = Vector3(0, y, z)
	rig.lens_half = Vector2(half_w, half_h)


# The main red dot, shaped after the owner's picture: a wide rounded window standing on a
# neck above a tall, plain block with sloped shoulders.
static func _red_dot(rig: GunRig, body: MeshKit, mount: float) -> void:
	var y: = mount + 0.040
	rig.axis_y = y
	var z: = -0.014
	# the block: lower half, a groove, upper half with its shoulders bevelled
	body.use("alloy", Color("1d1c1f")).chamfer_box(Vector3(0, mount + 0.0058, 0.002), Vector3(0.0405, 0.0116, 0.058), 0.0022)
	body.use("dark", DARK).box(Vector3(0, mount + 0.0118, 0.002), Vector3(0.0385, 0.0009, 0.056))
	body.use("alloy", Color("232226")).chamfer_box(Vector3(0, mount + 0.0166, 0.002), Vector3(0.0405, 0.0087, 0.058), 0.0036)
	# neck
	body.use("alloy", Color("1b1a1d")).chamfer_box(Vector3(0, mount + 0.0224, z + 0.002), Vector3(0.031, 0.005, 0.028), 0.0016)
	_window(body, y + 0.0012, z, Vector3(0.0236, 0.0180, 0.0115), Vector3(0.0188, 0.0138, 0.0085), 0.017)
	# a thin lip round the glass and the side knobs of the emitter
	_window(body, y + 0.0012, z + 0.0092, Vector3(0.0206, 0.0155, 0.0098), Vector3(0.0188, 0.0138, 0.0085), 0.0018)
	for side in [-1.0, 1.0]:
		_screw(body, Vector3(side * 0.0204, mount + 0.0058, -0.016), Vector3(side, 0, 0), 0.0034)
		_screw(body, Vector3(side * 0.0204, mount + 0.0058, 0.02), Vector3(side, 0, 0), 0.0034)
	body.use("rubber", RUBBER).cylinder(Vector3(-0.0205, mount + 0.017, 0.002), Vector3(-0.0245, mount + 0.017, 0.002), 0.0052, 0.0052, 14)
	_lens(rig, y + 0.0012, z, 0.0188, 0.0138)
	rig.eye_z = 0.175


static func _hybrid(rig: GunRig, body: MeshKit, mount: float) -> void:
	# a holographic sight with a flip magnifier behind it: you look through the magnifier
	_holographic(rig, body, mount)
	var y: float = rig.axis_y
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, mount + 0.007, 0.066), Vector3(0.026, 0.014, 0.026), 0.003)
	body.chamfer_box(Vector3(0, mount + 0.018, 0.066), Vector3(0.012, 0.016, 0.018), 0.002)
	body.cylinder(Vector3(0, y, 0.05), Vector3(0, y, 0.084), 0.017, 0.017, 28, false, false)
	body.cylinder(Vector3(0, y, 0.084), Vector3(0, y, 0.094), 0.017, 0.0205, 28, false, false)
	body.tube(Vector3(0, y, 0.094), Vector3(0, y, 0.112), 0.0205, 0.0172, 40)
	body.torus(Vector3(0, y, 0.05), Vector3.BACK, 0.017, 0.0016, 26, 6)
	body.use("steel", STEEL).cylinder(Vector3(-0.012, y - 0.006, 0.066), Vector3(-0.026, y - 0.006, 0.066), 0.0045, 0.0045, 12)
	_lens(rig, y, 0.106, 0.0172, 0.0172)
	rig.tan_apparent = 0.0172 / 0.072
	rig.eye_z = 0.106 + 0.072


static func _thermal(rig: GunRig, body: MeshKit, mount: float) -> void:
	var y: = mount + 0.044
	rig.axis_y = y
	body.use("alloy", Color("3a382f")).chamfer_box(Vector3(0, mount + 0.008, -0.02), Vector3(0.034, 0.016, 0.09), 0.003)
	body.chamfer_box(Vector3(0, y, -0.038), Vector3(0.058, 0.052, 0.09), 0.012)
	body.use("alloy", Color("2d2b24")).chamfer_box(Vector3(0, y + 0.029, -0.036), Vector3(0.036, 0.008, 0.06), 0.003)
	body.cylinder(Vector3(0, y, -0.083), Vector3(0, y, -0.104), 0.022, 0.027, 28, false, false)
	body.tube(Vector3(0, y, -0.104), Vector3(0, y, -0.13), 0.027, 0.022, 28)
	body.use("dark", Color("161a22")).disc(Vector3(0, y, -0.106), Vector3.FORWARD, 0.0, 0.022, 28)
	body.use("alloy", Color("3a382f")).cylinder(Vector3(0, y, 0.007), Vector3(0, y, 0.035), 0.019, 0.019, 28, false, false)
	body.use("rubber", RUBBER).cylinder(Vector3(0, y, 0.035), Vector3(0, y, 0.047), 0.019, 0.022, 28, false, false)
	body.tube(Vector3(0, y, 0.047), Vector3(0, y, 0.068), 0.022, 0.018, 40)
	for i in 3:
		body.use("rubber", RUBBER).chamfer_box(Vector3(0.031, y + 0.008 - i * 0.012, -0.02), Vector3(0.004, 0.008, 0.012), 0.0015)
	body.use("steel", STEEL).cylinder(Vector3(-0.028, y, -0.05), Vector3(-0.038, y, -0.05), 0.011, 0.011, 18)
	_lens(rig, y, 0.062, 0.018, 0.018)
	rig.tan_apparent = 0.018 / 0.07
	rig.eye_z = 0.062 + 0.07


static func _holographic(rig: GunRig, body: MeshKit, mount: float) -> void:
	var y: = mount + 0.0385
	rig.axis_y = y
	var hw: = 0.017
	var hh: = 0.013
	var z: = -0.03
	# base and deck
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, mount + 0.0075, -0.002), Vector3(0.038, 0.015, 0.092), 0.004)
	body.use("alloy", EDGE).chamfer_box(Vector3(0, mount + 0.0165, 0.012), Vector3(0.032, 0.004, 0.06), 0.0016)
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, mount + 0.0175, 0.031), Vector3(0.036, 0.011, 0.024), 0.004)
	# hood: thick walls with round shoulders
	for side in [-1.0, 1.0]:
		body.use("alloy", ALLOY).chamfer_box(Vector3(side * (hw + 0.0045), y - 0.004, z), Vector3(0.0075, hh * 2 + 0.008, 0.033), 0.002)
		body.cylinder(Vector3(side * (hw + 0.0032), y + hh + 0.003, z + 0.0168), Vector3(side * (hw + 0.0032), y + hh + 0.003, z - 0.0168), 0.0052, 0.0052, 12)
		body.use("alloy", EDGE).chamfer_box(Vector3(side * (hw + 0.0086), y - 0.006, z), Vector3(0.0018, 0.022, 0.024), 0.0008)
		_screw(body, Vector3(side * (hw + 0.0094), y - 0.013, z + 0.006), Vector3(side, 0, 0), 0.0028)
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, y + hh + 0.0047, z), Vector3(hw * 2 + 0.004, 0.0072, 0.0336), 0.0022)
	body.use("alloy", EDGE).chamfer_box(Vector3(0, y + hh + 0.0086, z + 0.004), Vector3(0.012, 0.0016, 0.018), 0.0006)
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, y - hh - 0.0025, z), Vector3(hw * 2 + 0.002, 0.004, 0.028), 0.001)
	# three rubber buttons and two screws on the back face
	for i in 3:
		body.use("rubber", RUBBER).chamfer_box(Vector3((i - 1) * 0.0092, mount + 0.0165, 0.0438), Vector3(0.0072, 0.0062, 0.002), 0.0009)
		body.use("bright", PAINT).box(Vector3((i - 1) * 0.0092, mount + 0.0165, 0.045), Vector3(0.0022, 0.0006 if i != 1 else 0.0022, 0.0004))
	for side in [-1.0, 1.0]:
		_screw(body, Vector3(side * 0.0138, mount + 0.0065, 0.044), Vector3.BACK, 0.0024)
	# battery tube across the front, with a knurled cap
	body.use("alloy", ALLOY).cylinder(Vector3(-0.022, mount + 0.011, -0.05), Vector3(0.022, mount + 0.011, -0.05), 0.0098, 0.0098, 16)
	body.use("alloy", EDGE).cylinder(Vector3(0.022, mount + 0.011, -0.05), Vector3(0.031, mount + 0.011, -0.05), 0.0106, 0.0106, 16)
	body.use("dark", DARK).torus(Vector3(0.026, mount + 0.011, -0.05), Vector3.RIGHT, 0.0107, 0.0009, 16, 4)
	# throw lever and adjuster knob
	body.use("steel", STEEL).chamfer_box(Vector3(-0.0222, mount + 0.004, 0.012), Vector3(0.006, 0.008, 0.042), 0.0022)
	_screw(body, Vector3(-0.0252, mount + 0.004, 0.028), Vector3.LEFT, 0.0042)
	_screw(body, Vector3(0.019, mount + 0.008, 0.012), Vector3.RIGHT, 0.0052)
	_screw(body, Vector3(0.019, mount + 0.008, -0.012), Vector3.RIGHT, 0.0038)
	_lens(rig, y, z - 0.004, hw, hh)
	rig.eye_z = 0.18


# The four-reticle reflex sight from the owner's photo: rail clamp with two big hex screws,
# flat body, rounded window at the front, numbered brightness dial, and at the back a ribbed
# roof with the windage screw and UP / R markings on its left side.
const HOUSING := Color("2d2e32")
const HOUSING_EDGE := Color("45474c")


static func _reflex(rig: GunRig, body: MeshKit, mount: float) -> void:
	var y := mount + 0.036
	rig.axis_y = y
	var hw := 0.0165
	var hh := 0.0125
	var z := -0.032
	var deck := mount + 0.0195

	# rail clamp: narrower than the body, with a lip that grips each side of the rail
	body.use("alloy", HOUSING).chamfer_box(Vector3(0, mount + 0.0056, 0.002), Vector3(0.028, 0.0098, 0.072), 0.0012)
	for side in [-1.0, 1.0]:
		body.use("alloy", HOUSING_EDGE).chamfer_box(Vector3(side * 0.0128, mount - 0.0006, 0.002), Vector3(0.0032, 0.0034, 0.072), 0.0008)
	for at in [-0.023, 0.025]:
		body.use("steel", HOUSING_EDGE).cylinder(Vector3(-0.0138, mount + 0.0052, at), Vector3(-0.0168, mount + 0.0052, at), 0.0052, 0.005, 16)
		body.use("dark", DARK).disc(Vector3(-0.01695, mount + 0.0052, at), Vector3.LEFT, 0.0, 0.0024, 6)
	body.use("dark", DARK).box(Vector3(0, mount + 0.0108, 0.004), Vector3(0.026, 0.0014, 0.078))

	# the flat body
	body.use("alloy", HOUSING).chamfer_box(Vector3(0, mount + 0.0155, 0.003), Vector3(0.035, 0.008, 0.094), 0.002)

	# window: a thick rounded frame with a little hood over the top
	_window(body, y + 0.0004, z, Vector3(0.0208, 0.0166, 0.0062), Vector3(hw - 0.0004, hh - 0.0004, 0.0036), 0.0105)
	body.use("alloy", HOUSING).chamfer_box(Vector3(0, y + 0.0164, z + 0.0015), Vector3(0.029, 0.0024, 0.0135), 0.0008)
	for side in [-1.0, 1.0]:
		body.push()
		body.move(Vector3(side * 0.0186, 0, 0))
		body.use("alloy", HOUSING).extrude([0.027, deck - 0.001, 0.027, y - 0.001, 0.022, y - 0.004, 0.009, deck + 0.0012, 0.009, deck - 0.001], 0.0017, 0.0005)
		body.pop()

	# brightness dial: knurled drum, numbers round its side, red steps then green
	var centre := Vector3(-0.0062, deck, -0.0025)
	var radius := 0.0108
	body.use("alloy", HOUSING).cylinder(centre - Vector3(0, 0.001, 0), centre + Vector3(0, 0.0074, 0), radius, radius, 28)
	body.cylinder(centre + Vector3(0, 0.0074, 0), centre + Vector3(0, 0.0094, 0), radius * 0.86, radius * 0.82, 28)
	body.use("alloy", HOUSING_EDGE)
	for i in 34:
		var a := TAU * i / 34.0
		body.box(centre + Vector3(cos(a) * radius * 0.86, 0.0084, sin(a) * radius * 0.86), Vector3(0.0007, 0.0022, 0.0007))
	for n in range(1, 8):
		var a := (n - 5) * 0.52
		var out := Vector3(-cos(a), 0, sin(a))
		var right := Vector3(sin(a), 0, cos(a))
		if n <= 5:
			body.use("polymer", Color("c0342a"))
		else:
			body.use("polymer", Color("2f9a48"))
		_stencil(body, str(n), centre + out * (radius + 0.0002) + Vector3(0, 0.0014, 0) - right * 0.0012, right, Vector3.UP, 0.0042)
	body.use("bright", PAINT).disc(Vector3(-0.0177, mount + 0.0158, -0.0025), Vector3.LEFT, 0.0, 0.0009, 8)

	# the back: a thick ribbed roof overhanging a wedge-shaped recess, on solid cheeks
	var top := mount + 0.028
	for side in [-1.0, 1.0]:
		body.push()
		body.move(Vector3(side * 0.0152, 0, 0))
		body.use("alloy", HOUSING).extrude([-0.052, deck - 0.001, -0.052, top - 0.003, -0.037, top - 0.003, -0.022, deck + 0.0012, -0.022, deck - 0.001], 0.0022, 0.0005)
		body.pop()
	body.use("alloy", HOUSING).chamfer_box(Vector3(0, top - 0.0023, 0.0375), Vector3(0.0352, 0.0046, 0.03), 0.0016)
	body.chamfer_box(Vector3(0, deck + 0.0035, 0.047), Vector3(0.028, 0.0075, 0.012), 0.0012)
	body.use("alloy", HOUSING_EDGE)
	for i in 6:
		body.chamfer_box(Vector3(0, top + 0.0003, 0.0262 + i * 0.0047), Vector3(0.028, 0.0012, 0.0024), 0.0004)
	# the screw on the deck under the lip of the roof
	body.use("steel", HOUSING_EDGE).cylinder(Vector3(-0.008, deck - 0.0005, 0.0145), Vector3(-0.008, deck + 0.0016, 0.0145), 0.0036, 0.0034, 14)
	body.use("dark", DARK).disc(Vector3(-0.008, deck + 0.0018, 0.0145), Vector3.UP, 0.0, 0.0017, 6)
	# knurled cap on the back, windage screws on the sides
	body.use("steel", HOUSING_EDGE).cylinder(Vector3(0.004, mount + 0.017, 0.049), Vector3(0.004, mount + 0.017, 0.0565), 0.0062, 0.0062, 18)
	body.use("dark", DARK).torus(Vector3(0.004, mount + 0.017, 0.0545), Vector3.BACK, 0.0062, 0.0006, 18, 4)
	for side in [-1.0, 1.0]:
		body.use("steel", HOUSING_EDGE).cylinder(Vector3(side * 0.0172, mount + 0.0155, 0.026), Vector3(side * 0.0184, mount + 0.0155, 0.026), 0.0042, 0.004, 16)
		body.use("dark", DARK).disc(Vector3(side * 0.01855, mount + 0.0155, 0.026), Vector3(side, 0, 0), 0.0, 0.0019, 6)

	# markings, read from the left
	body.use("bright", PAINT)
	_stencil(body, "R", Vector3(-0.0177, mount + 0.0133, 0.008), Vector3.BACK, Vector3.UP, 0.0044)
	_stencil(body, "UP>", Vector3(-0.0169, deck + 0.0016, 0.034), Vector3.BACK, Vector3.UP, 0.0036)
	for i in 6:  # the turn arrow beside the windage screw
		var a := -1.1 + i * 0.36
		var b := a + 0.36
		body.cylinder(Vector3(-0.0177, mount + 0.0155 + sin(a) * 0.0058, 0.026 + cos(a) * 0.0058),
				Vector3(-0.0177, mount + 0.0155 + sin(b) * 0.0058, 0.026 + cos(b) * 0.0058), 0.00022, 0.00022, 4)

	_lens(rig, y, z, hw, hh)
	rig.eye_z = 0.175


# a rounded rectangle ring; outer and inner are (half width, half height, corner radius)
static func _window(m: MeshKit, y: float, z: float, outer: Vector3, inner: Vector3, depth: float) -> void:
	var rings := []
	for spec: Vector3 in [outer, inner]:
		var points := PackedVector2Array()
		for corner in [[1.0, 1.0, 0.0], [-1.0, 1.0, 0.5], [-1.0, -1.0, 1.0], [1.0, -1.0, 1.5]]:
			var centre := Vector2(corner[0] * (spec.x - spec.z), corner[1] * (spec.y - spec.z))
			for i in 7:
				var a: float = corner[2] * PI + i / 6.0 * PI / 2.0
				points.append(centre + Vector2(cos(a), sin(a)) * spec.z + Vector2(0, y))
		rings.append(points)
	var out: PackedVector2Array = rings[0]
	var into: PackedVector2Array = rings[1]
	var near := z + depth / 2.0
	var far := z - depth / 2.0
	m.use("alloy", HOUSING)
	for i in out.size():
		var j := (i + 1) % out.size()
		var a := out[i]
		var b := out[j]
		var c := into[j]
		var d := into[i]
		for face in [[near, Vector3.BACK], [far, Vector3.FORWARD]]:
			var at: float = face[0]
			m.quad(Vector3(a.x, a.y, at), Vector3(b.x, b.y, at), Vector3(c.x, c.y, at), Vector3(d.x, d.y, at), face[1])
		var n := Vector2(b.y - a.y, a.x - b.x).normalized()
		m.quad(Vector3(a.x, a.y, near), Vector3(b.x, b.y, near), Vector3(b.x, b.y, far), Vector3(a.x, a.y, far), Vector3(n.x, n.y, 0))
		var k := Vector2(c.y - d.y, d.x - c.x).normalized()
		m.quad(Vector3(d.x, d.y, near), Vector3(c.x, c.y, near), Vector3(c.x, c.y, far), Vector3(d.x, d.y, far), Vector3(-k.x, -k.y, 0))


# painted characters as thin raised strokes, in a box 0.6 wide and 1 high
const STROKES := {
	"1": [[0.3, 0, 0.3, 1], [0.1, 0.75, 0.3, 1]],
	"2": [[0, 1, 0.6, 1], [0.6, 1, 0.6, 0.5], [0.6, 0.5, 0, 0.5], [0, 0.5, 0, 0], [0, 0, 0.6, 0]],
	"3": [[0, 1, 0.6, 1], [0.6, 1, 0.6, 0], [0.6, 0.5, 0.1, 0.5], [0.6, 0, 0, 0]],
	"4": [[0, 1, 0, 0.45], [0, 0.45, 0.6, 0.45], [0.5, 1, 0.5, 0]],
	"5": [[0.6, 1, 0, 1], [0, 1, 0, 0.55], [0, 0.55, 0.6, 0.5], [0.6, 0.5, 0.6, 0], [0.6, 0, 0, 0]],
	"6": [[0.6, 1, 0, 1], [0, 1, 0, 0], [0, 0, 0.6, 0], [0.6, 0, 0.6, 0.5], [0.6, 0.5, 0, 0.5]],
	"7": [[0, 1, 0.6, 1], [0.6, 1, 0.2, 0]],
	"U": [[0, 1, 0, 0], [0, 0, 0.6, 0], [0.6, 0, 0.6, 1]],
	"P": [[0, 0, 0, 1], [0, 1, 0.6, 1], [0.6, 1, 0.6, 0.5], [0.6, 0.5, 0, 0.5]],
	"R": [[0, 0, 0, 1], [0, 1, 0.6, 1], [0.6, 1, 0.6, 0.5], [0.6, 0.5, 0, 0.5], [0.15, 0.5, 0.6, 0]],
	">": [[0, 0.5, 0.7, 0.5], [0.4, 0.8, 0.7, 0.5], [0.4, 0.2, 0.7, 0.5]],
}


static func _stencil(m: MeshKit, text: String, origin: Vector3, right: Vector3, up: Vector3, height: float) -> void:
	var at := origin
	for letter in text:
		for s in STROKES[letter]:
			m.cylinder(at + right * s[0] * height + up * s[1] * height, at + right * s[2] * height + up * s[3] * height,
					height * 0.075, height * 0.075, 4)
		at += right * height * 0.95


static func _prism(rig: GunRig, body: MeshKit, mount: float, k: float = 1.0) -> void:
	var y: = mount + 0.039
	rig.axis_y = y
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, mount + 0.007, -0.004), Vector3(0.03, 0.014, 0.07), 0.003)
	body.chamfer_box(Vector3(0, mount + 0.018, -0.004), Vector3(0.018, 0.012, 0.046), 0.002)
	body.tube(Vector3(0, y, 0.056), Vector3(0, y, 0.016), 0.0208 * k, 0.0166 * k, 56)
	body.chamfer_box(Vector3(0, y, -0.012), Vector3(0.038 * k, 0.038 * k, 0.058 * k), 0.012 * k)
	body.cylinder(Vector3(0, y, -0.038), Vector3(0, y, -0.062), 0.019 * k, 0.0232 * k, 28, false, false)
	body.tube(Vector3(0, y, -0.062), Vector3(0, y, -0.096), 0.0232 * k, 0.0198 * k, 28)
	body.use("polymer", Color("7a1c12")).chamfer_box(Vector3(0, y + 0.0215 * k, -0.012), Vector3(0.007, 0.005, 0.044), 0.002)
	body.use("steel", STEEL).cylinder(Vector3(0.016, y, -0.012), Vector3(0.028 * k, y, -0.012), 0.009, 0.009, 16)
	_lens(rig, y, 0.05, 0.0166 * k, 0.0166 * k)
	rig.tan_apparent = 0.0166 * k / 0.068
	rig.eye_z = 0.05 + 0.068


static func _variable(rig: GunRig, body: MeshKit, mount: float, k: float = 1.0) -> void:
	var y: = mount + 0.046
	rig.axis_y = y
	body.use("alloy", ALLOY)
	for z in [0.015, -0.085]:
		body.chamfer_box(Vector3(0, mount + 0.008, z), Vector3(0.028, 0.016, 0.018), 0.003)
		body.chamfer_box(Vector3(0, mount + 0.022, z), Vector3(0.012, 0.022, 0.014), 0.002)
		body.torus(Vector3(0, y, z), Vector3.BACK, 0.0182 * k, 0.0036, 26, 8)
	body.cylinder(Vector3(0, y, 0.052), Vector3(0, y, -0.14), 0.017 * k, 0.017 * k, 26, false, false)
	body.cylinder(Vector3(0, y, -0.14), Vector3(0, y, -0.175 * k), 0.017 * k, 0.0225 * k * k, 26, false, false)
	body.tube(Vector3(0, y, -0.175 * k), Vector3(0, y, -0.215 * k * k), 0.0225 * k * k, 0.0195 * k * k, 28)
	body.cylinder(Vector3(0, y, 0.052), Vector3(0, y, 0.072), 0.017 * k, 0.0228 * k, 28, false, false)
	body.tube(Vector3(0, y, 0.072), Vector3(0, y, 0.11), 0.0228 * k, 0.019 * k, 56)
	body.chamfer_box(Vector3(0, y, -0.038), Vector3(0.038 * k, 0.038 * k, 0.04), 0.01 * k)
	body.use("steel", STEEL).cylinder(Vector3(0, y + 0.017, -0.038), Vector3(0, y + 0.036, -0.038), 0.0125 * k, 0.0125 * k, 20)
	body.cylinder(Vector3(0.017, y, -0.038), Vector3(0.036, y, -0.038), 0.0115 * k, 0.0115 * k, 20)
	body.use("rubber", RUBBER).cylinder(Vector3(0, y, 0.056), Vector3(0, y, 0.07), 0.0215 * k, 0.0225 * k, 28)
	body.use("steel", STEEL).cylinder(Vector3(0.012, y + 0.018, 0.063), Vector3(0.019, y + 0.03, 0.063), 0.004, 0.003, 10)
	_lens(rig, y, 0.104, 0.019 * k, 0.019 * k)
	rig.tan_apparent = 0.019 * k / 0.084
	rig.eye_z = 0.104 + 0.084


static func _irons(rig: GunRig, body: MeshKit, front_z: float) -> void:
	var y: = 0.068
	rig.axis_y = y
	body.use("alloy", ALLOY).chamfer_box(Vector3(0, 0.04, 0.074), Vector3(0.026, 0.012, 0.026), 0.002)
	body.chamfer_box(Vector3(0, 0.052, 0.074), Vector3(0.01, 0.02, 0.007), 0.001)
	body.torus(Vector3(0, y, 0.074), Vector3.BACK, 0.005, 0.0017, 24, 8)
	body.chamfer_box(Vector3(-0.011, 0.056, 0.074), Vector3(0.004, 0.026, 0.01), 0.001)
	body.chamfer_box(Vector3(0.011, 0.056, 0.074), Vector3(0.004, 0.026, 0.01), 0.001)
	body.chamfer_box(Vector3(0, 0.04, front_z), Vector3(0.026, 0.012, 0.028), 0.002)
	body.use("steel", STEEL).box(Vector3(0, (0.046 + y) / 2.0, front_z), Vector3(0.0022, y - 0.046, 0.003))
	body.use("tritium", Color("b8ffc0")).box(Vector3(0, y - 0.0012, front_z + 0.0017), Vector3(0.0016, 0.0018, 0.0004))
	body.use("alloy", ALLOY).chamfer_box(Vector3(-0.0105, 0.06, front_z), Vector3(0.0035, 0.03, 0.01), 0.001)
	body.chamfer_box(Vector3(0.0105, 0.06, front_z), Vector3(0.0035, 0.03, 0.01), 0.001)
	rig.eye_z = 0.074 + 0.105





# ---- the small parts that make it read as a real rifle ----
static func _details(m: MeshKit, stats: Dictionary, loadout: Dictionary) -> void:
	var hg_end: float = stats["handguard_end"]
	var barrel_end: float = stats["barrel_end"]
	var furniture: = Color(stats["furniture"])

	# seam between upper and lower receiver, both sides
	m.use("dark", DARK)
	for side in [-1.0, 1.0]:
		m.box(Vector3(side * 0.0166, -0.0122, -0.008), Vector3(0.0008, 0.0013, 0.188))
	# dust cover hinge, mag release fence, magwell flare
	m.use("steel", STEEL).cylinder(Vector3(0.0188, -0.0055, 0.004), Vector3(0.0188, -0.0055, -0.076), 0.0016, 0.0016, 8)
	m.torus(Vector3(0.0178, -0.033, -0.038), Vector3.RIGHT, 0.0092, 0.0016, 14, 5)
	m.use("alloy", EDGE).extrude([0.02, -0.079, 0.092, -0.073, 0.093, -0.066, 0.019, -0.071], 0.0173, 0.0016)
	# selector pivot with safe and fire marks, bolt catch
	m.use("steel", STEEL).cylinder(Vector3(-0.0158, -0.029, 0.043), Vector3(-0.0215, -0.029, 0.043), 0.0062, 0.0055, 12)
	m.use("bright", PAINT).box(Vector3(-0.0163, -0.0165, 0.043), Vector3(0.0006, 0.003, 0.003))
	m.use("polymer", RED).box(Vector3(-0.0163, -0.029, 0.058), Vector3(0.0006, 0.003, 0.003))
	m.use("bright", PAINT)
	for i in 3:
		m.box(Vector3(-0.0161, -0.044 - i * 0.0042, -0.006), Vector3(0.0005, 0.0013, 0.02 - i * 0.004))
	m.use("steel", EDGE).chamfer_box(Vector3(-0.0188, -0.006, -0.03), Vector3(0.0045, 0.012, 0.011), 0.0016)
	# sling loop behind the receiver
	m.use("steel", STEEL).torus(Vector3(-0.0195, -0.004, 0.099), Vector3.RIGHT, 0.0085, 0.0017, 14, 5)
	# castle nut notches and buffer tube positions
	m.use("dark", DARK)
	for i in 8:
		var a: = TAU * i / 8.0
		m.box(Vector3(cos(a) * 0.0186, 0.002 + sin(a) * 0.0186, 0.1), Vector3(0.0025, 0.0025, 0.007))
	for i in 5:
		m.box(Vector3(0, -0.0133, 0.175 + i * 0.019), Vector3(0.006, 0.002, 0.006))

	# barrel nut, vent holes on the angled faces of the handguard, end cap
	m.use("alloy", EDGE).cylinder(Vector3(0, 0.002, -0.106), Vector3(0, 0.002, -0.118), 0.0262, 0.0262, 16)
	var z: = -0.138
	while z > hg_end + 0.018:
		for corner in [[-1.0, 1.0], [1.0, 1.0], [-1.0, -1.0], [1.0, -1.0]]:
			var x: float = corner[0] * 0.018
			var quad: bool = stats.get("quad_rail", false)
			var y: float = (0.0198 if quad else 0.0208) if corner[1] > 0.0 else (-0.0182 if quad else -0.0214)
			m.push()
			m.move(Vector3(x, y, z))
			m.rot_z(- corner[0] * corner[1] * PI / 4.0)
			m.use("dark", DARK).box(Vector3.ZERO, Vector3(0.008, 0.0012, 0.015))
			m.pop()
		z -= 0.026
	m.use("alloy", EDGE)
	m.torus(Vector3(0, 0.0, hg_end + 0.003), Vector3.BACK, 0.0125, 0.0028, 16, 5)
	# gas tube and barrel steps
	m.use("steel", STEEL).cylinder(Vector3(0, 0.0145, hg_end + 0.02), Vector3(0, 0.0145, hg_end - 0.012), 0.0042, 0.0042, 8)
	m.use("steel", EDGE).cylinder(Vector3(0, 0, barrel_end + 0.03), Vector3(0, 0, barrel_end + 0.022), 0.0108, 0.0108, 14)

	# stock: cheek ridge, cut-outs, adjust lever, ribbed butt pad
	if loadout["stock"] != 2:
		var w: float = 0.025 if loadout["stock"] == 1 else 0.019
		m.use("polymer", furniture).extrude([-0.172, 0.0265, -0.33, 0.031, -0.33, 0.02, -0.172, 0.017], w + 0.0022, 0.003)
		m.use("dark", DARK).extrude([-0.252, -0.008, -0.312, -0.008, -0.312, -0.06, -0.288, -0.05], w + 0.0004, 0.0)
		m.use("polymer", furniture).extrude([-0.262, -0.014, -0.304, -0.014, -0.304, -0.04, -0.29, -0.036], w + 0.0012, 0.0)
		m.use("steel", STEEL).extrude([-0.188, -0.022, -0.238, -0.032, -0.232, -0.042, -0.192, -0.033], 0.0062, 0.0014)
		m.use("dark", DARK).box(Vector3(0, -0.012, 0.325), Vector3(w * 2.0 + 0.0008, 0.016, 0.006))
	m.use("dark", DARK)
	for i in 9:
		m.box(Vector3(0, 0.006 - i * 0.0124, 0.3588 - i * 0.00016), Vector3(0.028, 0.0028, 0.0016))

	# grip texture and beavertail
	m.use("rubber", RUBBER)
	for i in 6:
		var drop: float = i * 0.0105
		m.box(Vector3(0, -0.064 - drop, 0.0822 + drop * 0.27), Vector3(0.0215, 0.0038, 0.004))
	m.use("polymer", furniture).extrude([-0.078, -0.044, -0.098, -0.047, -0.09, -0.056, -0.078, -0.058], 0.0095, 0.003)

	# folded backup sights on the top rail
	m.use("steel", STEEL)
	for at in [0.074, hg_end + 0.016]:
		m.cylinder(Vector3(-0.008, 0.0425, at + 0.01), Vector3(0.008, 0.0425, at + 0.01), 0.002, 0.002, 8)
		for side in [-1.0, 1.0]:
			m.chamfer_box(Vector3(side * 0.0085, 0.046, at - 0.001), Vector3(0.004, 0.005, 0.018), 0.0012)


static func _screw(m: MeshKit, at: Vector3, out: Vector3, r: float) -> void:
	m.use("steel", EDGE).cylinder(at, at + out * 0.0016, r, r * 0.85, 10)
	m.use("dark", DARK).disc(at + out * 0.0018, out, 0.0, r * 0.42, 6)


static func _finger(m: MeshKit, r0: float, r1: float, points: Array) -> void:
	for i in points.size() - 1:
		var a: = lerpf(r0, r1, float(i) / (points.size() - 1))
		var b: = lerpf(r0, r1, float(i + 1) / (points.size() - 1))
		m.capsule(points[i], points[i + 1], a, b, 8)


static func _arm(m: MeshKit, wrist: Vector3, cuff: Vector3, elbow: Vector3) -> void:
	m.use("glove", GLOVE).capsule(wrist, cuff, 0.0255, 0.029, 10)
	m.use("glove", GAUNTLET).capsule(wrist.lerp(cuff, 0.42), cuff, 0.0285, 0.0305, 12)
	m.use("glove", GUARD).torus(wrist.lerp(cuff, 0.55), cuff - wrist, 0.0292, 0.0042, 18, 6)
	m.torus(cuff, cuff - wrist, 0.03, 0.0045, 18, 6)
	m.use("sleeve", SLEEVE).capsule(cuff, elbow, 0.031, 0.047, 12)
	for k in 3:
		var at: = cuff.lerp(elbow, 0.12 + k * 0.17)
		m.torus(at, elbow - cuff, 0.031 + k * 0.0032, 0.0035, 12, 5)


static func _right_hand(m: MeshKit) -> void:
	m.use("glove", GLOVE)
	_finger(m, 0.0165, 0.018, [Vector3(0.0215, -0.052, 0.052), Vector3(0.0235, -0.108, 0.078)])
	_finger(m, 0.017, 0.0175, [Vector3(0.0135, -0.05, 0.072), Vector3(0.018, -0.103, 0.094)])
	for k in 3:
		var y: = -0.072 - k * 0.0182
		var zf: = 0.028 + (- y - 0.06) * 0.38
		m.use("glove", GLOVE)
		_finger(m, 0.0098, 0.0078, [Vector3(0.0235, y, zf + 0.026), Vector3(0.014, y - 0.002, zf - 0.006),
				Vector3(-0.0095, y - 0.004, zf - 0.008), Vector3(-0.0185, y - 0.005, zf + 0.008)])
		m.use("rubber", GUARD).ellipsoid(Vector3(0.0285, y, zf + 0.02), Vector3(0.0065, 0.0085, 0.0095), 5, 8)
	m.use("glove", GLOVE)
	_finger(m, 0.01, 0.0076, [Vector3(0.0215, -0.052, 0.05), Vector3(0.0185, -0.055, 0.014), Vector3(0.0095, -0.059, 0.0), Vector3(-0.001, -0.061, -0.001)])
	_finger(m, 0.0125, 0.0085, [Vector3(0.004, -0.048, 0.078), Vector3(-0.0195, -0.041, 0.054), Vector3(-0.0212, -0.037, 0.026)])
	_arm(m, Vector3(0.022, -0.095, 0.095), Vector3(0.052, -0.132, 0.152), Vector3(0.17, -0.262, 0.42))


static func _left_hand(m: MeshKit, grip: int) -> void:
	m.use("glove", GLOVE)
	if grip == 1:
		_finger(m, 0.016, 0.017, [Vector3(-0.0215, -0.052, -0.186), Vector3(-0.0235, -0.108, -0.184)])
		for k in 4:
			var y: = -0.052 - k * 0.0185
			_finger(m, 0.0096, 0.0078, [Vector3(-0.022, y, -0.19), Vector3(-0.012, y, -0.219), Vector3(0.012, y, -0.22), Vector3(0.019, y, -0.203)])
		_finger(m, 0.012, 0.0085, [Vector3(-0.02, -0.044, -0.176), Vector3(-0.002, -0.038, -0.176), Vector3(0.014, -0.04, -0.194)])
		_arm(m, Vector3(-0.028, -0.088, -0.172), Vector3(-0.07, -0.132, -0.11), Vector3(-0.215, -0.3, 0.18))
		return
	# C clamp: well out on the handguard, fingers under it, thumb over the top rail
	var drop: = -0.012 if grip == 2 else 0.0
	var out: = -0.046
	_finger(m, 0.0175, 0.017, [Vector3(-0.0245, -0.032 + drop, -0.176 + out), Vector3(-0.016, -0.045 + drop, -0.244 + out)])
	for k in 4:
		var z: = -0.178 - k * 0.0222 + out
		m.use("glove", GLOVE)
		_finger(m, 0.0098, 0.0078, [Vector3(-0.008, -0.046 + drop, z), Vector3(0.022, -0.038 + drop, z - 0.002),
				Vector3(0.0335, -0.014, z - 0.004), Vector3(0.028, 0.01, z - 0.005)])
	m.use("glove", GLOVE)
	_finger(m, 0.0135, 0.0088, [Vector3(-0.027, -0.018, -0.214), Vector3(-0.029, 0.024, -0.238),
			Vector3(-0.012, 0.0455, -0.255), Vector3(0.009, 0.046, -0.272)])
	_arm(m, Vector3(-0.036, -0.036 + drop, -0.212), Vector3(-0.088, -0.062 + drop, -0.166), Vector3(-0.29, -0.2, 0.08))
