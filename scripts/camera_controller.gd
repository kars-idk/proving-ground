class_name CameraController
extends Node3D



var camera: Camera3D
var yaw: = 0.0
var pitch: = 0.0
var fov: = 62.0

var turn_rate: = Vector2.ZERO


var _rise: = Vector2.ZERO
var _rise_goal: = Vector2.ZERO
var _rise_mid: = Vector2.ZERO
var _thump: = 0.0
var _thump_v: = 0.0
var _drift: = Vector2.ZERO
var _drift_goal: = Vector2.ZERO

var _punch: = Vector3.ZERO
var _wander: = Vector2.ZERO
var _wander_goal: = Vector2.ZERO
var _wander_time: = 0.0
var _wander_rng: = RandomNumberGenerator.new()
var _punch_velocity: = Vector3.ZERO
var _since_shot: = 10.0
var _fov_pulse: = 0.0
var _shot_interval: = 0.08
var _last_aim: = Vector2.ZERO

# free look: the head turns, the rifle stays where it was pointing
var free: = Vector2.ZERO
var free_held: = false
var shake_scale: = 1.0   # the camera shake setting, less through a scope
var gun_basis: = Basis.IDENTITY
# thumb and gyro movement since this burst began, (pitch, yaw)
var _net: = Vector2.ZERO
var _settled: = true


func _ready() -> void:
	camera = Camera3D.new()
	camera.near = 0.025
	camera.far = 900.0
	camera.fov = fov
	add_child(camera)




func add_look(delta_yaw: float, delta_pitch: float) -> void:
	if free_held:
		free.x = clampf(free.x + delta_yaw, -1.9, 1.9)
		free.y = clampf(free.y + delta_pitch, -1.05, 1.05)
		return
	if not _settled:
		_net += Vector2(delta_pitch, delta_yaw)
	yaw = wrapf(yaw + delta_yaw, - PI, PI)
	pitch = clampf(pitch + delta_pitch, -1.45, 1.45)


# When the trigger is let go: whatever the player pulled down against the climb is
# handed back, so the aim lands where the burst started and never below or above it.
func _settle() -> void:
	_settled = true
	var give: = Vector2(clampf(- _net.x, 0.0, maxf(_rise_goal.x, 0.0)),
			clampf(- _net.y, minf(_rise_goal.y, 0.0), maxf(_rise_goal.y, 0.0)))
	pitch = clampf(pitch + give.x, -1.45, 1.45)
	yaw = wrapf(yaw + give.y, - PI, PI)
	_rise_goal -= give
	_rise_mid -= give
	_rise -= give
	_net = Vector2.ZERO



func add_recoil(climb: float, side: float, recover_fraction: float, punch: Vector3, interval: float) -> void:
	if _settled:
		_net = Vector2.ZERO
		_settled = false
	_since_shot = 0.0
	_shot_interval = interval
	_rise_goal += Vector2(climb, side) * recover_fraction
	_drift_goal += Vector2(climb, side) * (1.0 - recover_fraction)
	_punch_velocity += punch
	_fov_pulse = minf(_fov_pulse + absf(punch.x) * 1.7, 1.4)


func clear_recoil() -> void:
	_rise = Vector2.ZERO
	_rise_goal = Vector2.ZERO
	_rise_mid = Vector2.ZERO
	_drift = Vector2.ZERO
	_drift_goal = Vector2.ZERO
	_punch = Vector3.ZERO
	_punch_velocity = Vector3.ZERO
	_net = Vector2.ZERO
	_settled = true
	free = Vector2.ZERO


# the concussion of a shot: the view jumps in a touch and springs back
func shot_punch(strength: float) -> void:
	_thump_v += 22.0 * strength


