class_name Hud
extends Control




const BUTTONS: Dictionary = {
	"fire": ["br", Vector2(-250, -330), 105.0, false],
	"fire_left": ["bl", Vector2(140, -760), 72.0, false],
	"ads": ["br", Vector2(-140, -590), 72.0, false],
	"jump": ["br", Vector2(-80, -440), 52.0, false],
	"reload": ["br", Vector2(-130, -150), 62.0, false],
	"crouch": ["br", Vector2(-430, -110), 58.0, false],
	"prone": ["br", Vector2(-290, -100), 58.0, false],
	"breath": ["br", Vector2(-420, -560), 62.0, false],
	"zoom": ["br", Vector2(-300, -740), 52.0, false],
	"point": ["br", Vector2(-280, -500), 50.0, false],
	"autorun": ["bl", Vector2(440, -370), 46.0, false],
	"light": ["tr", Vector2(-350, 70), 46.0, false],
	"lean_l": ["bl", Vector2(110, -540), 58.0, false],
	"lean_r": ["bl", Vector2(260, -540), 58.0, false],
	"look": ["br", Vector2(-500, -330), 56.0, false],
	"check": ["bc", Vector2(-260, -70), 48.0, true],
	"inspect": ["bc", Vector2(-90, -70), 48.0, true],
	"mode": ["bc", Vector2(260, -70), 48.0, true],
	"menu": ["tr", Vector2(-90, 70), 46.0, false],
	"reset": ["tr", Vector2(-220, 70), 46.0, false],
	}
const EDIT_BUTTONS: Dictionary = {
	"edit_minus": Vector2(-330, 90), "edit_plus": Vector2(-150, 90), "edit_reset": Vector2(60, 90), "edit_done": Vector2(280, 90),
	}
const EDIT_LABELS: Dictionary = { "edit_minus": "SMALLER", "edit_plus": "BIGGER", "edit_reset": "RESET", "edit_done": "DONE" }
const INK: = Color(1, 1, 1, 0.82)
const FILL: = Color(0.05, 0.06, 0.07, 0.34)
const ACTIVE: = Color(0.95, 0.7, 0.25, 0.55)

var editing: = false
var selected: = ""
var status: Dictionary = { }
var stick_active: = false
var stick_origin: = Vector2.ZERO
var stick_vector: = Vector2.ZERO

var _places: Dictionary = { }
var _message: = ""
var _message_time: = 0.0
var _hit_time: = 0.0
var _hit_kill: = false
var _hits: Array = []
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	resized.connect(arrange)
	arrange()


func _anchor(key: String) -> Vector2:
	match key:
		"br":
			return size
		"bl":
			return Vector2(0, size.y)
		"bc":
			return Vector2(size.x * 0.5, size.y)
		"tr":
			return Vector2(size.x, 0)
		_:
			return Vector2(size.x * 0.5, 0)


func arrange() -> void:
	_places.clear()
	for id in BUTTONS:
		var spec: Array = BUTTONS[id]
		var offset: Vector2 = spec[1]
		var radius: float = spec[2]
		if Settings.hud_layout.has(id):
			var custom: Vector3 = Settings.hud_layout[id]
			offset = Vector2(custom.x, custom.y)
			radius = custom.z
		var centre: = _anchor(spec[0]) + offset
		centre = centre.clamp(Vector2(radius, radius) * 0.6, size - Vector2(radius, radius) * 0.6)
		_places[id] = [centre, radius, spec[3]]
	queue_redraw()


func shown(id: String) -> bool:
	if editing:
		return true
	match id:
		"breath":
			return status.get("aiming", false)
		"zoom":
			return status.get("zoomable", false)
	return true


func centre_of(id: String) -> Vector2:
	if EDIT_BUTTONS.has(id):
		return Vector2(size.x * 0.5, 0) + EDIT_BUTTONS[id]
	return _places[id][0]


func _contains(point: Vector2, centre: Vector2, radius: float, pill: bool) -> bool:
	if pill:
		return absf(point.x - centre.x) <= radius * 1.55 and absf(point.y - centre.y) <= radius * 0.95
	return point.distance_to(centre) <= radius * 1.06


