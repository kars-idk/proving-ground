class_name PlayerBody
extends CharacterBody3D


signal footstep(surface_height: float, loudness: float)
signal stance_changed(stance: int)
signal landed(speed: float)

enum Stance { STAND, CROUCH, PRONE }

const EYE: Array = [1.66, 1.05, 0.38]
const HEIGHT: Array = [1.8, 1.25, 0.6]
const SPEED: Array = [2.15, 1.25, 0.55]
const SPRINT_SPEED: = 4.5
const RADIUS: = 0.28
# leaning bends the body at the hips: how far the eyes sit above that pivot in each
# stance, and the angle at full lean
const LEAN_ARM: Array = [0.72, 0.52, 0.29]
const LEAN_ANGLE: = 0.5
const LEAN_OFFSET: Array = [0.345, 0.249, 0.139]
const LEAN_ROLL: = 0.28
# seconds to go from one stance to another
const SHIFT_TIME: Dictionary = { 1: 0.36, 10: 0.38, 12: 0.6, 21: 0.72, 2: 0.82, 20: 1.0 }
# ground grip in metres per second, per second: quick to start, quicker to stop
const ACCEL: = 17.0
const BRAKE: = 30.0

var stance: int = Stance.STAND
var lean: = 0.0
var lean_amount: = 0.0
var eye_height: float = EYE[0]
var sprinting: = false
var leg_stamina: = 1.0
var arm_stamina: = 1.0
var breath: = 1.0
var holding_breath: = false
var exertion: = 0.0
var breath_phase: = 0.0
var bob_phase: = 0.0
var bob_weight: = 0.0
var land_dip: = 0.0
var speed_flat: = 0.0
var max_lean_offset: = 1.0
var shift: = 0.0          # 0..1 bump while changing stance, for the rifle and camera
var dive_amount: = 0.0    # 0..1 while flying through a dive
var free_height: = 0.0    # free crouch: raise or lower the eyes a little within a stance
# where the player may be: the range, or the team map when it is loaded
var bounds_low: = Vector3(-28.0, 0.0, -300.0)
var bounds_high: = Vector3(28.0, 0.0, 12.0)

var _lean_velocity: = 0.0
var _shift_from: = 1.66
var _shift_t: = 1.0
var _shift_length: = 0.36
var _shift_code: = 0
var _free: = 0.0
var _dive_time: = 0.0
var _land_velocity: = 0.0
var _was_grounded: = true
var _fall_speed: = 0.0
var _shape: CapsuleShape3D
var _collider: CollisionShape3D


func _ready() -> void:
	_shape = CapsuleShape3D.new()
	_shape.radius = RADIUS
	_shape.height = HEIGHT[0]
	_collider = CollisionShape3D.new()
	_collider.shape = _shape
	_collider.position.y = HEIGHT[0] / 2.0
	add_child(_collider)
	floor_snap_length = 0.2
	collision_layer = 2
	collision_mask = 1


func set_stance(target: int) -> void:
	if target == stance:
		return
	if target < stance and not _can_stand(target):
		return
	_shift_code = stance * 10 + target
	_shift_from = eye_height
	_shift_length = SHIFT_TIME.get(_shift_code, 0.5)
	_shift_t = 0.0
	free_height = 0.0
	stance = target
	sprinting = false
	_shape.height = maxf(HEIGHT[stance], RADIUS * 2.0)
	_collider.position.y = _shape.height / 2.0
	stance_changed.emit(stance)


func _can_stand(target: int) -> bool:
	if not is_inside_tree():
		return true
	var space: = get_world_3d().direct_space_state
	var query: = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, HEIGHT[target], 0), 1)
	return space.intersect_ray(query).is_empty()


# -1 is all the way left, 1 all the way right, anything between is a partial peek
func set_lean(amount: float) -> void:
	lean = clampf(amount, -1.0, 1.0)
	if absf(lean) < 0.06:
		lean = 0.0
	else:
		sprinting = false


# moving to or from the ground: the hands are busy holding the body up
func shifting() -> bool:
	return _dive_time > 0.0 or (_shift_t < 0.72 and (_shift_code % 10 == Stance.PRONE or _shift_code / 10 == Stance.PRONE))


# throw yourself flat, forwards, out of a run
func dive(yaw: float) -> bool:
	if stance != Stance.STAND or not is_on_floor() or speed_flat < 2.6:
		return false
	var forward: = Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -1.0)
	set_stance(Stance.PRONE)
	_shift_length = 0.55
	_dive_time = 0.7
	velocity = forward * maxf(speed_flat + 0.7, 4.6)
	velocity.y = 2.3
	lean = 0.0
	leg_stamina = maxf(0.0, leg_stamina - 0.08)
	return true


func jump() -> void:
	if stance != Stance.STAND:
		set_stance(stance - 1)
		return
	if is_on_floor() and leg_stamina > 0.15:
		velocity.y = 3.0
		leg_stamina = maxf(0.0, leg_stamina - 0.07)



