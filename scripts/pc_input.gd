class_name PcInput
extends Node
# Keyboard and mouse for the computer version. It presses the same "buttons" the touch
# screen does, so the game has one set of actions. Every key here can be changed.

signal menu_pressed

# action, words for the menu, default ("K" + physical key code, or "M" + mouse button)
static var ACTIONS: Array = [
	["forward", "Move forward", "K%d" % KEY_W],
	["back", "Move back", "K%d" % KEY_S],
	["left", "Move left", "K%d" % KEY_A],
	["right", "Move right", "K%d" % KEY_D],
	["sprint", "Sprint", "K%d" % KEY_SHIFT],
	["autorun", "Auto run", "K%d" % KEY_CAPSLOCK],
	["jump", "Jump / stand up", "K%d" % KEY_SPACE],
	["crouch", "Crouch", "K%d" % KEY_C],
	["prone", "Prone (dive when sprinting)", "K%d" % KEY_Z],
	["lean_l", "Lean left", "K%d" % KEY_Q],
	["lean_r", "Lean right", "K%d" % KEY_E],
	["free_lean", "Free peek (hold, then A / D / W / S)", "K%d" % KEY_ALT],
	["fire", "Fire", "M%d" % MOUSE_BUTTON_LEFT],
	["ads", "Aim down sight", "M%d" % MOUSE_BUTTON_RIGHT],
	["point", "Point aim", "K%d" % KEY_X],
	["breath", "Hold breath", "K%d" % KEY_SHIFT],
	["look", "Free look (hold)", "M%d" % MOUSE_BUTTON_MIDDLE],
	["reload", "Reload", "K%d" % KEY_R],
	["check", "Check magazine", "K%d" % KEY_T],
	["inspect", "Inspect rifle", "K%d" % KEY_I],
	["mode", "Semi / auto", "K%d" % KEY_B],
	["light", "Flashlight on / off", "K%d" % KEY_F],
	["zoom", "Change scope zoom", "M%d" % MOUSE_BUTTON_WHEEL_UP],
	["reset", "Reset targets", "K%d" % KEY_BACKSPACE],
	]
# these two may share one key: one works while running, the other while aiming
const SHARED: Array = ["sprint", "breath"]
const MOVES: Array = ["forward", "back", "left", "right", "sprint", "free_lean"]

var touch: TouchInputController
var body: PlayerBody
var menu: GameMenu
var _down: Dictionary = { }     # action -> true while its key is held
var _driving: = false


static func default_binds() -> Dictionary:
	var out: = { }
	for entry in ACTIONS:
		out[entry[0]] = entry[2]
	return out


static func code_of(event: InputEvent) -> String:
	if event is InputEventKey:
		return "K%d" % (event.physical_keycode if event.physical_keycode != 0 else event.keycode)
	if event is InputEventMouseButton:
		return "M%d" % event.button_index
	return ""


static func name_of(code: String) -> String:
	if code == "":
		return "—"
	var number: = int(code.substr(1))
	if code.begins_with("M"):
		var names: = { MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse",
				MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
				MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5" }
		return names.get(number, "Mouse %d" % number)
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(number)
	var shown: = OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(number))
	return shown if shown != "" else OS.get_keycode_string(number)


func playing() -> bool:
	return touch.enabled and not touch.hud.editing


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and menu._waiting == "":
			menu_pressed.emit()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F11:
			Settings.put("fullscreen", not Settings.flag("fullscreen"))
			return
	if not playing():
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			touch.add_mouse(event.screen_relative)
		return
	var code: = code_of(event)
	if code == "" or (event is InputEventKey and event.echo):
		return
	for action in Settings.binds:
		if Settings.binds[action] == code:
			_set_action(action, event.pressed)
	get_viewport().set_input_as_handled()


func _set_action(action: String, down: bool) -> void:
	if down == _down.has(action):
		return
	if down:
		_down[action] = true
	else:
		_down.erase(action)
	if action in MOVES:
		return
	var id: = action
	if down:
		touch.keys_held[id] = true
		touch.pressed.emit(id)
	else:
		touch.keys_held.erase(id)
		touch.released.emit(id)


func held(action: String) -> bool:
	return _down.has(action)


func release_all() -> void:
	for action in _down.keys():
		_set_action(action, false)


func _process(delta: float) -> void:
	var now: = playing()
	var wanted: = Input.MOUSE_MODE_CAPTURED if now else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted
	if not now:
		release_all()
		if _driving:
			_driving = false
			touch.move = Vector2.ZERO
			touch.sprint = false
		return
	var side: = float(held("right")) - float(held("left"))
	var ahead: = float(held("forward")) - float(held("back"))
	if held("free_lean"):
		# free peek: choose how far to lean, and how high to hold the head
		if side != 0.0:
			body.set_lean(clampf(body.lean + side * delta * 1.5, -1.0, 1.0) if absf(body.lean + side * delta * 1.5) >= 0.07
					else side * 0.07)
		if ahead != 0.0 and body.stance != PlayerBody.Stance.PRONE:
			var low: float = -0.34 if body.stance == PlayerBody.Stance.STAND else -0.18
			var high: float = 0.0 if body.stance == PlayerBody.Stance.STAND else 0.34
			body.free_height = clampf(body.free_height + ahead * delta * 0.7, low, high)
		side = 0.0
		ahead = 0.0
	var move: = Vector2(side, ahead).limit_length(1.0)
	if move != Vector2.ZERO or _driving:
		touch.move = move
		touch.sprint = held("sprint") and ahead > 0.0
		_driving = move != Vector2.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()