func button_at(point: Vector2) -> String:
	if editing:
		for id in EDIT_BUTTONS:
			if _contains(point, centre_of(id), 52.0, true):
				return id
	var best: = ""
	var nearest: = INF
	for id in _places:
		if not shown(id):
			continue
		var place: Array = _places[id]
		var distance: = point.distance_to(place[0]) / float(place[1])
		if _contains(point, place[0], place[1], place[2]) and distance < nearest:
			nearest = distance
			best = id
	return best




func drag_button(id: String, centre: Vector2) -> void:
	if not _places.has(id):
		return
	centre = centre.clamp(Vector2(30, 30), size - Vector2(30, 30))
	_store(id, centre, _places[id][1])


func resize_selected(amount: float) -> void:
	if _places.has(selected):
		_store(selected, _places[selected][0], clampf(_places[selected][1] + amount, 34.0, 170.0))


func reset_layout() -> void:
	Settings.hud_layout.clear()
	Settings.mark_dirty()
	arrange()


func _store(id: String, centre: Vector2, radius: float) -> void:
	var offset: = centre - _anchor(BUTTONS[id][0])
	Settings.hud_layout[id] = Vector3(offset.x, offset.y, radius)
	Settings.mark_dirty()
	arrange()




func say(text: String, seconds: = 2.2) -> void:
	_message = text
	_message_time = seconds


func hit_marker(result: Dictionary, distance: float, show_cross: bool) -> void:
	var text: = str(result["zone"])
	if float(result["damage"]) > 0.0:
		text += "  %d" % roundi(result["damage"])
	if result["killed"]:
		text += "  DOWN"
	text += "  ·  %d m" % roundi(distance)
	_hits.append([text, 2.4, Color(1.0, 0.45, 0.35) if result["killed"] else INK])
	if _hits.size() > 5:
		_hits.pop_front()
	if show_cross:
		_hit_time = 0.16
		_hit_kill = result["killed"]


func clear_hits() -> void:
	_hits.clear()


func tick(delta: float) -> void:
	_message_time -= delta
	_hit_time -= delta
	for entry in _hits:
		entry[1] -= delta
	while not _hits.is_empty() and _hits[0][1] <= 0.0:
		_hits.pop_front()
	queue_redraw()




func _text(at: Vector2, text: String, font_size: int, colour: Color, align: = HORIZONTAL_ALIGNMENT_CENTER, width: = 360.0) -> void:
	var origin: = at
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		origin.x -= width * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		origin.x -= width
	origin.y += font_size * 0.36
	draw_string_outline(_font, origin, text, align, width, font_size, 6, Color(0, 0, 0, 0.55 * colour.a))
	draw_string(_font, origin, text, align, width, font_size, colour)


func _pill(centre: Vector2, radius: float, lit: bool, label: String) -> void:
	var box: = Rect2(centre - Vector2(radius * 1.5, radius * 0.72), Vector2(radius * 3.0, radius * 1.44))
	var style: = StyleBoxFlat.new()
	style.bg_color = ACTIVE if lit else FILL
	style.border_color = Color(1, 1, 1, 0.45)
	style.set_border_width_all(2)
	style.set_corner_radius_all(int(radius * 0.72))
	draw_style_box(style, box)
	_text(centre, label, int(radius * 0.5), INK)


func _circle(centre: Vector2, radius: float, lit: bool) -> void:
	draw_circle(centre, radius, ACTIVE if lit else FILL)
	draw_arc(centre, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.45), 2.5, true)


