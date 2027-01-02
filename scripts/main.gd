extends Node



const SPAWN: = Vector3(0.0, 0.05, 1.3)
const LOOK_RATE: = 0.0031
const CLIMB_BY_STANCE: Array = [1.0, 0.84, 0.66]
const RECOVERY_SHARE: = 1.0
const CAMERA_SHAKE: = 0.22
const WALL_BLOCK: = 0.55

var lib: MaterialLibrary
var world: RangeWorld
var body: PlayerBody
var view: CameraController
var weapon: Weapon
var anim: WeaponAnimationController
var ads: ADSController
var scope: ScopeController
var projectiles: ProjectileController
var hits: HitDetectionController
var effects: EffectsController
var audio: AudioController
var touch: TouchInputController
var keys: PcInput
var _point_on: = false
var _autorun: = false
var perf: PerformanceManager
var hud: Hud
var menu: GameMenu

var stats: Dictionary = { }
var zero_distance: = 50.0
var zero_angle: = 0.0

var _trigger_queued: = false
var _obstruction: = 0.0
var _warm_frames: = 4
var _breathing_timer: = 0.0
var _breathed_in: = false
var _rng: = RandomNumberGenerator.new()
var _haze: ShaderMaterial
var _haze_rect: ColorRect
var _shade_rect: Control
var _light_on: = false
var _torch: SpotLight3D
var _glare: ShaderMaterial
var _glare_rect: ColorRect
var _blind: = 0.0
var _auto_held: = false
var _heat: float = 0.0
var _smoke: CPUParticles3D
var _burst: int = 0
var _quiet: float = 10.0
var _fire_latched: = false
var _lean_from: = 0.0
var _lean_dragged: = false
var _lean_was_on: = false


