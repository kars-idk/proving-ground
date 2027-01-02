class_name SoldierPose
extends SkeletonModifier3D
# Runs after the walk/crouch animation: bends the spine to the aim and lean, then
# puts both hands on the rifle with a two-bone solve.

var right_target := Vector3.ZERO  # skeleton space
var left_target := Vector3.ZERO
var forward := Vector3(0, 0, 1)   # where the rifle points, skeleton space
var pitch := 0.0
var lean := 0.0
var blade := 0.35                 # torso turned so the support shoulder leads
var head_up := 0.0                # extra neck tilt when lying down
var jolt := 0.0                   # short flinch when hit
var prone := 0.0                  # 0..1, lying down: legs spread, and crawl when moving
var crawl := 0.0
var crawling := 0.0
var clamp := false                # support thumb over the top of the handguard
var ragdoll: Ragdoll              # set when dead

const LEAN := 0.46                # how far the upper body tips over in a full peek


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if ragdoll:
		if not ragdoll.captured:
			_living(sk)
			ragdoll.capture(sk)
		ragdoll.apply(sk)
		return
	_living(sk)


func _living(sk: Skeleton3D) -> void:
	# spine: model faces +Z, so turning about -Y brings the left (+X) shoulder forward
	# the whole body above the waist peeks, not only the head
	_turn(sk, "DEF-spine.001", Vector3.FORWARD, -lean * LEAN)
	_turn(sk, "DEF-spine.002", Vector3.UP, -blade * 0.6)
	_turn(sk, "DEF-spine.002", Vector3.RIGHT, pitch * 0.45 + jolt * 0.25)
	_turn(sk, "DEF-spine.003", Vector3.UP, -blade * 0.4)
	if prone > 0.01:
		for leg in [["L", 1.0, 0.0], ["R", -1.0, 0.5]]:
			var side: String = leg[0]
			var out: float = leg[1]
			var step := maxf(0.0, sin((crawl + float(leg[2])) * TAU)) * crawling
			_turn(sk, "DEF-thigh." + side, Vector3.BACK, out * (0.28 + 0.55 * step) * prone)
			_turn(sk, "DEF-shin." + side, Vector3.BACK, -out * (0.1 + 0.95 * step) * prone)
	_turn(sk, "DEF-neck", Vector3.UP, blade * 0.8)
	_turn(sk, "DEF-neck", Vector3.RIGHT, pitch * 0.35 + head_up)
	_reach(sk, "R", right_target, Vector3(-0.6, -0.8, -0.1))
	_reach(sk, "L", left_target, Vector3(0.9, -0.45, 0.1) if clamp else Vector3(0.45, -0.85, 0.1))
	for side in ["R", "L"]:
		for finger in ["f_index", "f_middle", "f_ring", "f_pinky"]:
			for k in [1, 2, 3]:
				_curl(sk, "DEF-%s.0%d.%s" % [finger, k, side], 0.75)


func _turn(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	var i := sk.find_bone(bone)
	if i < 0 or is_zero_approx(angle):
		return
	var pose := sk.get_bone_global_pose(i)
	# positive pitch looks up: the model faces +Z, so that is a turn about +RIGHT reversed
	var turned := Basis(axis, -angle if axis == Vector3.RIGHT else angle) * pose.basis
	sk.set_bone_global_pose(i, Transform3D(turned, pose.origin))


func _curl(sk: Skeleton3D, bone: String, angle: float) -> void:
	var i := sk.find_bone(bone)
	if i >= 0:
		sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, angle))


func _point(sk: Skeleton3D, i: int, direction: Vector3) -> void:
	var pose := sk.get_bone_global_pose(i)
	var along := pose.basis.y.normalized()
	var want := direction.normalized()
	if along.dot(want) < 0.9999:
		sk.set_bone_global_pose(i, Transform3D(Basis(Quaternion(along, want)) * pose.basis, pose.origin))


func _reach(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3) -> void:
	var upper := sk.find_bone("DEF-upper_arm." + side)
	var fore := sk.find_bone("DEF-forearm." + side)
	var hand := sk.find_bone("DEF-hand." + side)
	if upper < 0 or fore < 0 or hand < 0:
		return
	var a := sk.get_bone_global_rest(upper).origin.distance_to(sk.get_bone_global_rest(fore).origin)
	var b := sk.get_bone_global_rest(fore).origin.distance_to(sk.get_bone_global_rest(hand).origin)
	var from := sk.get_bone_global_pose(upper).origin
	var to := target - from
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.002)
	var dir := to.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var out := (pole - dir * pole.dot(dir)).normalized()
	var elbow := from + dir * a * cos_a + out * a * sqrt(1.0 - cos_a * cos_a)
	_point(sk, upper, elbow - from)
	_point(sk, fore, target - sk.get_bone_global_pose(fore).origin)
	var wrist := forward
	if side == "L":
		wrist = (forward * 0.45 + Vector3(-0.85, 0.2, 0.0)).normalized() if clamp else (forward * 0.6 + Vector3(-0.6, 0.35, 0.0)).normalized()
	else:
		wrist = (forward * 0.9 + Vector3(0.25, 0.1, 0.0)).normalized()
	_point(sk, hand, wrist)