func _icon(id: String, c: Vector2, r: float) -> void:
	var w: = maxf(3.0, r * 0.07)
	match id:
		"fire", "fire_left":

			var h: = r * 0.52
			var half: = r * 0.16
			draw_colored_polygon(PackedVector2Array([c + Vector2(- half, - h * 0.3), c + Vector2(- half * 0.55, - h * 0.82),
					c + Vector2(0, - h), c + Vector2(half * 0.55, - h * 0.82), c + Vector2(half, - h * 0.3)]), INK)
			draw_rect(Rect2(c + Vector2(- half, - h * 0.22), Vector2(half * 2, h * 1.08)), INK)
			draw_rect(Rect2(c + Vector2(- half * 1.2, h * 0.9), Vector2(half * 2.4, h * 0.14)), INK)
		"ads":
			draw_arc(c, r * 0.46, 0.0, TAU, 40, INK, w, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * r * 0.24, c + d * r * 0.66, INK, w, true)
			draw_circle(c, w * 0.8, Color(1.0, 0.3, 0.2))
		"reload":
			draw_arc(c, r * 0.42, -1.1, 4.2, 30, INK, w * 1.3, true)
			var tip: = c + Vector2(cos(-1.1), sin(-1.1)) * r * 0.42
			draw_colored_polygon(PackedVector2Array([tip + Vector2(- r * 0.2, - r * 0.08), tip + Vector2(r * 0.16, - r * 0.14), tip + Vector2(r * 0.05, r * 0.22)]), INK)
		"jump":
			_chevron(c + Vector2(0, - r * 0.12), r * 0.36, -1.0, w)
			_chevron(c + Vector2(0, r * 0.22), r * 0.36, -1.0, w)
		"crouch":
			_chevron(c + Vector2(0, - r * 0.18), r * 0.32, 1.0, w)
			_text(c + Vector2(0, r * 0.45), "CROUCH", int(r * 0.3), INK)
		"prone":
			draw_line(c + Vector2(- r * 0.5, 0), c + Vector2(r * 0.3, 0), INK, w * 1.6, true)
			draw_circle(c + Vector2(r * 0.48, - r * 0.08), w * 1.5, INK)
			_text(c + Vector2(0, r * 0.45), "PRONE", int(r * 0.3), INK)
		"breath":
			_text(c + Vector2(0, - r * 0.14), "HOLD", int(r * 0.34), INK)
			_text(c + Vector2(0, r * 0.24), "BREATH", int(r * 0.3), INK)
		"zoom":
			_text(c, str(status.get("zoom", "6x")), int(r * 0.66), INK)
		"lean_l", "lean_r":
			var side: = -1.0 if id == "lean_l" else 1.0
			draw_line(c + Vector2(- side * r * 0.18, r * 0.42), c + Vector2(side * r * 0.14, - r * 0.2), INK, w * 1.5, true)
			draw_circle(c + Vector2(side * r * 0.26, - r * 0.4), w * 1.7, INK)
			draw_line(c + Vector2(side * r * 0.52, - r * 0.14), c + Vector2(side * r * 0.66, r * 0.06), INK, w, true)
			draw_line(c + Vector2(side * r * 0.66, r * 0.06), c + Vector2(side * r * 0.42, r * 0.12), INK, w, true)
		"look":
			var lid: = PackedVector2Array()
			for i in 25:
				var a: = TAU * i / 24.0
				lid.append(c + Vector2(cos(a) * r * 0.56, sin(a) * r * 0.3 - r * 0.1))
			draw_polyline(lid, INK, w, true)
			draw_circle(c + Vector2(0, - r * 0.1), r * 0.13, INK)
			_text(c + Vector2(0, r * 0.47), "FREE LOOK", int(r * 0.22), INK)
		"point":
			_text(c + Vector2(0, - r * 0.16), "POINT", int(r * 0.36), INK)
			_text(c + Vector2(0, r * 0.26), "AIM", int(r * 0.32), INK)
		"light":
			var head: = PackedVector2Array([c + Vector2(- r * 0.04, - r * 0.34), c + Vector2(r * 0.2, - r * 0.4), c + Vector2(r * 0.2, r * 0.12), c + Vector2(- r * 0.04, r * 0.06)])
			draw_colored_polygon(head, INK)
			draw_rect(Rect2(c + Vector2(- r * 0.5, - r * 0.26), Vector2(r * 0.46, r * 0.24)), INK)
			for k in [-1.0, 0.0, 1.0]:
				draw_line(c + Vector2(r * 0.3, - r * 0.14 + k * r * 0.16), c + Vector2(r * 0.56, - r * 0.14 + k * r * 0.3), INK, w, true)
			_text(c + Vector2(0, r * 0.47), "LIGHT", int(r * 0.28), INK)
		"autorun":
			_chevron(c + Vector2(0, - r * 0.34), r * 0.3, -1.0, w)
			_chevron(c + Vector2(0, - r * 0.04), r * 0.3, -1.0, w)
			_text(c + Vector2(0, r * 0.45), "AUTO", int(r * 0.3), INK)
		"menu":
			for k in [-1.0, 0.0, 1.0]:
				draw_line(c + Vector2(- r * 0.42, k * r * 0.3), c + Vector2(r * 0.42, k * r * 0.3), INK, w, true)
		"reset":
			draw_arc(c, r * 0.36, 0.5, 5.6, 26, INK, w, true)
			draw_circle(c, w * 1.2, INK)