func _ready() -> void:
	get_tree().quit_on_go_back = false
	_build_world()
	_build_smoke()
	_build_lights()
	_grade()
	_build_interface()
	_connect_signals()
	_build_combat()
	_build_net()
	_equip()
	audio.set_volume(Settings.num("volume"))
	hits.damage_scale = Settings.num("damage_scale")
	_apply_quality()

	effects.muzzle_flash(false)
	effects.impact(Vector3(0.4, 0.03, -1.5), Vector3.UP, "steel", Vector3.FORWARD, true)
	effects.eject_casing(Vector3(0.3, 1.5, 0.3), Vector3.ZERO, Basis.IDENTITY)
	menu.visible = true
	hud.visible = false
	touch.enabled = false
	if Settings.pc:
		_apply_window()
	if not Engine.has_meta("no_intro") and DisplayServer.get_name() != "headless":
		add_child(Intro.new())


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want: = DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.flag("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


func _apply_quality() -> void:
	perf.apply(get_viewport(), world, scope)
	view.camera.far = PerformanceManager.PRESETS[clampi(Settings.whole("quality"), 0, 3)]["far"]
	if world.environment:
		world.environment.adjustment_enabled = perf.fancy
	_shade_rect.visible = perf.fancy


func _build_lights() -> void:
	_torch = Flashlight.beam()
	add_child(_torch)
	_glare = ShaderMaterial.new()
	_glare.shader = preload("res://shaders/glare.gdshader")
	var over: = CanvasLayer.new()
	over.layer = 0
	add_child(over)
	_glare_rect = ColorRect.new()
	_glare_rect.material = _glare
	_glare_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glare_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glare_rect.visible = false
	over.add_child(_glare_rect)


# our own weapon light, and being blinded by everybody else's
func _lights(delta: float) -> void:
	var on: = _light_on and not _dead
	_torch.visible = on
	if on:
		var aim: Basis = anim.sight_basis()
		var at: Vector3 = anim.point(Vector3(-0.036, -0.004, anim.rig.muzzle.z + 0.12))
		_torch.global_transform = Transform3D(aim, at)
	var eye: = view.camera.global_position
	var look: = - view.camera.global_transform.basis.z
	var space: = body.get_world_3d().direct_space_state
	var worst: = 0.0
	var where: = Vector2(0.5, 0.5)
	var lit: Array = []
	for d in _dummies:
		lit.append(d["node"])
	for id in _men:
		lit.append(_men[id]["node"])
	var view_size: = get_viewport().get_visible_rect().size
	for man: Soldier in lit:
		if not man.light_on or not man.visible:
			continue
		var amount: = Flashlight.blinding(man.light_from(), man.light_way(), eye, look, space)
		if amount > worst:
			worst = amount
			where = view.camera.unproject_position(man.light_from()) / view_size
	# the eyes are dazzled at once and recover slowly
	_blind = lerpf(_blind, worst, 1.0 - exp(- (14.0 if worst > _blind else 2.2) * delta))
	_glare_rect.visible = _blind > 0.01
	if _glare_rect.visible:
		_glare.set_shader_parameter("amount", _blind)
		_glare.set_shader_parameter("source", where)
		_glare.set_shader_parameter("aspect", view_size.x / view_size.y)


func _grade() -> void:
	var env: Environment = world.environment
	if env:
		env.ambient_light_energy = 1.0
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.02
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 1.18
	var shade: Gradient = Gradient.new()
	shade.set_color(0, Color(0, 0, 0, 0))
	shade.set_color(1, Color(0, 0, 0, 0.4))
	shade.add_point(0.55, Color(0, 0, 0, 0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = shade
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 0.5)
	var edges: TextureRect = TextureRect.new()
	edges.texture = texture
	edges.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	edges.stretch_mode = TextureRect.STRETCH_SCALE
	edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	var under: CanvasLayer = CanvasLayer.new()
	under.layer = 0
	add_child(under)
	under.add_child(edges)
	_shade_rect = edges
	var code := Shader.new()
	code.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float heat = 0.0;
void fragment() {
	float edge = smoothstep(0.03, 0.45, distance(SCREEN_UV, vec2(0.5)));
	vec3 c = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		float a = float(i) * 1.571;
		c += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * SCREEN_PIXEL_SIZE * edge * heat * 9.0, 0.0).rgb;
	}
	c /= 4.0;
	float n = 0.8 + 0.2 * sin(SCREEN_UV.x * 23.0 + TIME * 1.7) * sin(SCREEN_UV.y * 17.0 - TIME * 2.3);
	float smoke = exp(-distance(SCREEN_UV, vec2(0.62, 0.66)) * 5.0) * 0.5 + exp(-distance(SCREEN_UV, vec2(0.5)) * 9.0) * 0.16;
	COLOR = vec4(mix(c, vec3(0.78, 0.8, 0.82), smoke * heat * n * 0.35), 1.0);
}"""
	_haze = ShaderMaterial.new()
	_haze.shader = code
	var haze := ColorRect.new()
	haze.material = _haze
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	under.add_child(haze)
	under.move_child(haze, 0)
	haze.visible = false
	_haze_rect = haze


func _build_world() -> void:
	lib = MaterialLibrary.new()
	world = RangeWorld.new()
	add_child(world)
	world.build(lib)
	body = SteadyBody.new()
	body.position = SPAWN
	add_child(body)
	view = CameraController.new()
	view.fov = Settings.num("hip_fov")
	body.add_child(view)
	view.camera.current = true
	view.camera.cull_mask &= ~ScopeController.THERMAL_LAYER
	var fill: = DirectionalLight3D.new()
	fill.light_cull_mask = 2
	fill.light_energy = 0.55
	fill.light_color = Color(0.92, 0.95, 1.0)
	fill.rotation = Vector3(-0.55, 0.45, 0.0)
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	view.camera.add_child(fill)
	anim = WeaponAnimationController.new()
	view.camera.add_child(anim)
	weapon = Weapon.new()
	add_child(weapon)
	ads = ADSController.new()
	add_child(ads)
	scope = ScopeController.new()
	add_child(scope)
	audio = AudioController.new()
	add_child(audio)
	effects = EffectsController.new()
	add_child(effects)
	effects.audio = audio
	effects.setup(lib)
	hits = HitDetectionController.new()
	hits.effects = effects
	hits.audio = audio
	hits.lib = lib
	add_child(hits)
	projectiles = ProjectileController.new()
	projectiles.hits = hits
	add_child(projectiles)
	perf = PerformanceManager.new()
	add_child(perf)


func _steady_scope() -> void:
	if not scope.is_magnified() or scope.material == null:
		return
	var look: Basis = anim.view_basis()
	scope.camera.global_basis = look
	var d: Vector3 = look.inverse() * -anim.sight_basis().z
	scope.material.set_shader_parameter("shift", Vector2(d.x, d.y) / -d.z)


func _build_smoke() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0))
	var puff := GradientTexture2D.new()
	puff.gradient = fade
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	skin.vertex_color_use_as_albedo = true
	skin.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	quad.material = skin
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.8, 0.8, 0.82, 0.2))
	ramp.set_color(1, Color(0.8, 0.8, 0.82, 0.0))
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	_smoke = CPUParticles3D.new()
	_smoke.mesh = quad
	_smoke.layers = 2
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.amount = 22
	_smoke.lifetime = 1.6
	_smoke.direction = Vector3.UP
	_smoke.spread = 40.0
	_smoke.initial_velocity_min = 0.05
	_smoke.initial_velocity_max = 0.22
	_smoke.damping_min = 0.3
	_smoke.damping_max = 0.6
	_smoke.scale_amount_max = 1.8
	_smoke.scale_amount_curve = grow
	_smoke.color_ramp = ramp
	add_child(_smoke)


func _build_interface() -> void:
	var layer: = CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(hud)
	menu = GameMenu.new()
	layer.add_child(menu)
	touch = TouchInputController.new()
	touch.process_mode = Node.PROCESS_MODE_ALWAYS
	touch.hud = hud
	add_child(touch)
	if Settings.pc:
		keys = PcInput.new()
		keys.process_mode = Node.PROCESS_MODE_ALWAYS
		keys.touch = touch
		keys.menu = menu
		keys.body = body
		add_child(keys)
		keys.menu_pressed.connect(func():
			if hud.editing:
				finish_edit_hud()
			elif menu.visible:
				resume()
			else:
				open_menu())


func _connect_signals() -> void:
	weapon.shot.connect(_on_shot)
	weapon.dry_fire.connect(_on_dry_fire)
	weapon.cue.connect(_on_cue)
	weapon.action_started.connect(_on_action_started)
	weapon.mode_changed.connect(_on_mode_changed)
	hits.target_hit.connect(_on_target_hit)
	touch.pressed.connect(_on_pressed)
	touch.released.connect(_on_released)
	touch.slid.connect(_on_slid)
	body.footstep.connect(_on_footstep)
	body.landed.connect(_on_landed)
	body.stance_changed.connect(func(_stance): audio.play("cloth", -6.0))
	Settings.changed.connect(_on_setting)
	menu.resume_requested.connect(resume)
	menu.edit_hud_requested.connect(edit_hud)
	menu.reset_requested.connect(reset_range)
	menu.reset_requested.connect(func(): _clear_range())
	menu.map_requested.connect(_switch_map)



func _equip() -> void:
	var loadout: = WeaponData.clean(Settings.loadout)
	stats = WeaponData.stats(loadout)
	# make attachment differences big enough to feel
	var bare: Dictionary = WeaponData.WEAPONS[int(loadout["weapon"])]
	for key in ["climb", "side", "drift", "kick"]:
		if absf(bare[key]) > 0.0001:
			stats[key] = bare[key] * pow(absf(stats[key] / bare[key]), 2.5)
	stats["flip"] *= stats["climb"] / bare["climb"]
	var rig: = GunModels.build(stats, loadout, lib)
	anim.equip(rig)
	effects.attach(rig)
	zero_distance = 100.0 if WeaponData.SCOPES.has(rig.optic) else 50.0
	_update_zero()
	scope.equip(rig, stats, zero_distance)
	weapon.equip(stats)
	_pose_rifle(0.001)


func _update_zero() -> void:
	zero_angle = Ballistics.zero_angle(stats["velocity"] * Settings.num("speed_scale"), stats["bc"],
			anim.rig.axis_y, zero_distance, Ballistics.GRAVITY * Settings.num("gravity_scale"))


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if get_tree().paused:
		return
	var toggling: = Settings.flag("fire_toggle") and weapon.automatic
	if not toggling or body.sprinting or weapon.action != Weapon.Action.READY:
		_fire_latched = false
	var trigger: = _fire_latched if toggling else (touch.is_held("fire") or touch.is_held("fire_left"))
	if _dead:
		trigger = false
		_trigger_queued = false
	view.free_held = touch.is_held("look")
	_look(delta)
	_move(delta, trigger)
	var busy: = weapon.action != Weapon.Action.READY or body.shifting()
	var walled: = _obstruction > WALL_BLOCK
	ads.update(delta, stats["ads_time"], not busy and not body.sprinting and not walled)
	if walled and (_trigger_queued or (trigger and _quiet > 0.6)):
		hud.say("Too close to the wall", 0.8)
	if body.holding_breath and ads.amount < 0.5:
		body.holding_breath = false
	if Settings.flag("auto_breath") and ads.wanted and ads.amount > 0.9 and not body.holding_breath and not _dead:
		# take a breath and hold it; after running out, wait for most of it to come back
		if body.breath > (0.85 if _auto_held else 0.25):
			body.holding_breath = true
			_auto_held = true
	elif not ads.wanted:
		_auto_held = false
	weapon.update(delta, trigger, _trigger_queued, body.sprinting or walled or body.shifting())
	var pointing: = _point_on and not ads.wanted and not body.sprinting and not _dead
	anim.point_amount = move_toward(anim.point_amount, 1.0 if pointing else 0.0, delta / 0.24)
	view.shake_scale = Settings.num("camera_recoil") / (maxf(1.0, scope.magnification()) if ads.eased() > 0.5 else 1.0)
	_trigger_queued = false
	view.update(delta, body, Settings.num("head_bob"), ads.fov(Settings.num("hip_fov"), anim.rig.optic) - 4.0 * anim.point_amount * (1.0 - ads.eased()))
	_pose_rifle(delta, trigger)
	anim.zoom = scope.magnification()
	scope.update(anim, view.camera, ads.eased())
	_steady_scope()
	_quiet += delta
	_net_tick(delta)
	_smoke.global_position = anim.point(anim.rig.muzzle)
	_smoke.emitting = _burst >= 5 and _quiet < 1.0
	_smoke.gravity = Vector3(0.0, 1.5 if _quiet > 0.15 else 0.2, 0.0)
	_lights(delta)
	var camera_position: = view.camera.global_position
	var laser_on: bool = anim.rig.has_laser and weapon.action != Weapon.Action.DRAW
	effects.set_laser(laser_on, anim.point(anim.rig.laser_origin), - anim.sight_basis().z, camera_position)
	projectiles.update(delta, Settings.num("gravity_scale"), camera_position)
	world.update(delta)
	effects.update(delta)
	audio.update(delta)
	perf.update(delta)
	_breathing_sounds(delta)
	_heat = move_toward(_heat, 0.0, delta * 0.3)
	var haze: = _heat * (1.0 - ads.eased())
	_haze.set_shader_parameter("heat", haze)
	_haze_rect.visible = haze > 0.02 and perf.fancy
	_update_hud(delta, trigger)
	if _warm_frames > 0:
		_warm_frames -= 1
		if _warm_frames == 0:
			effects.clear()
			if menu.visible:
				get_tree().paused = true


func _pose_rifle(delta: float, trigger: = false) -> void:
	anim.transform = Transform3D(view.gun_basis, Vector3.ZERO)
	anim.update(delta, weapon, body, ads.amount, view.turn_rate, view.yaw, _obstruction, trigger,
			Settings.num("weapon_sway"), Settings.num("head_bob"))


func _look(delta: float) -> void:
	var aim_scale: = ads.look_scale(scope.magnification(), Settings.num("ads_sens"), Settings.num("scope_sens"))
	var rate: = LOOK_RATE * Settings.num("look_sens") * aim_scale
	var swipe: = touch.take_look()
	view.add_look(- swipe.x * rate, - swipe.y * rate)
	var mouse: = touch.take_mouse() * 0.0022 * Settings.num("mouse_sens") * aim_scale
	if mouse != Vector2.ZERO:
		view.add_look(- mouse.x, - mouse.y)
	var turned: = gyro_turn(Input.get_gyroscope(), Input.get_gravity(), Input.get_accelerometer(), delta)
	if turned != Vector2.ZERO:
		view.add_look(turned.x * aim_scale, turned.y * aim_scale)




func gyro_turn(rate: Vector3, gravity: Vector3, accelerometer: Vector3, delta: float) -> Vector2:
	var mode: = Settings.whole("gyro_mode")
	if mode == 0 or (mode == 1 and ads.amount < 0.1):
		return Vector2.ZERO
	var strength: = rate.length()
	if strength < 0.006:
		return Vector2.ZERO
	var down: = gravity if gravity.length() > 1.0 else accelerometer
	var up: = - down.normalized() if down.length() > 1.0 else Vector3.UP

	var gain: = clampf((strength - 0.006) / 0.03, 0.0, 1.0) * Settings.num("gyro_sens") * delta
	var yaw: = rate.dot(up) * gain * (-1.0 if Settings.flag("gyro_invert_x") else 1.0)
	var pitch: = rate.x * gain * (-1.0 if Settings.flag("gyro_invert_y") else 1.0)
	return Vector2(yaw, pitch)


func _move(delta: float, trigger: bool) -> void:
	body.max_lean_offset = _lean_room()
	var move: = touch.move
	var run: = touch.sprint
	if _autorun:
		# pulling back, aiming or shooting takes over again
		if move.y < -0.35 or ads.wanted or trigger or _dead or body.stance == PlayerBody.Stance.PRONE:
			_autorun = false
		else:
			move = Vector2(move.x, 1.0)
			run = true
	var sprint: = run and not trigger and not ads.wanted and not _dead
	if sprint and move.y > 0.3 and Settings.flag("sprint_cancels") and not _dead:
		if body.lean != 0.0:
			body.set_lean(0.0)
		if body.stance == PlayerBody.Stance.CROUCH:
			body.set_stance(PlayerBody.Stance.STAND)
		body.free_height = 0.0
	body.simulate(delta, Vector2.ZERO if _dead else move, sprint, ads.amount, view.yaw, stats["weight"])
	_obstruction = _wall_ahead()



# 0 in the open, rising to 1 as the muzzle would go into whatever is in front
func _wall_ahead() -> float:
	var from: = view.global_position
	var aim: = view.aim_angles()
	var facing: = Basis.from_euler(Vector3(aim.x, aim.y, 0.0))
	var forward: = - facing.z
	var reach: float = 0.34 - anim.rig.muzzle.z
	var space: = body.get_world_3d().direct_space_state
	var nearest: = reach
	var hip: = 1.0 - ads.amount
	for offset in [Vector3.ZERO, (facing.x * 0.12 - facing.y * 0.09) * hip]:
		var start: Vector3 = from + offset
		var hit: = space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + forward * reach, 1))
		if not hit.is_empty():
			nearest = minf(nearest, start.distance_to(hit["position"]))
	return clampf((reach - nearest) / 0.36, 0.0, 1.0)



func _lean_room() -> float:
	var side: = signf(body.lean_amount)
	if side == 0.0:
		side = float(body.lean)
	if side == 0.0:
		return 1.0
	var reach: float = PlayerBody.LEAN_OFFSET[body.stance]
	var from: = body.global_position + Vector3(0, body.eye_height, 0)
	var direction: = Basis(Vector3.UP, view.yaw).x * side
	var query: = PhysicsRayQueryParameters3D.create(from, from + direction * (reach + 0.2), 1)
	var hit: = view.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0
	return clampf((from.distance_to(hit["position"]) - 0.2) / reach, 0.0, 1.0)


func _on_shot(shot_number: int, tracer: bool) -> void:
	var strength: = Settings.num("recoil_strength")
	var stance: float = CLIMB_BY_STANCE[body.stance]
	var hip: = lerpf(1.12, 1.0, maxf(ads.eased(), anim.point_amount * 0.75))
	var tired: = 1.0 + (1.0 - body.arm_stamina) * 0.35

	var opening: float = RecoilMotion.climb_at(stats["name"], shot_number)
	var climb: = deg_to_rad(stats["climb"]) * 1.06 * opening * stance * hip * tired * strength * _rng.randf_range(0.8, 1.2)
	var step: float = RecoilMotion.path(stats["name"], shot_number + 1) - RecoilMotion.path(stats["name"], shot_number)
	var wander: float = step * stats["side"] / 0.19 + stats["drift"] * 0.15
	# and it never climbs quite straight
	var side: = deg_to_rad(wander + _rng.randfn(0.0, 0.16)) * stance * hip * tired * strength
	var shake: float = Settings.num("camera_recoil") * strength * stats["flip"] / 1.3 * CAMERA_SHAKE
	var roll: = _rng.randf_range(0.7, 1.5) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var punch: = Vector3(_rng.randf_range(1.2, 1.55), _rng.randf_range(-0.25, 0.25), roll * 0.4) * shake
	var calm: float = 1.0 / sqrt(clampf(scope.magnification(), 1.0, 6.0)) if ads.eased() > 0.5 else 1.0
	climb *= calm
	side *= calm
	punch *= calm * calm
	# after the first three rounds the head stops jolting at every shot
	if shot_number >= 3:
		punch *= 0.5 if scope.is_magnified() and ads.eased() > 0.5 else 0.8
	view.add_recoil(climb, side, RECOVERY_SHARE, punch, weapon.shot_interval())
	view.shot_punch(0.25 if stats["suppressed"] else 0.6 * calm)

	var rig: = anim.rig
	var basis: = anim.sight_basis()
	var direction: = basis * Vector3(0.0, sin(zero_angle), - cos(zero_angle))
	# firing from the hip scatters; pointing the rifle tightens it; the sights remove it
	var scatter: = deg_to_rad(lerpf(0.65, 0.18, anim.point_amount)) * (1.0 - ads.eased())
	if scatter > 0.0001:
		direction = (direction + (basis.x * _rng.randfn() + basis.y * _rng.randfn()) * scatter * 0.6).normalized()
	projectiles.fire(view.camera.global_position, anim.point(rig.muzzle), direction, stats, tracer,
			Settings.num("speed_scale"), Settings.flag("show_paths"))
	anim.fire_kick(stats, strength * Settings.num("weapon_kick") * lerpf(1.0, 0.85, 1.0 - stance), ads.eased(), weapon.shot_interval())

	var suppressed: bool = stats["suppressed"]
	effects.through_tube = scope.is_magnified() and ads.eased() > 0.3
	effects.muzzle_flash(suppressed, ads.eased() * 2.0)
	if _online:
		_shoot_players()
	if _quiet > 0.25:
		_burst = 0
	_burst += 1
	_quiet = 0.0
	if _burst > 5:
		_heat = minf(1.0, _heat + 0.14)
	effects.heat = minf(1.0, effects.heat + 0.05)
	var throw: = basis * Vector3(_rng.randf_range(2.2, 4.4), _rng.randf_range(0.9, 2.5), _rng.randf_range(0.1, 1.3))
	effects.eject_casing(anim.point(rig.port), throw + body.velocity, basis)
	# three layers: the report, the working parts, and the sound rolling back
	audio.play("shot_%s%s" % [stats["sound"], "_s" if suppressed else ""], -3.0)
	audio.play("action", -9.0 if suppressed else -15.0)
	var indoors: = _arena != null and absf(body.position.x) < 8.0 and absf(body.position.z) < 8.0
	audio.play("tail", (-22.0 if suppressed else -10.0) + (5.0 if indoors else 0.0))
	_blast(anim.point(rig.muzzle), basis, suppressed)


# the blast kicks dust off the ground or a wall close to the muzzle
func _blast(muzzle: Vector3, aim: Basis, suppressed: bool) -> void:
	if suppressed or not perf.fancy or _rng.randf() > 0.5:
		return
	for way: Vector3 in [Vector3.DOWN, - aim.z, aim.x, - aim.x]:
		var ray: = PhysicsRayQueryParameters3D.create(muzzle, muzzle + way * (0.75 if way == Vector3.DOWN else 0.6), 1)
		var hit: = body.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			effects.puff(hit["position"], hit["normal"])
			return


func _on_dry_fire() -> void:
	_fire_latched = false
	audio.play("dry")
	anim.dry_click()
	hud.say("Click. Reload.", 1.4)


func _on_cue(name: String) -> void:
	if name == "check_done":
		hud.say("Magazine: %s" % weapon.magazine_estimate())
	else:
		audio.play(name)


func _on_action_started(action: int) -> void:
	if action != Weapon.Action.READY:
		audio.play("cloth", -10.0)


func _on_mode_changed(automatic: bool) -> void:
	audio.play("selector")
	hud.say("Full auto" if automatic else "Semi auto", 1.4)


func _on_target_hit(result: Dictionary, distance: float) -> void:
	var show: = Settings.flag("hit_markers")
	if show:
		audio.play("kill" if result["killed"] else "hit_marker", -6.0)
		hud.hit_marker(result, distance, true)


func _on_pressed(id: String) -> void:
	if hud.editing:
		_on_edit_button(id)
		return
	match id:
		"fire", "fire_left":
			if Settings.flag("fire_toggle") and weapon.automatic:
				_fire_latched = not _fire_latched
				_trigger_queued = _fire_latched
			else:
				_trigger_queued = true
		"point":
			_point_on = not _point_on if Settings.flag("point_toggle") else true
		"autorun":
			_autorun = not _autorun
			if _autorun and body.stance != PlayerBody.Stance.STAND:
				body.set_stance(PlayerBody.Stance.STAND)
		"ads":
			_point_on = false
			ads.wanted = not ads.wanted if Settings.flag("ads_toggle") else true
			if ads.wanted:
				weapon.cancel_inspect()
		"reload":
			weapon.reload()
		"check":
			weapon.check_magazine()
		"inspect":
			ads.wanted = false
			weapon.inspect()
		"mode":
			weapon.toggle_mode()
		"jump":
			body.jump()
		"crouch":
			body.set_stance(PlayerBody.Stance.STAND if body.stance == PlayerBody.Stance.CROUCH else PlayerBody.Stance.CROUCH)
		"prone":
			if body.sprinting and body.dive(view.yaw):
				_autorun = false
				audio.play("cloth", -2.0)
			else:
				body.set_stance(PlayerBody.Stance.STAND if body.stance == PlayerBody.Stance.PRONE else PlayerBody.Stance.PRONE)
		"lean_l", "lean_r":
			_press_lean(-1.0 if id == "lean_l" else 1.0)
		"breath":
			if Settings.flag("breath_toggle") and body.holding_breath:
				body.holding_breath = false
				audio.play("breath_out", -20.0)
			elif ads.amount > 0.5 and body.breath > 0.2:
				body.holding_breath = true
				audio.play("breath_in", -20.0)
		"zoom":
			scope.toggle_zoom()
			audio.play("selector")
		"light":
			_light_on = not _light_on
			audio.play("selector", -8.0)
		"reset":
			reset_range()
		"menu":
			open_menu()


func _on_released(id: String) -> void:
	if id == "ads" and not Settings.flag("ads_toggle"):
		ads.wanted = false
	elif id == "point" and not Settings.flag("point_toggle"):
		_point_on = false
	elif id == "free_lean" and not Settings.flag("peek_keep"):
		body.set_lean(0.0)
	elif id == "lean_l" or id == "lean_r":
		if not Settings.flag("lean_toggle"):
			body.set_lean(0.0)
		elif _lean_was_on and not _lean_dragged:
			body.set_lean(0.0)
	elif id == "breath" and body.holding_breath and not Settings.flag("breath_toggle"):
		body.holding_breath = false
		audio.play("breath_out", -20.0)


# A tap leans all the way. Holding the button and sliding sideways picks how far.
func _press_lean(side: float) -> void:
	_lean_dragged = false
	_lean_was_on = body.lean * side > 0.0
	if not _lean_was_on:
		body.set_lean(side)
	_lean_from = body.lean


func _on_slid(_id: String, travel: Vector2) -> void:
	if not _lean_dragged and absf(travel.x) < 24.0:
		return
	_lean_dragged = true
	body.set_lean(_lean_from + travel.x / 200.0)


func _on_edit_button(id: String) -> void:
	match id:
		"edit_minus":
			hud.resize_selected(-8.0)
		"edit_plus":
			hud.resize_selected(8.0)
		"edit_reset":
			hud.reset_layout()
		"edit_done":
			finish_edit_hud()


func open_menu() -> void:
	_fire_latched = false
	touch.release_all()
	touch.enabled = false
	menu.refresh()
	menu.visible = true
	hud.visible = false
	hud.editing = false
	get_tree().paused = true
	OS.low_processor_usage_mode = true


func resume() -> void:
	menu.set_started()
	menu.visible = false
	hud.visible = true
	hud.editing = false
	hud.queue_redraw()
	touch.enabled = true
	get_tree().paused = false
	OS.low_processor_usage_mode = false
	audio.play("ui")


func edit_hud() -> void:
	menu.visible = false
	hud.visible = true
	hud.editing = true
	hud.selected = ""
	hud.queue_redraw()
	touch.enabled = true


func finish_edit_hud() -> void:
	hud.editing = false
	touch.release_all()
	touch.enabled = false
	hud.visible = false
	menu.visible = true


func reset_range() -> void:
	world.reset_targets()
	effects.clear()
	projectiles.clear()
	hud.clear_hits()
	weapon.refill()
	hud.say("Targets reset, magazine full", 1.6)


func _on_setting(key: String) -> void:
	match key:
		"loadout":
			_equip()
		"fullscreen":
			if Settings.pc:
				_apply_window()
		"quality", "fps_cap", "auto_scale":
			_apply_quality()
		"volume":
			audio.set_volume(Settings.num("volume"))
		"speed_scale", "gravity_scale":
			_update_zero()
		"damage_scale":
			hits.damage_scale = Settings.num("damage_scale")


func _on_footstep(_height: float, loudness: float) -> void:
	var at: = body.global_position
	var surface: = "concrete" if absf(at.x) < 12.0 and at.z > -0.5 and at.z < 6.1 else "dirt"
	audio.play("step_%s%d" % [surface, _rng.randi_range(1, 3)], linear_to_db(loudness) - 3.0)


func _on_landed(speed: float) -> void:
	if speed > 1.5:
		audio.play("land", -4.0)


func _breathing_sounds(delta: float) -> void:
	if body.exertion < 0.45 or body.holding_breath:
		_breathing_timer = 0.0
		return
	_breathing_timer -= delta
	if _breathing_timer <= 0.0:
		_breathing_timer = lerpf(1.6, 0.9, body.exertion)
		_breathed_in = not _breathed_in
		audio.play("breath_in" if _breathed_in else "breath_out", lerpf(-33.0, -22.0, body.exertion))


func _update_hud(delta: float, trigger: bool) -> void:
	var ammo: = ""
	if Settings.flag("show_ammo"):
		ammo = "%d + %d  /  %d" % [weapon.magazine, 1 if weapon.chambered else 0, stats["mag"]]
	hud.status = {
			"title": stats["name"],
			"subtitle": "%s  ·  zero %d m" % [WeaponData.OPTICS[stats["optic"]], roundi(zero_distance)],
			"fps": perf.fps if Settings.flag("show_fps") and perf.fps > 0 else -1,
			"ammo": ammo,
			"mode": "AUTO" if weapon.automatic else "SEMI",
			"stance": body.stance,
			"lean": body.lean,
			"looking": view.free_held,
			"aiming": ads.wanted,
			"holding": body.holding_breath,
			"legs": body.leg_stamina,
			"arms": body.arm_stamina,
			"breath": body.breath,
			"reload": weapon.progress() if weapon.action == Weapon.Action.RELOAD else -1.0,
			"optic": anim.rig.optic,
			"zoomable": scope.has_zoom_steps(),
			"zoom": String.num(scope.magnification(), 2) + "x",
			"point": _point_on,
			"autorun": _autorun,
			"light": _light_on,
			"sprinting": body.sprinting,
			"firing": trigger,
			}
	hud.tick(delta)


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		open_menu()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud.editing:
			finish_edit_hud()
		elif menu.visible:
			resume()
		else:
			open_menu()


class SteadyBody extends PlayerBody:
	var _spent := false
	func simulate(delta: float, move: Vector2, sprint_requested: bool, aiming: float, yaw: float, weight: float) -> void:
		# no sprint again until the legs recover, so the gun stops flickering
		if leg_stamina < 0.06:
			_spent = true
		elif not sprint_requested and leg_stamina > 0.3:
			_spent = false
		super.simulate(delta, move, sprint_requested and not _spent, aiming, yaw, weight)


# the owner's team deathmatch map, built above the range; open spots at both team ends
const TDM_MAP := preload("res://art/tdm_map/map.gltf")
const MAP_HEIGHT := 40.0
const MIDDLE_PIECES := ["TDM_Ma", "TDM_Ma_1", "TDM_Map_14", "TDM_Map_15", "TDM_Map_16", "TDM_Map_17"]
const SPAWNS := Net.SPAWNS
const ARENA_LOW := Vector3(-31.6, MAP_HEIGHT, -39.6)
const ARENA_HIGH := Vector3(31.6, MAP_HEIGHT, 39.6)
const TEAM_NAMES := ["Green", "Tan", "Grey", "Black"]
var net: Net
var blood: BloodEffects
var _online := false
var _men := {}        # id -> {node, at, yaw, pitch, stance, lean}
var _arena: Node3D
var _net_label: Label
var _hp := 100
var _dead := false
var _kills := 0
var _slot := 0
var _shield := false
var _send := 0.0
var _score_label: Label
var _hurt_flash: ColorRect
var _hurt := 0.0
var _dummies: Array = []  # practice soldiers on the range


func _build_combat() -> void:
	blood = BloodEffects.new()
	add_child(blood)
	hits.soldier_hit.connect(_on_soldier_hit)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_hurt_flash = ColorRect.new()
	_hurt_flash.color = Color(0.5, 0.0, 0.0, 0.0)
	_hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hurt_flash)
	_add_dummy(Vector3(-4.0, 0.0, -9.0), 0.0, 0)
	_add_dummy(Vector3(5.0, 0.0, -18.0), 6.0, 0)
	_add_dummy(Vector3(3.0, 0.0, -12.0), 0.0, 1)
	_add_dummy(Vector3(-7.0, 0.0, -11.0), 0.0, 0)
	_dummies[-1]["light"] = true


# Range soldiers to shoot at: they stand, crouch or walk a line, and get back up.
func _add_dummy(at: Vector3, patrol: float, stance: int) -> void:
	var man := Soldier.create(lib, 1, {"weapon": _dummies.size() % 4, "optic": 2})
	add_child(man)
	var d := {"node": man, "home": at, "patrol": patrol, "stance": stance, "hp": 100, "down": 0.0, "phase": 0.0}
	man.set_meta("dummy", d)
	man.drive(1.0 / 60.0, at, PI, 0.0, stance, 0.0)
	_dummies.append(d)


func _drive_dummies(delta: float) -> void:
	for d in _dummies:
		var man: Soldier = d["node"]
		man.visible = not _online
		if _online:
			continue
		if not man.alive:
			d["down"] += delta
			if d["down"] > 6.0:
				d["hp"] = 100
				man.revive()
		var at: Vector3 = man.position
		var yaw := PI
		if man.alive:
			at = d["home"]
			if d["patrol"] > 0.0:
				d["phase"] = fmod(d["phase"] + delta * 1.4 / (d["patrol"] * 4.0), 1.0)
				var back: bool = d["phase"] > 0.5
				var u: float = (1.0 - d["phase"]) * 2.0 if back else d["phase"] * 2.0
				at.x += (u - 0.5) * 2.0 * d["patrol"]
				yaw = PI / 2.0 if back else -PI / 2.0
		man.drive(delta, at, yaw, 0.0, d["stance"], 0.0)
		man.set_light(d.get("light", false))


func _clear_range() -> void:
	blood.clear()
	for d in _dummies:
		d["hp"] = 100
		d["node"].revive()


func _on_soldier_hit(man: Soldier, zone: String, point: Vector3, direction: Vector3, damage: float) -> void:
	var lethal := zone == "head" or zone == "neck"
	for id in _men:
		if _men[id]["node"] == man and _men[id]["shield"]:
			hud.say("Spawn protected", 0.8)
			return
	blood.hit(point, direction, lethal)
	if Settings.flag("blood"):
		man.wound(point, direction)
	man.flinch(point, direction)
	audio.impact("flesh", point)
	if Settings.flag("hit_markers"):
		audio.play("hit_marker", -6.0)
	if man.has_meta("dummy"):
		var d: Dictionary = man.get_meta("dummy")
		var dealt: float = damage * float(Net.ZONE_DAMAGE[zone])
		d["hp"] -= dealt
		var died: bool = d["hp"] <= 0
		if died:
			man.die()
			d["down"] = 0.0
			blood.pool_under(man)
		if Settings.flag("hit_markers"):
			hud.hit_marker({"zone": zone.capitalize(), "damage": dealt, "killed": died},
					view.camera.global_position.distance_to(point), true)
		return
	for id in _men:
		if _men[id]["node"] == man:
			net.s_hit.rpc_id(1, id, zone, point, direction, damage)
			if Settings.flag("hit_markers"):
				hud.hit_marker({"zone": zone.capitalize(), "damage": 0.0, "killed": false},
						view.camera.global_position.distance_to(point), true)


func _build_net() -> void:
	net = Net.new()
	net.name = "Net"
	add_child(net)
	net.joined.connect(_on_joined)
	net.room_ready.connect(func(code: String):
		_net_label.text = "Room code: " + code
		hud.say("Room code: " + code, 10.0))
	net.failed.connect(_on_net_failed)
	net.closed.connect(_on_net_failed)
	net.player_added.connect(_add_man)
	net.player_removed.connect(_drop)
	net.moved.connect(_on_moved)
	net.shot_heard.connect(_on_shot_heard)
	net.damaged.connect(_on_damaged)
	net.killed.connect(_on_killed)
	net.respawned.connect(_on_respawned)
	net.shielded.connect(_on_shield)
	net.board.connect(_on_board)
	net.match_over.connect(_on_over)

	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	# top right corner, level with the title, in the same style as the menu
	var column := VBoxContainer.new()
	column.theme = menu.theme
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.offset_left = -600.0
	column.offset_right = -120.0
	column.offset_top = 36.0
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	layer.add_child(column)
	var open := _button(column, "PLAY ONLINE")
	var box := PanelContainer.new()
	box.visible = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.06, 0.065, 0.07)
	back.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", back)
	column.add_child(box)
	open.pressed.connect(func(): box.visible = not box.visible)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 8)
	box.add_child(panel)

	var time_pick := _choice(panel, ["3 minutes", "5 minutes", "10 minutes"], 1)
	var kill_pick := _choice(panel, ["First to 10", "First to 20", "First to 30"], 1)
	var mode_pick := _choice(panel, ["Normal damage", "One shot kills"], 0)
	var rules := func() -> Dictionary:
		return {"minutes": [3, 5, 10][time_pick.selected], "limit": [10, 20, 30][kill_pick.selected],
				"one_shot": mode_pick.selected == 1}
	_button(panel, "CREATE ROOM").pressed.connect(func():
		_leave()
		_net_label.text = "Making your room..."
		net.host_room(_my_info(), rules.call()))
	var room := _field(panel, "Friend's room code", _saved("code"))
	room.max_length = 8
	_button(panel, "JOIN WITH CODE").pressed.connect(func():
		_keep("code", room.text)
		_leave()
		var problem := net.join_room(room.text, _my_info())
		_net_label.text = problem if problem != "" else "Looking for the room...")
	_button(panel, "LEAVE").pressed.connect(_leave)
	# for someone who runs the dedicated server from the server folder
	var own := _button(panel, "Own server (optional)")
	var extra := VBoxContainer.new()
	extra.add_theme_constant_override("separation", 8)
	extra.visible = false
	panel.add_child(extra)
	own.pressed.connect(func(): extra.visible = not extra.visible)
	var address := _field(extra, "Server name", _saved("address"))
	var server_room := _field(extra, "Room word, same for both", _saved("room"))
	_button(extra, "JOIN SERVER").pressed.connect(func():
		_keep("address", address.text)
		_keep("room", server_room.text)
		_leave()
		var problem := net.join(address.text, server_room.text, _my_info(), rules.call())
		_net_label.text = problem if problem != "" else "Connecting... a sleeping server takes a minute")
	_net_label = Label.new()
	_net_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_label.custom_minimum_size = Vector2(450, 0)
	panel.add_child(_net_label)

	var top_layer := CanvasLayer.new()
	top_layer.layer = 5
	add_child(top_layer)
	_score_label = Label.new()
	_score_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 28)
	top_layer.add_child(_score_label)
	layer.visible = menu.visible
	menu.visibility_changed.connect(func(): layer.visible = menu.visible)


func _saved(key: String) -> String:
	var file := ConfigFile.new()
	file.load("user://online.cfg")
	return str(file.get_value("online", key, ""))


func _keep(key: String, value: String) -> void:
	var file := ConfigFile.new()
	file.load("user://online.cfg")
	file.set_value("online", key, value)
	file.save("user://online.cfg")


func _field(parent: Node, hint: String, text: String) -> LineEdit:
	var line := LineEdit.new()
	line.placeholder_text = hint
	line.text = text
	line.custom_minimum_size = Vector2(450, 64)
	parent.add_child(line)
	return line


func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(450, 64)
	parent.add_child(b)
	return b


func _choice(parent: Node, items: Array, start: int) -> OptionButton:
	var pick := OptionButton.new()
	for item in items:
		pick.add_item(item)
	pick.selected = start
	pick.custom_minimum_size = Vector2(450, 56)
	parent.add_child(pick)
	return pick


func _my_info() -> Dictionary:
	return {"loadout": WeaponData.clean(Settings.loadout)}


func _on_joined(players: Dictionary, room: String, slot: int, spot: int) -> void:
	if _arena != null and is_instance_valid(_arena):
		_arena.queue_free()
	_online = true
	_hp = 100
	_dead = false
	_kills = 0
	_slot = slot
	_shield = true
	_arena = Node3D.new()
	add_child(_arena)
	_build_arena()
	blood.clear()
	for id in players:
		_add_man(id, players[id])
	_respawn(spot)
	if not net.serving:
		_net_label.text = "In room " + (net.room_code if net.room_code != "" else room)
	resume()


func _set_bounds(arena: bool) -> void:
	menu.set_place(arena)
	body.bounds_low = ARENA_LOW if arena else Vector3(-28, 0, -300)
	body.bounds_high = ARENA_HIGH if arena else Vector3(28, 0, 12)


func _build_arena() -> void:
	_set_bounds(true)
	var map: Node3D = TDM_MAP.instantiate()
	map.position.y = MAP_HEIGHT
	# the old building in the middle (and its stairs) makes way for the mosque
	for piece in MIDDLE_PIECES:
		var old := map.find_child(piece, true, false)
		if old:
			old.free()
	_arena.add_child(map)
	var mosque := Mosque.create(lib)
	mosque.position.y = MAP_HEIGHT
	_arena.add_child(mosque)
	for part: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		part.create_trimesh_collision()
		for solid in part.find_children("*", "StaticBody3D", true, false):
			solid.set_meta("surface", "concrete")


# walk the map alone, or go back to the range
func _switch_map() -> void:
	if _online:
		return
	blood.clear()
	if _arena != null and is_instance_valid(_arena) and not _arena.is_queued_for_deletion():
		_arena.queue_free()
		_arena = null
		_set_bounds(false)
		body.position = SPAWN
		view.yaw = 0.0
	else:
		_arena = Node3D.new()
		add_child(_arena)
		_build_arena()
		body.position = SPAWNS[0]
		view.yaw = atan2(body.position.x, body.position.z)
	body.velocity = Vector3.ZERO
	view.pitch = 0.0
	resume()


func _respawn(spot: int) -> void:
	_hp = 100
	_dead = false
	body.position = SPAWNS[spot]
	body.set_stance(PlayerBody.Stance.STAND)
	body.velocity = Vector3.ZERO
	body.set_lean(0.0)
	view.yaw = atan2(body.position.x, body.position.z)
	view.pitch = 0.0
	weapon.refill()


func _leave() -> void:
	net.leave()
	for id in _men.keys():
		_drop(id)
	if _online:
		_arena.queue_free()
		_arena = null
		_set_bounds(false)
		body.position = SPAWN
		body.velocity = Vector3.ZERO
		blood.clear()
	_online = false
	_dead = false
	_score_label.text = ""


func _on_net_failed(message: String) -> void:
	_leave()
	_net_label.text = message
	hud.say(message, 4.0)


func _add_man(id: int, info: Dictionary) -> void:
	_drop(id)
	var loadout: Dictionary = info.get("loadout", {})
	# every player wears their own colour
	var slot := int(info.get("slot", 0))
	var man := Soldier.create(lib, slot, loadout)
	add_child(man)
	man.visible = false  # until we know where they are
	_men[id] = {"node": man, "at": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "stance": 0, "lean": 0.0, "seen": false, "slot": slot, "shield": false}


func _drop(id: int) -> void:
	if _men.has(id):
		_men[id]["node"].queue_free()
		_men.erase(id)


func _on_moved(id: int, at: Vector3, yaw: float, pitch: float, stance: int, lean: float, light: bool) -> void:
	if not _men.has(id):
		return
	var m: Dictionary = _men[id]
	m["node"].set_light(light)
	if not m["seen"]:
		m["seen"] = true
		m["node"].position = at
		m["node"].visible = true
	m["at"] = at
	m["yaw"] = yaw
	m["pitch"] = pitch
	m["stance"] = stance
	m["lean"] = lean


func _on_shot_heard(id: int, at: Vector3, sound: String) -> void:
	audio.play_at("shot_%s" % sound, at, -6.0, 1.0)
	if _men.has(id):
		_men[id]["node"].flash()


func _on_damaged(target: int, attacker: int, zone: String, point: Vector3, direction: Vector3, hp: int) -> void:
	var me := multiplayer.get_unique_id()
	if target == me:
		_hp = hp
		_hurt = 1.0
		audio.impact("flesh", view.camera.global_position)
		hud.say("HP %d" % hp, 1.0)
		return
	if attacker != me and _men.has(target):  # our own hits were already shown
		blood.hit(point, direction, zone == "head")
		if Settings.flag("blood"):
			_men[target]["node"].wound(point, direction)
		_men[target]["node"].flinch(point, direction)


func _on_killed(victim: int, killer: int, zone: String) -> void:
	var me := multiplayer.get_unique_id()
	if victim == me:
		_dead = true
		_hurt = 1.6
		_fire_latched = false
		ads.wanted = false
		body.set_stance(PlayerBody.Stance.PRONE)  # down on the ground until respawn
		hud.say("You were killed" + (" by a headshot" if zone == "head" else ""), 3.0)
		blood.pool(body.global_position + Vector3(0, 0.1, 0))
		return
	if _men.has(victim):
		var man: Soldier = _men[victim]["node"]
		man.die()
		blood.pool_under(man)
	if killer == me:
		hud.say("Kill" + (" · headshot" if zone == "head" else ""), 1.8)
		audio.play("kill", -6.0)


func _on_respawned(id: int, spot: int) -> void:
	if id == multiplayer.get_unique_id():
		_respawn(spot)
	elif _men.has(id):
		var m: Dictionary = _men[id]
		m["node"].revive()
		m["seen"] = false
		m["node"].visible = false


func _on_shield(id: int, on: bool) -> void:
	if id == multiplayer.get_unique_id():
		_shield = on
		if on:
			hud.say("Spawn protection", 2.0)
	elif _men.has(id):
		_men[id]["shield"] = on


func _net_tick(delta: float) -> void:
	_drive_dummies(delta)
	_hurt = move_toward(_hurt, 0.0, delta * (0.0 if _dead else 1.8))
	_hurt_flash.color.a = clampf(_hurt, 0.0, 1.0) * 0.42
	if not _online:
		return
	for id in _men:
		var m: Dictionary = _men[id]
		if not m["seen"]:
			continue
		var man: Soldier = m["node"]
		var at: Vector3 = man.position.lerp(m["at"], minf(1.0, delta * 14.0))
		man.drive(delta, at, m["yaw"], m["pitch"], m["stance"], m["lean"])
	_send += delta
	if _send >= 0.05 and not _dead:
		_send = 0.0
		net.s_state.rpc_id(1, body.position, view.aim_angles().y, view.aim_angles().x, body.stance, body.lean_amount, _light_on)


func _shoot_players() -> void:
	net.s_fire.rpc_id(1, view.camera.global_position, str(stats["sound"]))


func _on_board(scores: Dictionary, left: int, limit: int, _one_shot: bool) -> void:
	var me := multiplayer.get_unique_id()
	_kills = int(scores.get(me, 0))
	var others := ""
	for id in _men:
		others += "   %s %d" % [TEAM_NAMES[_men[id]["slot"] % 4], int(scores.get(id, 0))]
	var share := "Code %s   " % net.room_code if net.room_code != "" else ""
	_score_label.text = share + "%d:%02d   You (%s) %d%s   First to %d" % [left / 60, left % 60,
			TEAM_NAMES[_slot % 4], _kills, others, limit] + ("   PROTECTED" if _shield else "")


func _on_over(top: int) -> void:
	var word: String = "You win!" if top > 0 and _kills == top else "Match over"
	hud.say("%s Top score: %d. New round." % [word, top], 6.0)
	_kills = 0