func update(delta: float, body: PlayerBody, bob_scale: float, target_fov: float) -> void:
	var step_: = minf(delta, 1.0 / 30.0) / 3.0
	for i in 3:
		_thump_v += (- _thump * 520.0 - _thump_v * 32.0) * step_
		_thump += _thump_v * step_
	_since_shot += delta
	# two soft steps instead of one hard one, so the climb flows from shot to shot
	var kick: = 1.0 - exp(-28.0 * delta)
	_rise_mid = _rise_mid.lerp(_rise_goal, 1.0 - exp(-30.0 * delta))
	_rise = _rise.lerp(_rise_mid, 1.0 - exp(-22.0 * delta))
	_drift = _drift.lerp(_drift_goal, kick)
	if _since_shot > _shot_interval + 0.07:
		if not _settled:
			_settle()
		_rise_goal = _rise_goal.lerp(Vector2.ZERO, 1.0 - exp(-6.5 * delta))
		if _drift.distance_to(_drift_goal) < 0.0004:
			pitch = clampf(pitch + _drift.x, -1.45, 1.45)
			yaw = wrapf(yaw + _drift.y, - PI, PI)
			_drift = Vector2.ZERO
			_drift_goal = Vector2.ZERO
	var h: = minf(delta, 1.0 / 30.0)
	for i in 3:
		var sub: = h / 3.0
		_punch_velocity += (- _punch * 900.0 - _punch_velocity * 34.0) * sub
		_punch += _punch_velocity * sub

	# while the gun is going off the head is never still: it drifts a little at random
	var firing: = _since_shot < _shot_interval + 0.1
	_wander_time -= delta
	if _wander_time <= 0.0:
		_wander_time = _wander_rng.randf_range(0.12, 0.3)
		_wander_goal = Vector2(_wander_rng.randf_range(-0.0028, 0.0045), _wander_rng.randf_range(-0.0075, 0.0075)) if firing else Vector2.ZERO
	_wander = _wander.lerp(_wander_goal if firing else Vector2.ZERO, 1.0 - exp(-7.0 * delta))

	var view: = aim_angles()
	turn_rate = Vector2(wrapf(view.y - _last_aim.y, - PI, PI), view.x - _last_aim.x) / maxf(delta, 0.001)
	_last_aim = view

	var lean: = body.lean_amount
	var cycle: = body.bob_phase * TAU
	var bob: = Vector3(sin(cycle) * 0.016, - absf(cos(cycle)) * 0.028 + 0.012, 0.0) * body.bob_weight * bob_scale
	var breathing: = sin(body.breath_phase) * 0.0025 * (1.0 + body.exertion * 2.0)
	var side: float = PlayerBody.LEAN_OFFSET[body.stance] * lean * body.max_lean_offset
	# the whole upper body swings over from the hips, so the head also comes down a bit
	var drop: float = PlayerBody.LEAN_ARM[body.stance] * (1.0 - cos(PlayerBody.LEAN_ANGLE * absf(lean)))
	position = Basis(Vector3.UP, yaw) * Vector3(side + bob.x, 0.0, 0.0) + Vector3(0.0, body.eye_height + bob.y + breathing + body.land_dip - drop, 0.0)

	rotation = Vector3(0.0, yaw, 0.0)
	var aimed: = Vector3(view.x + _punch.x + _wander.x * shake_scale, view.y - yaw + _punch.y + _wander.y * shake_scale,
			- PlayerBody.LEAN_ROLL * lean * lerpf(0.55, 1.0, body.max_lean_offset) + _punch.z + sin(cycle) * 0.004 * body.bob_weight * bob_scale + body.shift * 0.035)
	aimed.x -= body.shift * 0.05 + body.dive_amount * 0.12
	if not free_held:
		free = free.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))
		if free.length() < 0.001:
			free = Vector2.ZERO
	camera.rotation = Vector3(clampf(aimed.x + free.y, -1.5, 1.5), aimed.y + free.x, aimed.z)
	gun_basis = camera.basis.inverse() * Basis.from_euler(aimed)
	fov = lerpf(fov, target_fov, 1.0 - exp(-22.0 * delta))
	_fov_pulse *= exp(-17.0 * delta)
	camera.fov = (fov - _fov_pulse) - _thump



func aim_angles() -> Vector2:
	return Vector2(clampf(pitch + _rise.x + _drift.x, -1.5, 1.5), yaw + _rise.y + _drift.y)
