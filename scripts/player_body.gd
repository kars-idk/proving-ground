class_name PlayerBody
extends CharacterBody3D


signal footstep(surface_height: float, loudness: float)
signal stance_changed(stance: int)
signal landed(speed: float)

enum Stance { STAND, CROUCH, PRONE }

const EYE: Array = [1.66, 1.12, 0.4]
const HEIGHT: Array = [1.8, 1.3, 0.6]
const SPEED: Array = [2.7, 1.55, 0.65]
const SPRINT_SPEED: = 5.2
const RADIUS: = 0.28
const LEAN_OFFSET: Array = [0.34, 0.27, 0.14]
const LEAN_ROLL: = 0.24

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

var _lean_velocity: = 0.0
var _eye_velocity: = 0.0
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


func jump() -> void:
	if stance != Stance.STAND:
		set_stance(stance - 1)
		return
	if is_on_floor() and leg_stamina > 0.15:
		velocity.y = 3.0
		leg_stamina = maxf(0.0, leg_stamina - 0.18)



func simulate(delta: float, move: Vector2, sprint_requested: bool, aiming: float, yaw: float, weight: float) -> void:
	var grounded: = is_on_floor()
	sprinting = sprint_requested and move.y > 0.6 and stance == Stance.STAND and leg_stamina > 0.04 and aiming < 0.2 and lean == 0.0
	var top: float = SPRINT_SPEED if sprinting else SPEED[stance]
	top *= lerpf(1.0, 0.55, aiming) * (1.0 - maxf(0.0, weight - 3.0) * 0.05) * (1.0 - 0.25 * absf(lean_amount))
	var wish: = Vector2(move.x * 0.82, move.y if move.y > 0.0 else move.y * 0.72)
	if sprinting:
		wish = Vector2(move.x * 0.3, 1.0)
	var basis: = Basis(Vector3.UP, yaw)
	var target: Vector3 = basis * Vector3(wish.x, 0.0, - wish.y) * top
	var flat: = Vector3(velocity.x, 0.0, velocity.z)
	var rate: = (11.0 if target.length() > flat.length() else 14.0) if grounded else 1.5
	flat = flat.move_toward(target, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if not grounded:
		velocity.y -= Ballistics.GRAVITY * delta
		_fall_speed = maxf(_fall_speed, - velocity.y)
	move_and_slide()
	position.x = clampf(position.x, -28.0, 28.0)
	position.z = clampf(position.z, -300.0, 12.0)
	if position.y < -0.5:
		position.y = 0.1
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
	var omega: = 9.0 if stance != Stance.PRONE else 6.5
	_eye_velocity += (omega * omega * (EYE[stance] - eye_height) - 2.0 * omega * _eye_velocity) * h
	eye_height += _eye_velocity * h
	_lean_velocity += (121.0 * (lean - lean_amount) - 22.0 * _lean_velocity) * h
	lean_amount += _lean_velocity * h
	_land_velocity += (-130.0 * land_dip - 18.0 * _land_velocity) * h
	land_dip += _land_velocity * h

	if sprinting:
		leg_stamina = maxf(0.0, leg_stamina - 0.085 * delta)
		exertion = minf(1.0, exertion + 0.28 * delta)
	else:
		leg_stamina = minf(1.0, leg_stamina + (0.14 if speed_flat < 0.3 else 0.08) * delta)
		exertion = maxf(0.0, exertion - 0.11 * delta)
	if aiming > 0.5:
		var posture: float = [1.0, 0.7, 0.2][stance]
		arm_stamina = maxf(0.0, arm_stamina - 0.028 * (weight / 3.5) * posture * (1.7 if holding_breath else 1.0) * delta)
	else:
		arm_stamina = minf(1.0, arm_stamina + 0.16 * delta)
	if holding_breath:
		breath = maxf(0.0, breath - 0.2 * delta)
		if breath <= 0.0:
			holding_breath = false
			exertion = minf(1.0, exertion + 0.35)
	else:
		breath = minf(1.0, breath + 0.22 * delta)
		breath_phase = fmod(breath_phase + TAU * lerpf(0.24, 0.75, exertion) * delta, TAU * 8.0)

	var stride: = 2.3 if sprinting else (1.45 if stance == Stance.STAND else 1.1)
	var previous: = int(floor(bob_phase * 2.0))
	bob_phase = fmod(bob_phase + speed_flat * delta / stride, 64.0)
	bob_weight = lerpf(bob_weight, clampf(speed_flat / 2.7, 0.0, 1.8), 1.0 - exp(-8.0 * delta))
	if speed_flat > 0.4 and int(floor(bob_phase * 2.0)) != previous:
		var loud: float = 1.0 if sprinting else [0.6, 0.3, 0.25][stance]
		footstep.emit(global_position.y, loud)
