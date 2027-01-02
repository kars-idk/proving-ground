class_name WeaponAnimationController
extends Node3D



const HIP: = Vector3(0.126, -0.128, -0.29)
const HIP_ROTATION: = Vector3(0.006, 0.06, 0.012)
const AIM_YAW: = 0.0045
const SPRINT: = Vector3(0.055, -0.185, -0.235)
const SPRINT_ROTATION: = Vector3(-0.3, 0.78, 0.3)
const SHOULDER: = Vector3(0.0, 0.0, 0.28)

var rig: GunRig

var recoil: = RecoilMotion.new()
var _lag: = Vector2.ZERO
var _lag_speed: = Vector2.ZERO
var _sprint: = 0.0
var _obstruct: = 0.0
var _bolt: = 0.0
var _trigger: = 0.0
var _click: = 0.0
var _time: = 0.0
var _rng: = RandomNumberGenerator.new()


var _angled: float = 0.0
const GUN_SHARE := Vector3(0.24, 0.16, 0.08)
const DOT_GAIN := 1.05
var _aim_local := Basis.IDENTITY
var _dot: ShaderMaterial
var _lens: MeshInstance3D
var _kick := Vector3.ZERO
var zoom: float = 1.0
# how the rifle is held at the hip so that a see-through magazine is on screen
const SHOW_POS := Vector3(-0.006, 0.022, -0.018)
const SHOW_ROT := Vector3(0.015, 0.04, 0.2)
var _show := 0.0
# point aim: rifle up under the eye, looking over the sight
const POINT := Vector3(0.05, -0.098, -0.255)
const POINT_ROTATION := Vector3(0.004, 0.028, 0.06)
var point_amount := 0.0
# where the eye is in a scope's eye box, and how far it is pushed from the right distance
var eye_shift := Vector2.ZERO
var eye_squeeze := 0.0
var _calm := 0.0
var _slow_angle := Vector3.ZERO
var _slow_offset := Vector3.ZERO
var _slow_kick := Vector3.ZERO
var _was_velocity := Vector3.ZERO
var _inertia := Vector3.ZERO
var _inertia_speed := Vector3.ZERO
var _view_local := Basis.IDENTITY


func equip(new_rig: GunRig) -> void:
	if rig:
		remove_child(rig)
		rig.queue_free()
	rig = new_rig
	add_child(rig)
	_lens = null


func fire_kick(stats: Dictionary, strength: float, aiming: float, interval: float) -> void:
	var flip: = deg_to_rad(stats["flip"]) * strength * lerpf(1.2, 1.0, aiming)
	recoil.shot(flip, stats["side"] / 0.19, stats["kick"] * strength, interval, stats["name"])
	_bolt = 1.0
	_trigger = 1.0


func dry_click() -> void:
	_click = 1.0