func simulate(delta: float, move: Vector2, sprint_requested: bool, aiming: float, yaw: float, weight: float) -> void:
	var grounded: = is_on_floor()
	sprinting = sprint_requested and move.y > 0.3 and stance == Stance.STAND and leg_stamina > 0.04 and aiming < 0.2 and lean == 0.0
	var top: float = SPRINT_SPEED if sprinting else SPEED[stance]
	top *= lerpf(1.0, 0.55, aiming) * (1.0 - maxf(0.0, weight - 3.0) * 0.05) * (1.0 - 0.25 * absf(lean_amount))
	if _shift_t < 1.0:
		top *= 0.45 if shifting() else 0.8
	var wish: = Vector2(move.x * 0.82, move.y if move.y > 0.0 else move.y * 0.72)
	if sprinting:
		wish = Vector2(move.x * 0.3, 1.0)
	var basis: = Basis(Vector3.UP, yaw)
	var target: Vector3 = basis * Vector3(wish.x, 0.0, - wish.y) * top
	var flat: = Vector3(velocity.x, 0.0, velocity.z)
	var rate: = 1.5
	if grounded:
		rate = ACCEL if target.length() > flat.length() and target.dot(flat) >= 0.0 else BRAKE
	if _dive_time > 0.0:
		_dive_time -= delta
		rate = 9.0 if grounded and _dive_time < 0.45 else 0.0
		target = Vector3.ZERO
	flat = flat.move_toward(target, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if not grounded:
		velocity.y -= Ballistics.GRAVITY * delta
		_fall_speed = maxf(_fall_speed, - velocity.y)
	move_and_slide()
	position.x = clampf(position.x, bounds_low.x, bounds_high.x)
	position.z = clampf(position.z, bounds_low.z, bounds_high.z)
	if position.y < bounds_low.y - 0.5:
		position.y = bounds_low.y + 0.1
		velocity = Vector3.ZERO
	if is_on_floor() and not _was_grounded:
		_land_velocity = - minf(_fall_speed, 4.0) * 0.22
		landed.emit(_fall_speed)
		_fall_speed = 0.0
	_was_grounded = is_on_floor()
	speed_flat = Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	_update_body(delta, aiming, weight)


func _update_body(delta: float, aiming: float, weight: float) -> void:

	var h: = minf(delta, 1.0 / 30.0)
	_update_stance(delta)
	dive_amount = move_toward(dive_amount, 1.0 if _dive_time > 0.25 else 0.0, delta * 5.0)
	_lean_velocity += (121.0 * (lean - lean_amount) - 22.0 * _lean_velocity) * h
	lean_amount += _lean_velocity * h
	_land_velocity += (-130.0 * land_dip - 18.0 * _land_velocity) * h
	land_dip += _land_velocity * h

	if sprinting:
		leg_stamina = maxf(0.0, leg_stamina - 0.028 * delta)
		exertion = minf(1.0, exertion + 0.12 * delta)
	else:
		leg_stamina = minf(1.0, leg_stamina + (0.3 if speed_flat < 0.3 else 0.2) * delta)
		exertion = maxf(0.0, exertion - 0.11 * delta)
	if aiming > 0.5:
		var posture: float = [1.0, 0.7, 0.2][stance]
		arm_stamina = maxf(0.0, arm_stamina - 0.009 * (weight / 3.5) * posture * (1.7 if holding_breath else 1.0) * delta)
	else:
		arm_stamina = minf(1.0, arm_stamina + 0.3 * delta)
	if holding_breath:
		breath = maxf(0.0, breath - 0.12 * delta)
		if breath <= 0.0:
			holding_breath = false
			exertion = minf(1.0, exertion + 0.35)
	else:
		breath = minf(1.0, breath + 0.35 * delta)
		breath_phase = fmod(breath_phase + TAU * lerpf(0.24, 0.75, exertion) * delta, TAU * 8.0)

	var stride: = 2.3 if sprinting else (1.45 if stance == Stance.STAND else 1.1)
	var previous: = int(floor(bob_phase * 2.0))
	bob_phase = fmod(bob_phase + speed_flat * delta / stride, 64.0)
	bob_weight = lerpf(bob_weight, clampf(speed_flat / 2.7, 0.0, 1.8), 1.0 - exp(-8.0 * delta))
	if speed_flat > 0.4 and int(floor(bob_phase * 2.0)) != previous:
		var loud: float = 1.0 if sprinting else [0.6, 0.3, 0.25][stance]
		footstep.emit(global_position.y, loud)


# the eyes on their way from one stance to another: down in two movements for prone
# (to a knee, then flat), with a little settle of weight at the bottom
func _update_stance(delta: float) -> void:
	_free = lerpf(_free, free_height, 1.0 - exp(-12.0 * delta))
	var rest: float = EYE[stance] + _free
	if _shift_t >= 1.0:
		eye_height = rest
		shift = 0.0
		return
	_shift_t = minf(1.0, _shift_t + delta / _shift_length)
	var t: = _shift_t
	var via: float = EYE[Stance.CROUCH]
	if _shift_code == Stance.STAND * 10 + Stance.PRONE and _dive_time <= 0.0:
		eye_height = lerpf(_shift_from, via, smoothstep(0.0, 0.45, t)) if t < 0.45 else lerpf(via, rest, smoothstep(0.45, 1.0, t))
	elif _shift_code == Stance.PRONE * 10 + Stance.STAND:
		eye_height = lerpf(_shift_from, via, smoothstep(0.0, 0.58, t)) if t < 0.58 else lerpf(via, rest, smoothstep(0.58, 1.0, t))
	else:
		eye_height = lerpf(_shift_from, rest, t * t * t * (t * (t * 6.0 - 15.0) + 10.0))
	if rest < _shift_from:
		eye_height -= 0.04 * sin(PI * clampf((t - 0.55) / 0.45, 0.0, 1.0))
	var heavy: = _shift_code % 10 == Stance.PRONE or _shift_code / 10 == Stance.PRONE
	shift = sin(PI * t) * (1.0 if heavy else 0.5)
