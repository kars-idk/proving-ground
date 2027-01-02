class_name RecoilMotion
extends RefCounted

# Each rifle has its own repeatable spray: a fast rise that levels off, then a
# side to side path. `angle` turns the gun (the red dot follows), `offset` slides it.

const STEP := 1.0 / 240.0

# amp, amp2: side to side width in degrees (negative starts to the right)
# w, w2: how fast the path swings, per shot
# peak, settle: how hard and how long it climbs. hold: the slow creep afterwards
const PATTERNS := {
	"HK416": {"amp": 0.70, "w": 0.27, "amp2": 0.14, "w2": 0.83, "settle": 7.0, "hold": 0.015, "peak": 1.05},
	"VK-4 Kestrel": {"amp": -0.62, "w": 0.34, "amp2": 0.12, "w2": 0.95, "settle": 6.0, "hold": 0.015, "peak": 1.1},
	"VK-10 Shrike": {"amp": 0.85, "w": 0.46, "amp2": -0.20, "w2": 1.25, "settle": 5.5, "hold": 0.03, "peak": 1.15},
	"VK-8 Osprey": {"amp": -1.05, "w": 0.21, "amp2": 0.22, "w2": 0.60, "settle": 8.0, "hold": 0.015, "peak": 0.95},
}

var angle := Vector3.ZERO
var offset := Vector3.ZERO

# how hard the rifle is leaning into the shoulder while the trigger is held, 0..1
var _hold := 0.0
var _wander := 0.0
var _drift := 0.0
var _interval := 0.09

var _turn := Vector3.ZERO
var _turn_v := Vector3.ZERO
var _turn_goal := Vector3.ZERO
var _push := Vector3.ZERO
var _push_v := Vector3.ZERO
var _push_goal := Vector3.ZERO
var _shot := 0
var _since := 10.0
var _rng := RandomNumberGenerator.new()
var _later: Array = []          # [seconds left, turn kick, push kick]
var _fight := Vector2.ZERO      # where the shooter's correction has drifted to
var _fight_goal := Vector2.ZERO
var _fight_time := 0.0


static func _pattern(gun: String) -> Dictionary:
	return PATTERNS.get(gun, PATTERNS["HK416"])


# Where the spray has wandered to, in degrees, after `n` shots.
static func path(gun: String, n: int) -> float:
	var p: Dictionary = _pattern(gun)
	var amp: float = p["amp"]
	var w: float = p["w"]
	var amp2: float = p["amp2"]
	var w2: float = p["w2"]
	var ramp: float = minf(n / 6.0, 1.0)
	return (amp * sin(n * w) + amp2 * sin(n * w2)) * ramp


# How hard shot `n` climbs, as a share of the rifle's climb figure: the first five
# rounds kick the muzzle up, the next three let it drop back a little while the
# shooter catches it, and from then on it holds with only a slow creep.
const KICK := [1.12, 1.04, 0.92, 0.76, 0.56]
const CATCH := [-0.26, -0.24, -0.14]


static func climb_at(gun: String, n: int) -> float:
	var p: Dictionary = _pattern(gun)
	var hold: float = p["hold"]
	var peak: float = p["peak"]
	if n < KICK.size():
		return peak * KICK[n]
	if n < KICK.size() + CATCH.size():
		return peak * CATCH[n - KICK.size()]
	return hold + peak * 0.11


func shot(flip: float, side: float, back: float, interval: float, gun: String) -> void:
	_shot = 0 if _since > interval + 0.15 else _shot + 1
	_since = 0.0
	var p: Dictionary = _pattern(gun)
	var amp: float = p["amp"]
	var w: float = p["w"]
	var lean: float = clampf((path(gun, _shot + 1) - path(gun, _shot)) / absf(amp * w), -1.0, 1.0)
	var even: float = 1.0 if _shot % 2 == 0 else -1.0
	var first: float = 1.3 if _shot == 0 else 1.0
	_interval = interval
	_wander = clampf(path(gun, _shot) / maxf(absf(amp), 0.01), -1.0, 1.0)

	# the dot jumps hard for the first three rounds and then only trembles
	var jump: float = 1.0 if _shot < 3 else 0.8
	# no two rounds push the same: now and then one bites harder
	var bite: float = _rng.randf_range(0.8, 1.22) * (1.25 if _rng.randf() < 0.1 else 1.0)
	_turn_goal.x = flip * (0.4 + 0.55 * exp(- _shot / 5.0)) * jump * bite
	# the dot never repeats itself exactly: a little of each shot goes its own way
	_turn_goal.y = flip * 0.45 * lean * side + flip * _rng.randf_range(-0.16, 0.16)
	_turn_goal.z = flip * 0.22 * even

	_push_goal.z = minf(_push_goal.z * 0.35 + back * 0.85 * first, back * 1.15)
	_push_goal.x = 0.0009 * lean
	_push_goal.y = -0.0011 * _rng.randf_range(0.7, 1.3)
	# the rifle's own beat after the shot: the bolt carrier hits the back of the
	# buffer, then slams home and dips the muzzle
	_later.append([0.028, Vector3(flip * 5.0, flip * _rng.randf_range(-3.0, 3.0), 0.0), Vector3(0.0, 0.0, back * 22.0)])
	_later.append([minf(0.062, interval * 0.75), Vector3(-flip * 4.0, 0.0, flip * _rng.randf_range(-3.0, 3.0)), Vector3(0.0, -0.05, -back * 14.0)])


# 0..1, how far the rifle has settled into a run of automatic fire
func hold() -> float:
	return _hold


# how many rounds into the burst the last shot was, 0 for the first
func burst() -> int:
	return _shot


func update(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.00001:
		var h: float = minf(left, STEP)
		left -= h
		_since += h
		for i in range(_later.size() - 1, -1, -1):
			_later[i][0] -= h
			if _later[i][0] <= 0.0:
				_turn_v += _later[i][1]
				_push_v += _later[i][2]
				_later.remove_at(i)
		# the shooter keeps correcting and never gets it quite right
		_fight_time -= h
		if _fight_time <= 0.0:
			_fight_time = _rng.randf_range(0.09, 0.22)
			_fight_goal = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		_fight = _fight.lerp(_fight_goal, 1.0 - exp(-11.0 * h))
		# each shot is its own sharp beat
		_turn_goal *= exp(-9.0 * h)
		_push_goal *= exp(-12.0 * h)
		_turn_v += ((_turn_goal - _turn) * 46.0 * 46.0 - _turn_v * 2.0 * 0.8 * 46.0) * h
		_turn += _turn_v * h
		_push_v += ((_push_goal - _push) * 68.0 * 68.0 - _push_v * 2.0 * 0.78 * 68.0) * h
		_push += _push_v * h
		var firing: bool = _since < _interval + 0.06
		_hold += ((1.0 if firing else 0.0) - _hold) * (1.0 - exp(- (7.0 if firing else 9.0) * h))
		_drift += ((_wander if firing else 0.0) - _drift) * (1.0 - exp(-6.0 * h))
	angle = _turn + Vector3(_fight.x * 0.07, _fight.y * 0.09, _fight.x * _fight.y * 0.05) * _hold
	# while firing the rifle sits a little lower and further back, and wanders sideways
	offset = _push + Vector3(_drift * 0.0022 + _fight.y * 0.0019 * _hold, -0.0032 * _hold + _fight.x * 0.0014 * _hold, 0.006 * _hold)