func update(delta: float, weapon: Weapon, body: PlayerBody, aiming: float, turn_rate: Vector2, yaw: float,
		obstruction: float, trigger_held: bool, sway_scale: float, bob_scale: float) -> void:
	if rig == null:
		return
	_time += delta
	var stats: = weapon.stats
	var aim: = smoothstep(0.0, 1.0, aiming)
	_sprint = move_toward(_sprint, 1.0 if body.sprinting else 0.0, delta * 4.5)
	_obstruct = lerpf(_obstruct, obstruction, 1.0 - exp(-12.0 * delta))
	var sprint: = smoothstep(0.0, 1.0, _sprint)


	var scoped: bool = WeaponData.SCOPES.has(rig.optic)
	var back_off: float = 0.0 if scoped else 0.02
	var ads_position: = Vector3(0.0, - rig.axis_y, - rig.eye_z - back_off)
	_angled = (HIP_ROTATION.y - AIM_YAW) * (1.0 - aim) * (1.0 - sprint)
	var pointed: = smoothstep(0.0, 1.0, point_amount)
	var ready_pos: = HIP.lerp(POINT, pointed)
	var ready_rot: = HIP_ROTATION.lerp(POINT_ROTATION, pointed)
	_angled = (ready_rot.y - AIM_YAW) * (1.0 - aim) * (1.0 - sprint)
	var pos: = ready_pos.lerp(ads_position, aim).lerp(SPRINT, sprint)
	var rot: = ready_rot.lerp(Vector3.ZERO, aim).lerp(SPRINT_ROTATION, sprint)


	var ergo: float = stats["ergonomics"]
	# a heavy rifle has more to get moving and more to stop
	var trail: float = 0.045 * (1.35 - ergo / 100.0) * lerpf(1.0, 0.7, aim) * sway_scale * (0.75 + stats["weight"] / 14.0)
	var goal: = Vector2(clampf(- turn_rate.y * trail, -0.07, 0.07), clampf(- turn_rate.x * trail, -0.09, 0.09))
	var omega: = 8.0 + ergo * 0.09
	var step: = minf(delta, 1.0 / 30.0)
	_lag_speed += ((goal - _lag) * omega * omega - _lag_speed * 1.35 * omega) * step
	_lag += _lag_speed * step


	var amplitude: float = 0.0021 * [1.0, 0.7, 0.25][body.stance] * (1.0 + (1.0 - body.arm_stamina) * 2.6) * (1.0 + body.exertion * 1.7) * (0.15 if body.holding_breath else 1.0) * (0.7 + stats["weight"] / 12.0) * sway_scale

	amplitude *= lerpf(0.5, 1.0, aim)
	var sway: = Vector2(sin(body.breath_phase) * 1.25 + 0.35 * sin(_time * 1.71), sin(_time * 0.93) + 0.5 * sin(_time * 2.17 + 1.3)) * amplitude


	var cycle: = body.bob_phase * TAU
	var walk: = body.bob_weight * bob_scale * lerpf(1.0, 0.22, aim)
	pos += Vector3(sin(cycle) * 0.0085, - absf(cos(cycle)) * 0.0095 + 0.004, 0.0) * walk
	var side_speed: = Basis(Vector3.UP, yaw).x.dot(body.velocity)
	rot += Vector3(0.0, 0.0, sin(cycle) * 0.022 * walk - side_speed * 0.014 * lerpf(1.0, 0.3, aim))
	pos.y += sin(body.breath_phase - 0.6) * 0.0022 * (1.0 - aim) + body.land_dip * 0.35
	rot.z += -0.05 * body.lean_amount * (1.0 - aim)

	# inertia: starting and stopping throws the rifle against the way the body goes
	var push: = (body.velocity - _was_velocity) / maxf(delta, 0.001)
	_was_velocity = body.velocity
	var local: = Basis(Vector3.UP, yaw).inverse() * push.limit_length(40.0)
	var want: = (-local * 0.0011).limit_length(0.022) * bob_scale
	var step_i: = minf(delta, 1.0 / 30.0)
	_inertia_speed += ((want - _inertia) * 150.0 - _inertia_speed * 17.0) * step_i
	_inertia += _inertia_speed * step_i
	pos += _inertia * lerpf(1.0, 0.22, aim)
	rot += Vector3(-_inertia.z * 1.2, -_inertia.x * 1.4, -_inertia.x * 2.6) * lerpf(1.0, 0.15, aim)

	# going down or getting up: the rifle dips and rolls as the body folds
	var bump: = body.shift
	pos += Vector3(-0.012, -0.045, 0.028) * bump * lerpf(1.0, 0.35, aim)
	rot += Vector3(-0.16, 0.1, 0.2) * bump * lerpf(1.0, 0.25, aim)
	# diving: rifle thrust out in front, clear of the ground
	pos += Vector3(-0.03, -0.055, -0.03) * body.dive_amount
	rot += Vector3(0.12, 0.2, 0.42) * body.dive_amount


	# near a wall: first the rifle pulls back into the shoulder, then it tips up out of the way
	var pulled: = smoothstep(0.0, 0.55, _obstruct)
	var tucked: = smoothstep(0.5, 0.92, _obstruct)
	pos += Vector3(0.0, -0.012, 0.15) * pulled * lerpf(1.0, 0.45, aim)
	pos += Vector3(-0.02, -0.085, 0.06) * tucked
	rot.x += 1.0 * tucked
	rot.y += 0.3 * tucked
	rot.z += 0.22 * tucked

	var pose: = _action_pose(weapon)
	pos += pose[0]
	rot += pose[1]

	pos += Vector3(- _lag.y, _lag.x, 0.0) * 0.12

	var base: = Transform3D(Basis.from_euler(rot), pos)
	recoil.update(delta)
	_kick = _kick.lerp(recoil.angle * Vector3(1.0, 1.0, 0.3), 1.0 - exp(-45.0 * delta))
	# iron sights have no dot to move, so the whole rifle has to show where it points
	var share: Vector3 = Vector3.ONE * DOT_GAIN if rig.optic == WeaponData.IRONS else GUN_SHARE
	# through a magnified sight the per-shot shake is smoothed out, so the reticle swims
	# with the recoil instead of vibrating at every round
	var slow: = 1.0 - exp(-11.0 * delta)
	_slow_angle = _slow_angle.lerp(recoil.angle, slow)
	_slow_offset = _slow_offset.lerp(recoil.offset, slow)
	_slow_kick = _slow_kick.lerp(_kick, 1.0 - exp(- lerpf(13.0, 8.0, _calm) * delta))
	var glass: = aim if scoped else 0.0
	# the first three rounds move the sight with the kick, after that it stays calm
	_calm = move_toward(_calm, 1.0 if recoil.burst() >= 3 and recoil.hold() > 0.3 else 0.0, delta * 9.0)
	var moves: = lerpf(1.0, 0.55, _calm)
	var shown_angle: = (recoil.angle * share).lerp(_slow_angle * share * 0.7 * moves, glass)
	var shown_offset: = recoil.offset.lerp(_slow_offset * 0.8 * moves, glass)
	var aim_kick: = _kick.lerp(_slow_kick, glass)
	# held automatic fire settles the rifle lower and back into the shoulder: at the sight
	# the dot then rides high in the glass and comes back as the gun is caught
	pos += Vector3(0.0, -0.0062, 0.005) * recoil.hold() * aim
	base = Transform3D(Basis.from_euler(rot), pos)
	var turn: = Vector3(_lag.x + sway.x, _lag.y + sway.y, 0.0) + shown_angle
	var steady := Vector3(_lag.x + sway.x, _lag.y + sway.y, 0.0) * (lerpf(1.0, 0.35 / maxf(1.0, sqrt(zoom / 6.0)), aim) if scoped else 1.0)
	var gain: float = 0.8 / zoom if scoped else DOT_GAIN
	_view_local = base.basis * Basis.from_euler(steady)
	_aim_local = base.basis * Basis.from_euler(steady + aim_kick * gain)
	# the eye box: sway, turning and recoil move the eye off the scope's axis. The more
	# the sight magnifies the less room the eye has; at 1x there is no shadow at all
	var tight: = clampf((zoom - 1.0) / 3.5, 0.0, 1.0) if scoped and rig.optic != WeaponData.THERMAL else 0.0
	# (the rifle's lag is left out here: it leans the other way and used to cancel the turn out)
	var off: = Vector2(- sway.y, sway.x) * 8.0 + Vector2(-turn_rate.x, turn_rate.y) * 0.5
	off.x += side_speed * 0.15 # stepping sideways carries the head off the axis
	off += Vector2(-(recoil.angle.y - _slow_angle.y), -(recoil.angle.x - _slow_angle.x)) * 22.0 * moves
	off += Vector2(sin(_time * 1.3), sin(_time * 1.9 + 2.0)) * 0.018 * (1.0 + body.exertion * 4.0)
	off += Vector2(-_inertia.x, _inertia.y) * 24.0
	eye_shift = eye_shift.lerp(off.limit_length(0.62) * tight, 1.0 - exp(-11.0 * delta))
	eye_squeeze = lerpf(eye_squeeze, clampf(recoil.offset.z * 4.5 * moves + body.exertion * 0.02, 0.0, 0.14) * tight, 1.0 - exp(-10.0 * delta))
	var recoil_basis: = Basis.from_euler(turn)
	var about_shoulder: = Transform3D(recoil_basis, SHOULDER - recoil_basis * SHOULDER)
	# only the drawn rifle is canted; shots and sights use `base`, so aim is not affected
	var wanted: bool = rig.rounds != null and Settings.values["mag_tilt"] and weapon.action == Weapon.Action.READY
	_show = move_toward(_show, 1.0 if wanted else 0.0, delta * 3.5)
	var tilted := smoothstep(0.0, 1.0, _show) * (1.0 - aim) * (1.0 - sprint) * (1.0 - tucked)
	var drawn := Transform3D(Basis.from_euler(rot + SHOW_ROT * tilted), pos + SHOW_POS * tilted)
	rig.transform = drawn * about_shoulder * Transform3D(Basis.IDENTITY, shown_offset)
	_animate_parts(delta, weapon, trigger_held, pose)
	_update_dot()


