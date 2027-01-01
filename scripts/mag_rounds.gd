class_name MagRounds
extends Node3D
# The rounds in a see-through magazine. They sit in two staggered columns along the curve of
# the body: every shot takes the top one, the rest climb half a place, and the follower and
# spring come up behind them.

const BELOW := 0.6   # how far past the last slot the spring is seated

var slots: Array = []   # [y, z, angle] down the magazine, top first
var capacity := 30
var shown := -1.0
var half_gap := 0.0052  # each column's distance from the centre line

var _rounds: MultiMeshInstance3D
var _follower: MeshInstance3D
var _spring: Array[MeshInstance3D] = []


static func create(at: Array, round_mesh: Mesh, total: int, gap: float, lib: MaterialLibrary, world: bool) -> MagRounds:
	var r := MagRounds.new()
	r.name = "rounds"
	r.slots = at
	r.capacity = total
	r.half_gap = gap
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = round_mesh
	many.instance_count = total
	many.custom_aabb = AABB(Vector3(-0.02, -0.26, -0.16), Vector3(0.04, 0.24, 0.2))
	r._rounds = MultiMeshInstance3D.new()
	r._rounds.multimesh = many
	r._dress(r._rounds, world)

	var plate := MeshKit.new()
	plate.use("polymer", Color("3d3a2c")).chamfer_box(Vector3.ZERO, Vector3(gap * 3.6, 0.0056, 0.047), 0.0012)
	plate.chamfer_box(Vector3(-gap * 0.9, 0.0038, 0.0), Vector3(gap * 1.5, 0.003, 0.038), 0.0008)
	r._follower = MeshInstance3D.new()
	r._follower.mesh = plate.build(lib, not world)
	r._dress(r._follower, world)

	var wire := MeshKit.new()
	wire.use("steel", Color("6c6e70")).chamfer_box(Vector3.ZERO, Vector3(gap * 3.2, 0.0014, 0.042), 0.0006)
	var bar := wire.build(lib, not world)
	for i in 5:
		var coil := MeshInstance3D.new()
		coil.mesh = bar
		r._dress(coil, world)
		r._spring.append(coil)
	r.show_count(total)
	return r


func _dress(node: GeometryInstance3D, world: bool) -> void:
	if not world:
		node.layers = 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.lod_bias = 128.0
	add_child(node)


# where the centre line is, `depth` places down from the top
func place(depth: float) -> Transform3D:
	var last := slots.size() - 2
	var i := clampi(floori(depth), 0, last)
	var t := depth - i
	var a: Array = slots[i]
	var b: Array = slots[i + 1]
	return Transform3D(Basis(Vector3.RIGHT, lerpf(a[2], b[2], t)),
			Vector3(0.0, lerpf(a[0], b[0], t), lerpf(a[1], b[1], t)))


# call every frame with the true count; a change of one shot slides, a new magazine swaps
func feed(count: int, delta: float) -> void:
	if absf(count - shown) > 3.0:
		show_count(count)
	elif not is_equal_approx(count, shown):
		show_count(move_toward(shown, float(count), delta * 28.0))


func show_count(count: float) -> void:
	shown = clampf(count, 0.0, capacity)
	var bottom := slots.size() - 1.0
	var used := 0
	for r in ceili(shown - 0.001):   # r counts from the bottom of the stack
		var depth := (shown - 1.0 - r) * 0.5
		if depth > bottom + 0.01:
			continue
		var at := place(depth)
		at.origin.x = half_gap if r % 2 == 1 else -half_gap
		_rounds.multimesh.set_instance_transform(used, at)
		used += 1
	_rounds.multimesh.visible_instance_count = used
	var under := shown * 0.5 + 0.2
	_follower.visible = under <= bottom + BELOW
	if _follower.visible:
		_follower.transform = place(under)
	var seat := bottom + BELOW
	for i in _spring.size():
		var coil := _spring[i]
		var depth := lerpf(under + 0.5, seat, (i + 0.5) / _spring.size())
		coil.visible = under + 0.5 < seat
		if coil.visible:
			var at := place(depth)
			coil.transform = at * Transform3D(Basis(Vector3.RIGHT, 0.14 if i % 2 == 0 else -0.14), Vector3.ZERO)
