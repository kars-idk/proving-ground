class_name TouchInputController
extends Node



signal pressed(id: String)
signal released(id: String)
signal slid(id: String, travel: Vector2)

const STICK_RADIUS: = 130.0
const SPRINT_PUSH: = 1.15         # how far past the ring the thumb goes to sprint
const SPRINT_ARC: = PI / 3.0      # either side of straight up: 120 degrees in all
const LOOK_WHILE_HELD: Array = ["breath", "look"]
const FIRE_BUTTONS: Array = ["fire", "fire_left"]
const SLIDERS: Array = ["lean_l", "lean_r"]

var hud: Hud
var enabled: = true
var move: = Vector2.ZERO
var sprint: = false

var keys_held: Dictionary = { }   # actions held down on the keyboard or mouse
var _look: = Vector2.ZERO
var _mouse: = Vector2.ZERO
var _touches: Dictionary = { }
var _held: Dictionary = { }
var _stick_origin: = Vector2.ZERO



func take_look() -> Vector2:
	var out: = _look
	_look = Vector2.ZERO
	return out


func add_mouse(travel: Vector2) -> void:
	_mouse += travel


func take_mouse() -> Vector2:
	var out: = _mouse
	_mouse = Vector2.ZERO
	return out


func is_held(id: String) -> bool:
	return _held.get(id, 0) > 0 or keys_held.has(id)


func release_all() -> void:
	for index in _touches.keys():
		_up(index)
	_look = Vector2.ZERO
	_mouse = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()


func _down(index: int, at: Vector2) -> void:
	_up(index)
	var id: = "" if Settings.pc else hud.button_at(at)
	var screen: = hud.size
	if hud.editing:
		if id == "":
			return
		var grab: = Vector2.ZERO
		if not id.begins_with("edit_"):
			hud.selected = id
			grab = hud.centre_of(id) - at
		_touches[index] = { "role": "edit", "id": id, "grab": grab }
		pressed.emit(id)
	elif id != "":
		_touches[index] = { "role": "button", "id": id, "start": at }
		_held[id] = _held.get(id, 0) + 1
		pressed.emit(id)
	elif at.x < screen.x * 0.4 and at.y > screen.y * 0.4 and not _has_role("move"):
		_touches[index] = { "role": "move", "id": "" }
		_stick_origin = at
		hud.stick_origin = at
		hud.stick_active = true
	else:
		_touches[index] = { "role": "look", "id": "" }


func _drag(index: int, at: Vector2, relative: Vector2) -> void:
	if not _touches.has(index):
		return
	var touch: Dictionary = _touches[index]
	match touch["role"]:
		"look":
			_look += relative
		"button":
			var button: String = touch["id"]
			if button in SLIDERS:
				slid.emit(button, at - touch["start"])
			elif button in LOOK_WHILE_HELD or (button == "ads" and Settings.flag("ads_look")) \
					or (button in FIRE_BUTTONS and Settings.flag("fire_look")):
				_look += relative
		"move":
			var offset: = at - _stick_origin
			var raw: = Vector2(offset.x, - offset.y) / STICK_RADIUS
			var strength: = clampf((raw.length() - 0.12) / 0.88, 0.0, 1.0)
			move = raw.normalized() * strength if strength > 0.0 else Vector2.ZERO
			sprint = raw.length() > SPRINT_PUSH and absf(raw.angle_to(Vector2(0, 1))) <= SPRINT_ARC
			hud.stick_vector = move
		"edit":
			if not str(touch["id"]).begins_with("edit_"):
				hud.drag_button(touch["id"], at + touch["grab"])


func _up(index: int) -> void:
	if not _touches.has(index):
		return
	var touch: Dictionary = _touches[index]
	_touches.erase(index)
	match touch["role"]:
		"move":
			move = Vector2.ZERO
			sprint = false
			hud.stick_active = false
			hud.stick_vector = Vector2.ZERO
		"button":
			var id: String = touch["id"]
			_held[id] = maxi(0, _held.get(id, 0) - 1)
			if _held[id] == 0:
				released.emit(id)


func _has_role(role: String) -> bool:
	for touch in _touches.values():
		if touch["role"] == role:
			return true
	return false