static func _track(keys: Array, t: float) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var f: = smoothstep(0.0, 1.0, (t - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]))
			return lerp(keys[i - 1][1], keys[i][1], f)
	return keys[keys.size() - 1][1]



func _action_pose(weapon: Weapon) -> Array:
	var none: = Vector3.ZERO
	var t: = weapon.progress()
	var out: = [none, none, none, none, 0.0, 0.0]
	match weapon.action:
		Weapon.Action.DRAW:
			out[0] = _track([[0.0, Vector3(0.03, -0.22, 0.05)], [1.0, none]], t)
			out[1] = _track([[0.0, Vector3(-0.65, 0.35, 0.25)], [1.0, none]], t)
		Weapon.Action.RELOAD:
			var empty: = weapon.empty_reload
			var tilt: = Vector3(0.26, -0.12, -0.5)
			var back_to: = 0.9 if empty else 0.78
			out[0] = _track([[0.0, none], [0.11, Vector3(-0.015, 0.028, 0.025)], [back_to, Vector3(-0.015, 0.028, 0.025)], [1.0, none]], t)
			out[1] = _track([[0.0, none], [0.11, tilt], [back_to - 0.06, tilt], [1.0, none]], t)
			var s: = 0.8 if empty else 1.0
			out[2] = _track([[0.0, none], [0.13 * s, none], [0.23 * s, Vector3(-0.01, -0.13, 0.02)], [0.33 * s, Vector3(-0.12, -0.5, 0.12)],
					[0.42 * s, Vector3(-0.12, -0.5, 0.12)], [0.54 * s, Vector3(-0.02, -0.12, 0.02)], [0.6 * s, Vector3(0.0, -0.035, 0.004)], [0.64 * s, none]], t)
			var grab: = Vector3(0.0, -0.105, 0.135)
			var holding: float = _track([[0.02, 0.0], [0.12 * s, 1.0], [0.64 * s, 1.0], [0.76 * s, 0.0]], t)
			out[3] = (grab + out[2]) * holding
			if empty:
				var charge: = Vector3(-0.012, 0.055, 0.285)
				var to_handle: float = _track([[0.54, 0.0], [0.66, 1.0], [0.82, 1.0], [0.96, 0.0]], t)
				var pull: float = _track([[0.68, 0.0], [0.75, 0.075], [0.79, 0.075], [0.815, 0.0]], t)
				out[3] = out[3].lerp(charge + Vector3(0, 0, pull), to_handle)
				out[5] = pull

				out[4] = 0.068 if t < 0.8 else 0.0
		Weapon.Action.CHECK:
			var look: = Vector3(0.12, -0.42, -0.85)
			out[0] = _track([[0.0, none], [0.17, Vector3(-0.035, 0.04, 0.02)], [0.8, Vector3(-0.035, 0.04, 0.02)], [1.0, none]], t)
			out[1] = _track([[0.0, none], [0.17, look], [0.8, look], [1.0, none]], t)
			out[2] = _track([[0.18, none], [0.32, Vector3(-0.01, -0.085, 0.015)], [0.58, Vector3(-0.01, -0.085, 0.015)], [0.7, none]], t)
			var holding: float = _track([[0.02, 0.0], [0.17, 1.0], [0.72, 1.0], [0.92, 0.0]], t)
			out[3] = (Vector3(0.0, -0.105, 0.135) + out[2]) * holding
		Weapon.Action.INSPECT:
			var left: = Vector3(0.16, 0.85, 0.55)
			var right: = Vector3(0.12, -0.5, -0.55)
			out[0] = _track([[0.0, none], [0.15, Vector3(-0.055, 0.03, -0.035)], [0.42, Vector3(-0.055, 0.03, -0.035)],
					[0.58, Vector3(-0.085, 0.035, -0.02)], [0.85, Vector3(-0.085, 0.035, -0.02)], [1.0, none]], t)
			out[1] = _track([[0.0, none], [0.15, left], [0.42, left], [0.58, right], [0.85, right], [1.0, none]], t)
	return out


