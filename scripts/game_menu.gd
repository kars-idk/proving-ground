class_name GameMenu
extends Control


signal resume_requested
signal edit_hud_requested
signal reset_requested
signal map_requested

const TABS: Array = ["LOADOUT", "CONTROLS", "RECOIL & BALLISTICS", "GRAPHICS & SOUND", "KEYS"]
const OFF_ON: Array = [[false, "Off"], [true, "On"]]


const PAGES: Array = [
	[],
	[
		["look_sens", "Look sensitivity", 0.3, 3.0, 0.1, "x"],
		["ads_sens", "Aiming sensitivity", 0.2, 2.0, 0.1, "x"],
		["scope_sens", "Scope sensitivity", 0.2, 2.0, 0.1, "x"],
		["gyro_mode", "Gyroscope aiming", [[0, "Off"], [1, "Only while aiming"], [2, "Always"]]],
		["gyro_sens", "Gyroscope sensitivity", 0.2, 3.0, 0.1, "x"],
		["gyro_invert_x", "Flip gyro left/right", OFF_ON],
		["gyro_invert_y", "Flip gyro up/down", OFF_ON],
		["ads_toggle", "Aim button", [[true, "Tap on, tap off"], [false, "Hold to aim"]]],
		["ads_look", "Look around with the aim button finger", OFF_ON],
		["mag_tilt", "Tilt the rifle to show a see-through mag", OFF_ON],
		["point_toggle", "Point aim button", [[true, "Tap on, tap off"], [false, "Hold"]]],
		["peek_keep", "Free peek stays when you let go", OFF_ON],
		["sprint_cancels", "Sprinting ends peeking and crouching", OFF_ON],
		["auto_breath", "Hold breath by itself when aiming", OFF_ON],
		["mouse_sens", "Mouse sensitivity", 0.2, 4.0, 0.1, "x"],
		["reflex_reticle", "Reflex sight reticle", [[0, "Dot"], [1, "Cross"], [2, "Circle and dot"], [3, "Circle and cross"]]],
		["reflex_colour", "Reflex sight colour", [["red", "Red"], ["green", "Green"]]],
		["fire_look", "Look around with the fire button finger", OFF_ON],
		["fire_toggle", "Fire button (full auto)", [[false, "Hold to fire"], [true, "Tap on, tap off"]]],
		["lean_toggle", "Lean buttons", [[true, "Tap on, tap off"], [false, "Hold to lean"]]],
		["breath_toggle", "Hold breath button", [[false, "Hold"], [true, "Tap on, tap off"]]],
		["hip_fov", "Field of view", 50.0, 80.0, 2.0, "deg"],
	],
	[
		["recoil_strength", "Recoil strength", 0.0, 2.0, 0.1, "%"],
		["camera_recoil", "Camera shake from recoil", 0.0, 2.0, 0.1, "%"],
		["weapon_kick", "Rifle kick animation", 0.0, 2.0, 0.1, "%"],
		["weapon_sway", "Rifle sway", 0.0, 2.0, 0.1, "%"],
		["head_bob", "Head bob", 0.0, 2.0, 0.1, "%"],
		["damage_scale", "Damage", 0.25, 4.0, 0.25, "x"],
		["speed_scale", "Bullet speed", 0.25, 1.5, 0.05, "%"],
		["gravity_scale", "Bullet gravity", 0.0, 3.0, 0.25, "%"],
		["show_paths", "Show bullet paths (debug)", OFF_ON],
	],
	[
		["quality", "Graphics quality", [[3, "Potato (fastest)"], [0, "Low"], [1, "Medium"], [2, "High"]]],
		["fps_cap", "Frame rate limit", [[0, "Match screen"], [30, "30"], [45, "45"], [60, "60"], [90, "90"]]],
		["auto_scale", "Lower resolution if it lags", OFF_ON],
		["show_fps", "Show frame rate", OFF_ON],
		["show_ammo", "Ammo counter", OFF_ON],
		["hit_markers", "Hit markers", OFF_ON],
		["blood", "Blood on hits", OFF_ON],
		["volume", "Volume", 0.0, 1.0, 0.1, "%"],
		["fullscreen", "Full screen (computer, also F11)", OFF_ON],
	],
	[],
	]

