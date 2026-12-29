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


# How hard shot `n` climbs, as a share of the rifle's climb figure.
static func climb_at(gun: String, n: int) -> float:
	var p: Dictionary = _pattern(gun)
	var settle: float = p["settle"]
	var hold: float = p["hold"]
	var peak: float = p["peak"]
	return hold + peak * exp(- n / settle)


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

	_turn_goal.x = flip * (0.4 + 0.55 * exp(- _shot / 5.0)) * _rng.randf_range(0.93, 1.07)
	_turn_goal.y = flip * 0.45 * lean * side
	_turn_goal.z = flip * 0.22 * even

	_push_goal.z = minf(_push_goal.z * 0.35 + back * 0.85 * first, back * 1.15)
	_push_goal.x = 0.0009 * lean
	_push_goal.y = -0.0011 * _rng.randf_range(0.7, 1.3)


func update(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.00001:
		var h: float = minf(left, STEP)
		left -= h
		_since += h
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
	angle = _turn
	# while firing the rifle sits a little lower and further back, and wanders sideways
	offset = _push + Vector3(_drift * 0.0022, -0.0032 * _hold, 0.006 * _hold)