func _animate_parts(delta: float, weapon: Weapon, trigger_held: bool, pose: Array) -> void:
	_bolt = maxf(0.0, _bolt - delta / 0.06)
	_click = maxf(0.0, _click - delta * 9.0)
	_trigger = move_toward(_trigger, 1.0 if trigger_held else 0.0, delta * 20.0)
	var travel: float = pose[4]
	if weapon.action != Weapon.Action.RELOAD:
		travel = 0.068 if weapon.bolt_locked_open() else sin(_bolt * PI) * 0.066
	rig.bolt.position = Vector3(0, 0, travel)
	rig.handle.position = Vector3(0, 0, pose[5])
	rig.magazine.position = pose[2]
	if rig.rounds:
		# the fresh magazine is already full while it is still on its way in
		var swapped := weapon.action == Weapon.Action.RELOAD and weapon.progress() >= (0.33 if weapon.empty_reload else 0.42)
		rig.rounds.feed(int(weapon.stats["mag"]) if swapped else weapon.magazine, delta)
	rig.support.position = pose[3]
	rig.trigger.position = Vector3(0, 0, 0.0035 * _trigger + 0.001 * _click)



func sight_basis() -> Basis:
	# the gun is drawn angled at the hip, but shots still go to the middle of the screen
	var holder: Basis = global_transform.basis.orthonormalized()
	var straight: Basis = holder * Basis(Vector3.UP, - _angled) * holder.inverse()
	return (straight * holder * _aim_local).orthonormalized()