var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _refreshers: Array[Callable] = []
var _resume: Button
var _stats: Label
var _place_label: Label
var _map_button: Button
var _waiting: = ""            # the action waiting for a new key
var _waiting_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = _make_theme()
	var shade: = ColorRect.new()
	shade.color = Color(0.03, 0.035, 0.04, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin: = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 120)
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 36)
	add_child(margin)
	_place_label = _label("Kiki's Stables  ·  training ground", 24, Color(0.62, 0.64, 0.62))
	var column: = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	column.add_child(_label("KIKI'S TRAIL", 56, Color(0.95, 0.93, 0.86)))
	column.add_child(_place_label)

	var tabs: = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	for i in TABS.size():
		var button: = _button(TABS[i], 0)
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_show_page.bind(i))
		tabs.add_child(button)
		_tab_buttons.append(button)
		# key choosing only makes sense on a computer
		button.visible = TABS[i] != "KEYS" or Settings.pc

	var body: = PanelContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	for i in TABS.size():
		var scroll: = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		body.add_child(scroll)
		var rows: = VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_theme_constant_override("separation", 7)
		scroll.add_child(rows)
		if i == 0:
			_build_loadout(rows)
		elif TABS[i] == "KEYS":
			_build_keys(rows)
		else:
			for spec in PAGES[i]:
				_option_row(rows, spec)
		_pages.append(scroll)

	var footer: = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	column.add_child(footer)
	_resume = _button("START", 300)
	_resume.pressed.connect(func(): resume_requested.emit())
	footer.add_child(_resume)
	var edit: = _button("MOVE BUTTONS", 280)
	edit.pressed.connect(func(): edit_hud_requested.emit())
	footer.add_child(edit)
	edit.visible = not Settings.pc
	var reset: = _button("RESET TARGETS", 280)
	reset.pressed.connect(func(): reset_requested.emit())
	var map_button: = _button("KIKI'S WORLD", 260)
	_map_button = map_button
	map_button.pressed.connect(func(): map_requested.emit())
	footer.add_child(reset)
	footer.add_child(map_button)
	var defaults: = _button("DEFAULT SETTINGS", 320)
	defaults.pressed.connect(_restore_defaults)
	footer.add_child(defaults)
	var space: = Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	var quit: = _button("QUIT", 150)
	quit.pressed.connect(func():
		Settings.save_file()
		get_tree().quit())
	footer.add_child(quit)
	_show_page(0)
	refresh()


# which place the player is in, for the heading and the button that changes it
func set_place(arena: bool) -> void:
	_place_label.text = "Kiki's World  ·  team deathmatch" if arena else "Kiki's Stables  ·  training ground"
	_map_button.text = "KIKI'S STABLES" if arena else "KIKI'S WORLD"


func _build_keys(rows: VBoxContainer) -> void:
	rows.add_child(_label("Click a key, then press the new key or mouse button. Esc cancels.", 26, Color(0.82, 0.8, 0.7)))
	for entry in PcInput.ACTIONS:
		var action: String = entry[0]
		var row: = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var words: = _label(entry[1], 28, Color(0.86, 0.87, 0.85))
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var button: = _button("", 420)
		button.pressed.connect(func():
			_waiting = action
			_waiting_button = button
			button.text = "Press a key...")
		row.add_child(button)
		rows.add_child(row)
		_refreshers.append(func(): button.text = PcInput.name_of(Settings.binds[action]))
	var reset: = _button("RESET ALL KEYS", 360)
	reset.pressed.connect(func():
		Settings.binds = PcInput.default_binds()
		Settings.mark_dirty()
		refresh())
	rows.add_child(reset)


func _input(event: InputEvent) -> void:
	if _waiting == "" or not visible:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	var click: bool = event is InputEventMouseButton and event.pressed
	if not key and not click:
		return
	get_viewport().set_input_as_handled()
	if not (key and event.keycode == KEY_ESCAPE):
		bind(_waiting, PcInput.code_of(event))
	_waiting = ""
	refresh()


# one key does one thing: whatever had it before is left without a key
func bind(action: String, code: String) -> void:
	for other in Settings.binds:
		if other != action and Settings.binds[other] == code and not (other in PcInput.SHARED and action in PcInput.SHARED):
			Settings.binds[other] = ""
	Settings.binds[action] = code
	Settings.mark_dirty()


func set_started() -> void:
	_resume.text = "RESUME"


func refresh() -> void:
	for call in _refreshers:
		call.call()


func _show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
		_tab_buttons[i].set_pressed_no_signal(i == index)


func _restore_defaults() -> void:
	for key in Settings.DEFAULTS:
		if str(key).begins_with("ai_"):
			continue
		Settings.put(key, Settings.DEFAULTS[key])
	refresh()


