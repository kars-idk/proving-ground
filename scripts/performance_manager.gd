class_name PerformanceManager
extends Node


# 0 low, 1 medium, 2 high, 3 potato (below low, for 60 fps on middling phones and computers).
# "lod" is how many pixels of error are allowed before a far model is drawn simpler.
const PRESETS: Array = [
	{ "scale": 0.65, "msaa": Viewport.MSAA_DISABLED, "shadows": false, "atlas": 1024, "distance": 25.0, "clutter": false, "scope": 384, "lod": 5.0, "far": 600.0, "fancy": true },
	{ "scale": 0.8, "msaa": Viewport.MSAA_2X, "shadows": true, "atlas": 1536, "distance": 40.0, "clutter": true, "scope": 512, "lod": 2.5, "far": 900.0, "fancy": true },
	{ "scale": 1.0, "msaa": Viewport.MSAA_2X, "shadows": true, "atlas": 2048, "distance": 60.0, "clutter": true, "scope": 720, "lod": 1.0, "far": 900.0, "fancy": true },
	{ "scale": 0.5, "msaa": Viewport.MSAA_DISABLED, "shadows": false, "atlas": 512, "distance": 15.0, "clutter": false, "scope": 256, "lod": 16.0, "far": 320.0, "fancy": false },
	]
const WINDOW: = 1.5

var fps: = 0
var scale: = 0.8
var fancy: = true   # screen effects: colour grading, dark corners, barrel haze

var _viewport: Viewport
var _frames: = 0
var _elapsed: = 0.0
var _slow: = 0
var _fast: = 0
var _half_rate: = false


func apply(viewport: Viewport, world: RangeWorld, scope: ScopeController) -> void:
	_viewport = viewport
	var preset: Dictionary = PRESETS[clampi(Settings.whole("quality"), 0, 3)]
	scale = preset["scale"]
	viewport.scaling_3d_scale = scale
	viewport.msaa_3d = preset["msaa"]
	RenderingServer.directional_shadow_atlas_set_size(preset["atlas"], true)
	world.sun.shadow_enabled = preset["shadows"]
	world.sun.directional_shadow_max_distance = preset["distance"]
	for node in world.clutter:
		node.visible = preset["clutter"]
	scope.set_resolution(preset["scope"])
	viewport.mesh_lod_threshold = preset["lod"]
	scope.viewport.mesh_lod_threshold = preset["lod"]
	scope.camera.far = preset["far"]
	fancy = preset["fancy"]
	_half_rate = false
	Engine.max_fps = Settings.whole("fps_cap")
	_restart_window()



func target_fps() -> float:
	var cap: = Settings.whole("fps_cap")
	var refresh: = DisplayServer.screen_get_refresh_rate()
	if refresh < 20.0:
		refresh = 60.0
	return refresh if cap <= 0 else minf(cap, refresh)


func update(delta: float) -> void:
	_frames += 1
	_elapsed += delta
	if _elapsed < WINDOW:
		return
	var measured: = _frames / _elapsed
	fps = roundi(measured)
	_restart_window()
	if not Settings.flag("auto_scale") or _viewport == null:
		return
	var goal: = target_fps()
	if _half_rate:
		goal *= 0.5
	if measured < goal * 0.88:
		_slow += 1
		_fast = 0
	elif measured > goal * 0.96:
		_fast += 1
		_slow = 0
	var preset: Dictionary = PRESETS[clampi(Settings.whole("quality"), 0, 3)]
	var lowest: = maxf(0.45, preset["scale"] - 0.25)
	if _slow >= 2:
		_slow = 0
		if scale > lowest + 0.001:
			scale = maxf(lowest, scale - 0.07)
		elif not _half_rate and goal > 70.0 and Settings.whole("fps_cap") <= 0:

			_half_rate = true
			Engine.max_fps = roundi(goal * 0.5)
		_viewport.scaling_3d_scale = scale
	elif _fast >= 4 and scale < preset["scale"] - 0.001:
		_fast = 0
		scale = minf(preset["scale"], scale + 0.05)
		_viewport.scaling_3d_scale = scale


func _restart_window() -> void:
	_frames = 0
	_elapsed = 0.0