func _chevron(c: Vector2, half: float, direction: float, w: float) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(- half, - half * 0.45 * direction), c + Vector2(0, half * 0.45 * direction),
			c + Vector2(half, - half * 0.45 * direction)]), INK, w, true)


func _lit(id: String) -> bool:
	match id:
		"ads":
			return status.get("aiming", false)
		"crouch":
			return status.get("stance", 0) == PlayerBody.Stance.CROUCH
		"prone":
			return status.get("stance", 0) == PlayerBody.Stance.PRONE
		"lean_l":
			return status.get("lean", 0) < 0
		"lean_r":
			return status.get("lean", 0) > 0
		"breath":
			return status.get("holding", false)
		"fire", "fire_left":
			return status.get("firing", false)
		"look":
			return status.get("looking", false)
		"point":
			return status.get("point", false)
		"autorun":
			return status.get("autorun", false)
		"light":
			return status.get("light", false)
	return false


func _draw() -> void:
	# on a computer there are no buttons to draw, only what the player needs to know
	if Settings.pc:
		_draw_readouts()
		_draw_lean()
		var flags: Array = []
		for item in [["aiming", "AIMING"], ["point", "POINT AIM"], ["autorun", "AUTO RUN"]]:
			if status.get(item[0], false) and item[0] != "aiming":
				flags.append(item[1])
		flags.append(str(status.get("mode", "AUTO")))
		flags.append(["STANDING", "CROUCHED", "PRONE"][int(status.get("stance", 0))])
		_text(Vector2(size.x - 36, size.y - 40), "  ·  ".join(PackedStringArray(flags)), 24, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 900.0)
		var loading: float = status.get("reload", -1.0)
		if loading >= 0.0:
			draw_arc(size * 0.5, 34.0, - PI / 2.0, - PI / 2.0 + TAU * loading, 48, Color(1.0, 0.78, 0.35), 5.0, true)
		return
	for id in _places:
		if not shown(id):
			continue
		var place: Array = _places[id]
		var centre: Vector2 = place[0]
		var radius: float = place[1]
		if place[2]:
			var label: String = { "check": "CHECK MAG", "inspect": "INSPECT", "mode": str(status.get("mode", "AUTO")) } [id]
			_pill(centre, radius, false, label)
		else:
			_circle(centre, radius, _lit(id))
			_icon(id, centre, radius)
		if editing and id == selected:
			draw_arc(centre, radius * 1.25, 0.0, TAU, 48, Color(0.3, 0.9, 1.0), 5.0, true)
	if editing:
		_text(Vector2(size.x * 0.5, 190), "Drag a button to move it. Tap one, then make it bigger or smaller.", 30, INK, HORIZONTAL_ALIGNMENT_CENTER, 1200.0)
		for id in EDIT_BUTTONS:
			_pill(centre_of(id), 50.0, id == "edit_done", EDIT_LABELS[id])
		return
	_draw_stick()
	_draw_readouts()
	_draw_lean()


