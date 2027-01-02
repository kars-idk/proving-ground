class_name Ragdoll
extends RefCounted
# A light ragdoll: fifteen points held together by fixed lengths, thrown the way the
# bullet was going. Points cannot be pushed apart by contacts the way rigid bodies
# can, so it never explodes, and it goes to sleep once the body has settled.

const STEP := 1.0 / 60.0
const MOST := 0.11        # furthest a point may move in one step, metres
const BONES := ["DEF-hips", "DEF-spine.003", "DEF-head",
		"DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L", "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R",
		"DEF-thigh.L", "DEF-shin.L", "DEF-foot.L", "DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"]
const THICK := [0.15, 0.17, 0.12, 0.12, 0.07, 0.05, 0.12, 0.07, 0.05, 0.11, 0.08, 0.07, 0.11, 0.08, 0.07]
const TORSO := [0, 1, 3, 6, 9, 12]

var captured := false
var asleep := false

var _p := PackedVector3Array()
var _old := PackedVector3Array()
var _links: Array = []      # [a, b, length, share]
var _apart: Array = []      # [a, b, least]
var _frame0 := Basis.IDENTITY
var _hips0 := Basis.IDENTITY
var _floor := 0.0
var _hit := Vector3.ZERO
var _way := Vector3.FORWARD
var _carry := Vector3.ZERO
var _age := 0.0
var _left := 0.0
var _still := 0


func setup(point: Vector3, direction: Vector3, velocity: Vector3, floor_height: float) -> void:
	_hit = point
	_way = direction.normalized() if direction.length() > 0.01 else Vector3.FORWARD
	_carry = velocity.limit_length(5.0)
	_floor = floor_height


# Take over from the pose the body is in right now.
func capture(sk: Skeleton3D) -> void:
	captured = true
	var world := sk.global_transform
	for name_ in BONES:
		_p.append(world * sk.get_bone_global_pose(sk.find_bone(name_)).origin)
	_p[2] += (world * sk.get_bone_global_pose(sk.find_bone(BONES[2]))).basis.y.normalized() * 0.1
	_hips0 = (world * sk.get_bone_global_pose(sk.find_bone(BONES[0]))).basis
	_frame0 = _frame()
	for i in TORSO.size():
		for j in range(i + 1, TORSO.size()):
			_link(TORSO[i], TORSO[j], 1.0)
	_link(1, 2, 1.0)
	_link(3, 2, 0.35)
	_link(6, 2, 0.35)
	for limb in [[3, 4, 5], [6, 7, 8], [9, 10, 11], [12, 13, 14]]:
		_link(limb[0], limb[1], 1.0)
		_link(limb[1], limb[2], 1.0)
		# a limb cannot fold flat
		var whole: float = _p[limb[0]].distance_to(_p[limb[1]]) + _p[limb[1]].distance_to(_p[limb[2]])
		_apart.append([limb[0], limb[2], whole * 0.5])
	_apart.append_array([[10, 13, 0.16], [11, 14, 0.13], [4, 1, 0.22], [7, 1, 0.22], [5, 0, 0.18], [8, 0, 0.18]])

	var forward := _frame0.z
	var push := Vector3(_way.x, clampf(_way.y, -0.25, 0.3), _way.z)
	_old = _p.duplicate()
	for i in _p.size():
		var near: float = exp(-_p[i].distance_squared_to(_hit) / 0.1)
		var heavy := 1.0 if i in TORSO or i == 2 else 0.45
		var speed := _carry + push * (1.5 * heavy + 2.6 * near)
		if i == 10 or i == 13:
			speed += forward * 0.8          # the knees give way
		elif i == 11 or i == 14:
			speed = _carry * 0.3            # the feet stay where they were planted
		elif i == 0:
			speed += Vector3.DOWN * 0.9
		_old[i] = _p[i] - speed * STEP


func _link(a: int, b: int, share: float) -> void:
	_links.append([a, b, _p[a].distance_to(_p[b]), share])


