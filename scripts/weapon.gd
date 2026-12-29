class_name Weapon
extends Node


signal shot(shot_number: int, tracer: bool)
signal dry_fire
signal action_started(action: int)
signal cue(name: String)
signal mode_changed(automatic: bool)

enum Action { READY, RELOAD, CHECK, INSPECT, DRAW }

const CHECK_TIME: = 1.8
const INSPECT_TIME: = 3.2
const DRAW_TIME: = 0.65


const RELOAD_CUES: Array = [[0.14, "mag_out"], [0.6, "mag_in"]]
const EMPTY_CUES: Array = [[0.11, "mag_out"], [0.48, "mag_in"], [0.7, "bolt_back"], [0.8, "bolt_release"]]
const CHECK_CUES: Array = [[0.18, "mag_out"], [0.68, "mag_in"]]

var stats: Dictionary = { }
var magazine: = 30
var chambered: = true
var automatic: = true
var action: int = Action.READY
var action_time: = 0.0
var action_length: = 1.0
var empty_reload: = false
var burst: = 0
var since_shot: = 10.0

var _cooldown: = 0.0
var _latched: = false
var _queued: = false
var _cue_index: = 0
var _total: = 0


func equip(new_stats: Dictionary) -> void:
	stats = new_stats
	magazine = stats["mag"]
	chambered = true
	_total = 0
	burst = 0
	_latched = false
	_begin(Action.DRAW, DRAW_TIME)


func progress() -> float:
	return clampf(action_time / action_length, 0.0, 1.0)


func shot_interval() -> float:
	return 60.0 / float(stats["rpm"])


func bolt_locked_open() -> bool:
	return not chambered and magazine == 0


func rounds_loaded() -> int:
	return magazine + (1 if chambered else 0)



func magazine_estimate() -> String:
	var share: = float(magazine) / float(stats["mag"])
	if magazine == 0:
		return "Empty"
	if share > 0.93:
		return "Full"
	if share > 0.7:
		return "Almost full"
	if share > 0.4:
		return "About half"
	if share > 0.15:
		return "Less than half"
	return "Almost empty"


func toggle_mode() -> void:
	automatic = not automatic
	mode_changed.emit(automatic)


func reload() -> void:
	if action != Action.READY and action != Action.INSPECT:
		return
	if magazine >= int(stats["mag"]) and chambered:
		return
	empty_reload = not chambered
	_begin(Action.RELOAD, stats["reload_empty"] if empty_reload else stats["reload"])


func check_magazine() -> void:
	if action == Action.READY or action == Action.INSPECT:
		_begin(Action.CHECK, CHECK_TIME)


func inspect() -> void:
	if action == Action.READY:
		_begin(Action.INSPECT, INSPECT_TIME)



func cancel_inspect() -> void:
	if action == Action.INSPECT:
		action = Action.READY


func refill() -> void:
	magazine = stats["mag"]
	chambered = true
	action = Action.READY


func _begin(next: int, length: float) -> void:
	action = next
	action_time = 0.0
	action_length = length
	_cue_index = 0
	action_started.emit(next)



func update(delta: float, trigger_held: bool, trigger_pressed: bool, blocked: bool) -> void:
	since_shot += delta
	_cooldown = maxf(_cooldown - delta, - delta)
	if trigger_pressed:
		_queued = true
		_latched = false
		if action == Action.INSPECT or action == Action.CHECK:
			action = Action.READY
	if not trigger_held:
		_latched = false
	if action != Action.READY:
		_advance(delta)
	if since_shot > 0.24:
		burst = 0
	var wants: = (trigger_held or _queued) and not _latched
	if not wants or blocked or action != Action.READY:
		if not trigger_held:
			_queued = false
		return
	var guard: = 0
	while _cooldown <= 0.0 and guard < 3:
		guard += 1
		if not chambered:
			dry_fire.emit()
			_latched = true
			_queued = false
			return
		_fire()
		_queued = false
		if not automatic:
			_latched = true
			return
		if not trigger_held:
			return


func _fire() -> void:
	chambered = false
	if magazine > 0:
		magazine -= 1
		chambered = true
	_cooldown += shot_interval()
	since_shot = 0.0
	_total += 1
	shot.emit(burst, _total % 3 == 1)
	burst += 1


func _advance(delta: float) -> void:
	action_time += delta
	var cues: Array = []
	if action == Action.RELOAD:
		cues = EMPTY_CUES if empty_reload else RELOAD_CUES
	elif action == Action.CHECK:
		cues = CHECK_CUES
	while _cue_index < cues.size() and progress() >= cues[_cue_index][0]:
		cue.emit(cues[_cue_index][1])
		_cue_index += 1
	if action_time < action_length:
		return
	if action == Action.RELOAD:
		magazine = stats["mag"]
		if not chambered:
			chambered = true
			magazine -= 1
	var finished: = action
	action = Action.READY
	if finished == Action.CHECK:
		cue.emit("check_done")