func point(local: Vector3) -> Vector3:
	return rig.global_transform * local


func _update_dot() -> void:
	if rig.optic not in [WeaponData.RED_DOT, WeaponData.HOLO, WeaponData.REFLEX]:
		return
	if _lens == null:
		for m in rig.find_children("*", "MeshInstance3D", true, false):
			if m.mesh is QuadMesh and m.position.distance_to(rig.lens_center) < 0.01:
				_lens = m
		if _lens == null:
			return
	if _dot == null:
		var code := Shader.new()
		code.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec3 aim = vec3(0.0, 0.0, -1.0);
uniform float clip_scale = 1.0;
uniform float holo = 0.0;
// the reflex sight's pattern: -1 none, 0 dot, 1 cross, 2 circle and dot, 3 circle and cross
uniform int pattern = -1;
uniform vec3 tint = vec3(3.0, 0.08, 0.04);
void vertex() { Z_CLIP_SCALE = clip_scale; }
void fragment() {
	vec3 off = normalize(VERTEX) - aim;
	float d = length(off);
	float soft = max(fwidth(d) * 0.8, 0.0001);
	float size = mix(0.0016, 0.0010, holo);
	float core = 1.0 - smoothstep(size - soft, size + soft, d);
	float ring = 1.0 - smoothstep(0.0006 - soft, 0.0006 + soft, abs(d - 0.0105));
	if (abs(off.y) < 0.0007 && abs(off.x) > 0.0105 && abs(off.x) < 0.0142) {
		ring = 1.0;
	}
	if (abs(off.x) < 0.0007 && off.y < -0.0105 && off.y > -0.0142) {
		ring = 1.0;
	}
	float marks = ring * holo;
	if (pattern >= 0) {
		float fine = pattern == 0 ? 0.0021 : 0.0012;
		core = 1.0 - smoothstep(fine - soft, fine + soft, d);
		bool circle = pattern >= 2;
		bool arms = pattern == 1 || pattern == 3;
		marks = 0.0;
		if (circle) {
			marks += 1.0 - smoothstep(0.0006 - soft, 0.0006 + soft, abs(d - 0.0125));
		}
		float reach = max(abs(off.x), abs(off.y));
		if (arms && reach > 0.0035 && reach < (circle ? 0.0125 : 0.015)) {
			marks += 1.0 - smoothstep(0.0006 - soft, 0.0006 + soft, min(abs(off.x), abs(off.y)));
		}
	}
	float lit = clamp(core + marks + exp(-d * 650.0) * 0.45, 0.0, 1.0);
	ALBEDO = mix(vec3(0.45, 0.55, 0.6), tint, lit);
	ALPHA = clamp(lit + 0.05, 0.0, 1.0);
}"""
		_dot = ShaderMaterial.new()
		_dot.shader = code
		_dot.set_shader_parameter("clip_scale", MaterialLibrary.VIEW_Z_CLIP)
	_lens.material_override = _dot
	_dot.set_shader_parameter("holo", 1.0 if rig.optic == WeaponData.HOLO else 0.0)
	var reflex: bool = rig.optic == WeaponData.REFLEX
	var green: bool = reflex and Settings.values["reflex_colour"] == "green"
	_dot.set_shader_parameter("pattern", int(Settings.num("reflex_reticle")) if reflex else -1)
	_dot.set_shader_parameter("tint", Vector3(0.05, 2.4, 0.2) if green else Vector3(3.0, 0.08, 0.04))
	var eye: Basis = get_parent().global_transform.basis.orthonormalized()
	_dot.set_shader_parameter("aim", eye.inverse() * -sight_basis().z)


func view_basis() -> Basis:
	var keep := _aim_local
	_aim_local = _view_local
	var out := sight_basis()
	_aim_local = keep
	return out