func _frame() -> Basis:
	var up := (_p[1] - _p[0]).normalized()
	var side := _p[9] - _p[12] + _p[3] - _p[6]
	side = (side - up * side.dot(up)).normalized()
	return Basis(side, up, side.cross(up))


func update(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	if not captured or asleep:
		return
	_left = minf(_left + delta, STEP * 3.0)
	while _left >= STEP and not asleep:
		_left -= STEP
		_step(space)


func _step(space: PhysicsDirectSpaceState3D) -> void:
	_age += STEP
	var fastest := 0.0
	for i in _p.size():
		var v := ((_p[i] - _old[i]) * 0.985).limit_length(MOST)
		fastest = maxf(fastest, v.length())
		_old[i] = _p[i]
		_p[i] += v + Vector3(0.0, -9.8 * STEP * STEP, 0.0)
	var forward := _frame().z
	for round_ in 8:
		for link in _links:
			var a: int = link[0]
			var b: int = link[1]
			var gap := _p[b] - _p[a]
			var length := gap.length()
			if length < 0.0001:
				continue
			var fix := gap * (0.5 * (1.0 - float(link[2]) / length) * float(link[3]))
			_p[a] += fix
			_p[b] -= fix
		for rule in _apart:
			var a: int = rule[0]
			var b: int = rule[1]
			var gap := _p[b] - _p[a]
			var length := gap.length()
			var least: float = rule[2]
			if length < least and length > 0.0001:
				var fix := gap * (0.25 * (least / length - 1.0))
				_p[a] -= fix
				_p[b] += fix
		for i in _p.size():
			if _p[i].y < _floor + THICK[i] * 0.6:
				_p[i].y = _floor + THICK[i] * 0.6
	# knees bend forwards and elbows backwards
	for limb in [[9, 10, 11, 1.0], [12, 13, 14, 1.0], [3, 4, 5, -1.0], [6, 7, 8, -1.0]]:
		var middle: Vector3 = (_p[limb[0]] + _p[limb[2]]) * 0.5
		if (_p[limb[1]] - middle).dot(forward) * float(limb[3]) < 0.0:
			_p[limb[1]] += forward * (0.006 * float(limb[3]))
	# friction on the ground, and walls stop the heavy parts
	for i in _p.size():
		if _p[i].y <= _floor + THICK[i] * 0.6 + 0.005:
			_old[i] = _old[i].lerp(_p[i], 0.3)
	if space:
		for i in [0, 1, 2]:
			if _old[i].distance_squared_to(_p[i]) < 0.00001:
				continue
			var ray := PhysicsRayQueryParameters3D.create(_old[i], _p[i] + (_p[i] - _old[i]).normalized() * THICK[i], 1)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.7:
				_p[i] = hit["position"] + (hit["normal"] as Vector3) * THICK[i]
				_old[i] = _p[i]
	_still = _still + 1 if fastest < 0.004 else 0
	if (_age > 1.0 and _still > 20) or _age > 4.0:
		asleep = true


# Bend the skeleton to match the points. Called from the skeleton modifier.
func apply(sk: Skeleton3D) -> void:
	var into := sk.global_transform.affine_inverse()
	var turned := _frame() * _frame0.inverse()
	sk.set_bone_global_pose(sk.find_bone(BONES[0]), into * Transform3D(turned * _hips0, _p[0]))
	var neck := sk.find_bone("DEF-neck")
	_aim(sk, neck, into * _p[2])
	for limb in [[3, 4, 5], [6, 7, 8], [9, 10, 11], [12, 13, 14]]:
		_aim(sk, sk.find_bone(BONES[limb[0]]), into * _p[limb[1]])
		_aim(sk, sk.find_bone(BONES[limb[1]]), into * _p[limb[2]])


func _aim(sk: Skeleton3D, bone: int, target: Vector3) -> void:
	if bone < 0:
		return
	var pose := sk.get_bone_global_pose(bone)
	var along := pose.basis.y.normalized()
	var want := (target - pose.origin).normalized()
	if want.length() > 0.5 and along.dot(want) < 0.9999 and along.dot(want) > -0.999:
		sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(along, want)) * pose.basis, pose.origin))
