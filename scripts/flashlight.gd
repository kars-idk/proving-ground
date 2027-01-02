class_name Flashlight
extends RefCounted
# The weapon light: the beam itself, the torch body on the rifle, and how much
# somebody else's light blinds whoever is looking into it.

const RANGE := 55.0
const CONE := 21.0           # degrees either side


static func beam() -> SpotLight3D:
	var light := SpotLight3D.new()
	light.spot_range = RANGE
	light.spot_angle = CONE
	light.spot_attenuation = 0.7
	light.spot_angle_attenuation = 1.6
	light.light_energy = 7.0
	light.light_color = Color(1.0, 0.96, 0.88)
	light.light_cull_mask = 1
	light.shadow_enabled = false
	light.visible = false
	return light


# a small torch on the left of the handguard
static func body(muzzle: Vector3, layer: int) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(-0.036, -0.004, muzzle.z + 0.2)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.05, 0.05, 0.055)
	metal.metallic = 0.6
	metal.roughness = 0.45
	for spec in [[0.012, 0.085, 0.0], [0.0165, 0.028, -0.052]]:
		var tube := CylinderMesh.new()
		tube.top_radius = spec[0]
		tube.bottom_radius = spec[0]
		tube.height = spec[1]
		tube.radial_segments = 14
		tube.material = metal
		var part := MeshInstance3D.new()
		part.mesh = tube
		part.rotation.x = PI / 2.0
		part.position.z = spec[2]
		part.layers = layer
		root.add_child(part)
	return root


# 0..1: how hard a light at `from`, pointing along `way`, hits eyes at `eye` looking along `look`
static func blinding(from: Vector3, way: Vector3, eye: Vector3, look: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var to := eye - from
	var far := to.length()
	if far < 0.3 or far > RANGE:
		return 0.0
	to /= far
	var inside := smoothstep(cos(deg_to_rad(CONE)), cos(deg_to_rad(6.0)), way.dot(to))
	var facing := smoothstep(0.4, 0.95, look.dot(-to))
	var amount := inside * facing * (1.0 - smoothstep(RANGE * 0.35, RANGE, far))
	if amount <= 0.01 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, eye - to * 0.4, 1)).is_empty():
		return 0.0
	return amount