func _draw_stick() -> void:
	var origin: = stick_origin if stick_active else Vector2(260, size.y - 250)
	var alpha: = 0.55 if stick_active else 0.22
	var sprinting: bool = status.get("sprinting", false)
	draw_arc(origin, 130.0, 0.0, TAU, 56, Color(1, 1, 1, alpha), 3.0, true)
	var knob: = origin + Vector2(stick_vector.x, - stick_vector.y) * 100.0
	draw_circle(knob, 48.0, ACTIVE if sprinting else Color(1, 1, 1, alpha * 0.55))
	# the sprint zone: a 120 degree arc above the stick
	var lit: = ACTIVE if sprinting else Color(1, 1, 1, 0.45 if stick_active else 0.16)
	draw_arc(origin, 130.0 * TouchInputController.SPRINT_PUSH + 6.0, -PI / 2.0 - TouchInputController.SPRINT_ARC,
			-PI / 2.0 + TouchInputController.SPRINT_ARC, 32, lit, 9.0, true)
	if stick_active:
		_text(origin + Vector2(0, -215), "SPRINT", 26, ACTIVE if sprinting else Color(1, 1, 1, 0.35))


func _draw_readouts() -> void:
	var centre: = size * 0.5
	_text(Vector2(36, 40), str(status.get("title", "")), 28, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 800.0)
	_text(Vector2(36, 78), str(status.get("subtitle", "")), 24, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, 800.0)
	var fps: int = status.get("fps", -1)
	if fps >= 0:
		_text(Vector2(36, 112), "%d fps" % fps, 22, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, 200.0)
	var ammo: = str(status.get("ammo", ""))
	if ammo != "":
		_text(Vector2(centre.x, size.y - 160), ammo, 34, INK)
	if _message_time > 0.0:
		_text(Vector2(centre.x, size.y - 210), _message, 36, Color(1, 0.93, 0.75, clampf(_message_time * 2.5, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 900.0)

	var y: = size.y - 56.0
	for bar in [["LEGS", float(status.get("legs", 1.0))], ["ARMS", float(status.get("arms", 1.0))], ["BREATH", float(status.get("breath", 1.0))]]:
		if bar[1] < 0.995:
			_text(Vector2(36, y), bar[0], 18, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_LEFT, 110.0)
			draw_rect(Rect2(130, y - 6, 220, 10), Color(0, 0, 0, 0.45))
			var colour: = Color(0.95, 0.45, 0.3) if bar[1] < 0.25 else Color(0.85, 0.88, 0.8, 0.85)
			draw_rect(Rect2(130, y - 6, 220.0 * bar[1], 10), colour)
			y -= 30.0
	var reload: float = status.get("reload", -1.0)
	if reload >= 0.0 and _places.has("reload"):
		var place: Array = _places["reload"]
		draw_arc(place[0], place[1] + 9.0, - PI / 2.0, - PI / 2.0 + TAU * reload, 48, Color(1.0, 0.78, 0.35), 7.0, true)
	if _hit_time > 0.0:
		var colour: = Color(1.0, 0.25, 0.2) if _hit_kill else Color(1, 1, 1, 0.95)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(centre + d * 10.0, centre + d * 24.0, Color(0, 0, 0, 0.5), 6.0, true)
			draw_line(centre + d * 10.0, centre + d * 24.0, colour, 3.0, true)
	var line: = 0
	for i in range(_hits.size() - 1, -1, -1):
		var entry: Array = _hits[i]
		var colour: Color = entry[2]
		colour.a *= clampf(entry[1] * 1.6, 0.0, 1.0)
		_text(Vector2(centre.x + 250, centre.y + 40 + line * 34), entry[0], 26, colour, HORIZONTAL_ALIGNMENT_LEFT, 520.0)
		line += 1


# how far the player is peeking, shown only while leaning
func _draw_lean() -> void:
	var lean: float = status.get("lean", 0.0)
	if absf(lean) < 0.01:
		return
	var at: = Vector2(size.x * 0.5, size.y - 112.0)
	draw_rect(Rect2(at + Vector2(-110, -4), Vector2(220, 8)), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(at + Vector2(minf(0.0, lean * 110.0), -4), Vector2(absf(lean) * 110.0, 8)), Color(0.95, 0.7, 0.25, 0.85))
	draw_line(at + Vector2(0, -9), at + Vector2(0, 9), INK, 2.0)
	_text(at + Vector2(0, -26), "LEAN %d%%" % roundi(absf(lean) * 100.0), 20, Color(1, 1, 1, 0.65))
