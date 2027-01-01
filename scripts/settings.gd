extends Node


signal changed(key: String)

const PATH: = "user://settings.cfg"

const DEFAULTS: = {
	"hip_fov": 62.0,
	"look_sens": 1.0,
	"ads_sens": 0.8,
	"scope_sens": 0.7,
	"gyro_mode": 2,
	"gyro_sens": 1.0,
	"gyro_invert_x": false,
	"gyro_invert_y": false,
	"ads_toggle": true,
	"ads_look": true,
	"fire_look": true,
	"show_mag": true,
	"reflex_reticle": 0,
	"reflex_colour": "red",
	"fire_toggle": false,
	"lean_toggle": true,
	"breath_toggle": false,
	"ai_difficulty": 1,
	"ai_level": 1,
	"ai_unlocked": 1,
	"recoil_strength": 1.0,
	"camera_recoil": 1.0,
	"weapon_kick": 1.0,
	"head_bob": 1.0,
	"weapon_sway": 1.0,
	"damage_scale": 1.0,
	"speed_scale": 1.0,
	"gravity_scale": 1.0,
	"show_paths": false,
	"hit_markers": true,
	"blood": true,
	"quality": 1,
	"fps_cap": 0,
	"auto_scale": true,
	"show_fps": true,
	"show_ammo": false,
	"volume": 0.8,
	}

var values: Dictionary = { }
var loadout: Dictionary = { "weapon": 0, "optic": 2, "muzzle": 0, "grip": 0, "stock": 0, "magazine": 0, "laser": 0, "parts": 0 }
var hud_layout: Dictionary = { }

var _dirty: = false
var _timer: = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	values = DEFAULTS.duplicate()
	load_file()


func num(key: String) -> float:
	return float(values[key])


func whole(key: String) -> int:
	return int(values[key])


func flag(key: String) -> bool:
	return bool(values[key])


func put(key: String, value) -> void:
	if values.get(key) == value:
		return
	values[key] = value
	mark_dirty()
	changed.emit(key)


func set_loadout(slot: String, index: int) -> void:
	loadout[slot] = index
	mark_dirty()
	changed.emit("loadout")


func mark_dirty() -> void:
	_dirty = true
	_timer = 0.6


func _process(delta: float) -> void:
	if _dirty:
		_timer -= delta
		if _timer <= 0.0:
			save_file()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _dirty:
			save_file()


func save_file() -> void:
	_dirty = false
	var file: = ConfigFile.new()
	for key in values:
		file.set_value("options", key, values[key])
	for key in loadout:
		file.set_value("loadout", key, loadout[key])
	for key in hud_layout:
		file.set_value("hud", key, hud_layout[key])
	file.save(PATH)


func load_file() -> void:
	var file: = ConfigFile.new()
	if file.load(PATH) != OK:
		return
	for key in DEFAULTS:
		var stored = file.get_value("options", key, DEFAULTS[key])
		if typeof(stored) == typeof(DEFAULTS[key]):
			values[key] = stored
	for key in loadout.keys():
		var index = file.get_value("loadout", key, loadout[key])
		if typeof(index) == TYPE_INT:
			loadout[key] = index
	if file.has_section("hud"):
		for key in file.get_section_keys("hud"):
			var entry = file.get_value("hud", key)
			if typeof(entry) == TYPE_VECTOR3:
				hud_layout[key] = entry