func _build_loadout(rows: VBoxContainer) -> void:
	for slot in WeaponData.SLOTS:
		var row: = _row(rows, WeaponData.SLOT_TITLES[slot], func(direction: int):
			if slot != "weapon" and WeaponData.is_build(Settings.loadout):
				# a finished build: each of its own parts is either on the rifle or off it
				var bit: int = WeaponData.PART_BITS.get(slot, 0)
				if slot == "optic":
					# his scope, then every other sight clamped on the rail, then none (irons)
					var states := ["built"]
					for i in range(1, WeaponData.OPTICS.size()):
						if i != WeaponData.PRISM:
							states.append(i)
					states.append("off")
					var parts := int(Settings.loadout["parts"])
					var now: Variant = "built"
					if parts & bit:
						now = "off"
					elif parts & WeaponData.REFLEX_SWAP:
						now = WeaponData.swapped_sight(Settings.loadout)
					var next: Variant = states[posmod(maxi(states.find(now), 0) + direction, states.size())]
					parts &= ~(WeaponData.REFLEX_SWAP | bit)
					if next is int:
						Settings.set_loadout("optic", next)
						parts |= WeaponData.REFLEX_SWAP
					elif next == "off":
						parts |= bit
					Settings.set_loadout("parts", parts)
				elif bit:
					Settings.set_loadout("parts", int(Settings.loadout["parts"]) ^ bit)
			else:
				var total: = WeaponData.count(slot)
				Settings.set_loadout(slot, posmod(int(Settings.loadout[slot]) + direction, total))
			refresh())
		_refreshers.append(func():
			row.text = WeaponData.shown(Settings.loadout, slot))
	_stats = _label("", 26, Color(0.82, 0.8, 0.7))
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_stats)
	_refreshers.append(_refresh_stats)


func _refresh_stats() -> void:
	var s: = WeaponData.stats(Settings.loadout)
	var zero: = 100 if WeaponData.SCOPES.has(int(s["optic"])) else 50
	_stats.text = "%s, %s\n%d rounds/min  ·  %d m/s  ·  %.1f MOA  ·  %d damage\nErgonomics %d  ·  %.1f kg  ·  aim time %.2f s  ·  reload %.1f s  ·  sight zeroed at %d m" % [
			s["kind"], s["caliber"], s["rpm"], roundi(s["velocity"]), s["moa"], roundi(s["damage"]),
			s["ergonomics"], s["weight"], s["ads_time"], s["reload"], zero]


func _option_row(rows: VBoxContainer, spec: Array) -> void:
	var key: String = spec[0]
	var value: = _row(rows, spec[1], func(direction: int):
		if spec.size() == 3:
			var choices: Array = spec[2]
			var at: = _choice_index(choices, Settings.values[key])
			Settings.put(key, choices[posmod(at + direction, choices.size())][0])
		else:
			var next: float = snappedf(Settings.num(key) + direction * spec[4], spec[4])
			Settings.put(key, clampf(next, spec[2], spec[3]))
		refresh())
	_refreshers.append(func(): value.text = _value_text(spec))


func _value_text(spec: Array) -> String:
	var key: String = spec[0]
	if spec.size() == 3:
		return spec[2][_choice_index(spec[2], Settings.values[key])][1]
	var number: = Settings.num(key)
	if spec[5] == "%":
		return "%d %%" % roundi(number * 100.0)
	if spec[5] == "deg":
		return "%d°" % roundi(number)
	return "x %.2f" % number


func _choice_index(choices: Array, value) -> int:
	for i in choices.size():
		if choices[i][0] == value:
			return i
	return 0



func _row(rows: VBoxContainer, title: String, step: Callable) -> Label:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name: = _label(title, 30, Color(0.86, 0.87, 0.85))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var less: = _button("‹", 110)
	less.pressed.connect(step.bind(-1))
	row.add_child(less)
	var value: = _label("", 30, Color(1.0, 0.86, 0.55))
	value.custom_minimum_size = Vector2(380, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	var more: = _button("›", 110)
	more.pressed.connect(step.bind(1))
	row.add_child(more)
	rows.add_child(row)
	return value


func _label(text: String, font_size: int, colour: Color) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _button(text: String, width: int) -> Button:
	var button: = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 66)
	button.focus_mode = Control.FOCUS_NONE
	return button


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box: = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(10)
	return box


func _make_theme() -> Theme:
	var t: = Theme.new()
	t.default_font_size = 30
	var edge: = Color(1, 1, 1, 0.2)
	t.set_stylebox("normal", "Button", _box(Color(0.14, 0.15, 0.16, 0.95), edge))
	t.set_stylebox("hover", "Button", _box(Color(0.17, 0.18, 0.19, 0.95), edge))
	t.set_stylebox("pressed", "Button", _box(Color(0.56, 0.4, 0.14, 0.95), Color(1.0, 0.8, 0.4)))
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.08, 0.085, 0.09, 0.8), Color(1, 1, 1, 0.08)))
	t.set_color("font_color", "Button", Color(0.92, 0.92, 0.9))
	t.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	return t
