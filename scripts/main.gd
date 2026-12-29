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
var _heat: float = 0.0
var _smoke: CPUParticles3D
var _burst: int = 0
var _quiet: float = 10.0
var _scope_shader: Shader
var _fire_latched: = false
var _lean_from: = 0.0
var _lean_dragged: = false
var _lean_was_on: = false


func _ready() -> void:
	get_tree().quit_on_go_back = false
	_build_world()
	_build_smoke()
	_grade()
	_build_interface()
	_connect_signals()
	_build_net()
	_equip()
	audio.set_volume(Settings.num("volume"))
	hits.damage_scale = Settings.num("damage_scale")
	perf.apply(get_viewport(), world, scope)

	effects.muzzle_flash(false)
	effects.impact(Vector3(0.4, 0.03, -1.5), Vector3.UP, "steel", Vector3.FORWARD, true)
	effects.eject_casing(Vector3(0.3, 1.5, 0.3), Vector3.ZERO, Basis.IDENTITY)
	menu.visible = true
	hud.visible = false
	touch.enabled = false


func _grade() -> void:
	var env: Environment = world.environment
	if env:
		env.ambient_light_energy = 0.85
		env.adjustment_enabled = true
		env.adjustment_brightness = 0.95
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 0.65
	var shade: Gradient = Gradient.new()
	shade.set_color(0, Color(0, 0, 0, 0))
	shade.set_color(1, Color(0, 0, 0, 0.62))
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
	if _scope_shader == null:
		_scope_shader = Shader.new()
		var code: String = scope.SCOPE_SHADER.code
		code = code.replace("uniform float aligned", "uniform vec2 shift = vec2(0.0);\nuniform float aligned")
		code = code.replace("vec2 a = p * tan_true;", "vec2 a = p * tan_true - shift;")
		# a kick only shades the very rim of the glass, it never blacks out the picture
		code = code.replace("float radius = 1.22 - relief * 15.0;", "float radius = 1.34 - relief * 3.0;")
		code = code.replace("length(p - offset * 1.5)", "length(p - clamp(offset, vec2(-0.6), vec2(0.6)) * 0.4)")
		_scope_shader.code = code
	if scope.material.shader != _scope_shader:
		scope.material.shader = _scope_shader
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
	zero_distance = 100.0 if rig.optic in [WeaponData.PRISM, WeaponData.VARIABLE] else 50.0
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
	view.free_held = touch.is_held("look")
	_look(delta)
	_move(delta, trigger)
	var busy: = weapon.action != Weapon.Action.READY
	var walled: = _obstruction > WALL_BLOCK
	ads.update(delta, stats["ads_time"], not busy and not body.sprinting and not walled)
	if walled and (_trigger_queued or (trigger and _quiet > 0.6)):
		hud.say("Too close to the wall", 0.8)
	if body.holding_breath and ads.amount < 0.5:
		body.holding_breath = false
	weapon.update(delta, trigger, _trigger_queued, body.sprinting or walled)
	_trigger_queued = false
	view.update(delta, body, Settings.num("head_bob"), ads.fov(Settings.num("hip_fov"), anim.rig.optic))
	_pose_rifle(delta, trigger)
	anim.zoom = scope.magnification()
	scope.update(anim, view.camera, ads.eased())
	_steady_scope()
	_quiet += delta
	_net_tick(delta)
	_smoke.global_position = anim.point(anim.rig.muzzle)
	_smoke.emitting = _burst >= 5 and _quiet < 1.0
	_smoke.gravity = Vector3(0.0, 1.5 if _quiet > 0.15 else 0.2, 0.0)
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
	_haze_rect.visible = haze > 0.02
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
	var sprint: = touch.sprint and not trigger and not ads.wanted
	body.simulate(delta, touch.move, sprint, ads.amount, view.yaw, stats["weight"])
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
	var hip: = lerpf(1.12, 1.0, ads.eased())
	var tired: = 1.0 + (1.0 - body.arm_stamina) * 0.35

	var opening: float = RecoilMotion.climb_at(stats["name"], shot_number)
	var climb: = deg_to_rad(stats["climb"]) * opening * stance * hip * tired * strength * _rng.randf_range(0.97, 1.03)
	var step: float = RecoilMotion.path(stats["name"], shot_number + 1) - RecoilMotion.path(stats["name"], shot_number)
	var wander: float = step * stats["side"] / 0.19 + stats["drift"] * 0.15
	var side: = deg_to_rad(wander) * stance * hip * tired * strength
	var shake: float = Settings.num("camera_recoil") * strength * stats["flip"] / 1.3 * CAMERA_SHAKE
	var roll: = _rng.randf_range(0.7, 1.5) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var punch: = Vector3(_rng.randf_range(1.2, 1.55), _rng.randf_range(-0.25, 0.25), roll * 0.4) * shake
	var calm: float = 1.0 / sqrt(scope.magnification()) if ads.eased() > 0.5 else 1.0
	climb *= calm
	side *= calm
	punch *= calm * calm
	view.add_recoil(climb, side, RECOVERY_SHARE, punch, weapon.shot_interval())

	var rig: = anim.rig
	var basis: = anim.sight_basis()
	var direction: = basis * Vector3(0.0, sin(zero_angle), - cos(zero_angle))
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
	var throw: = basis * Vector3(_rng.randf_range(2.8, 3.8), _rng.randf_range(1.2, 2.1), _rng.randf_range(0.3, 0.9))
	effects.eject_casing(anim.point(rig.port), throw + body.velocity, basis)
	audio.play("shot_%s%s" % [stats["sound"], "_s" if suppressed else ""], -3.0)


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
		"ads":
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
			body.set_stance(PlayerBody.Stance.STAND if body.stance == PlayerBody.Stance.PRONE else PlayerBody.Stance.PRONE)
		"lean_l", "lean_r":
			_press_lean(-1.0 if id == "lean_l" else 1.0)
		"breath":
			if Settings.flag("breath_toggle") and body.holding_breath:
				body.holding_breath = false
				audio.play("breath_out", -9.0)
			elif ads.amount > 0.5 and body.breath > 0.2:
				body.holding_breath = true
				audio.play("breath_in", -9.0)
		"zoom":
			scope.toggle_zoom()
			audio.play("selector")
		"reset":
			reset_range()
		"menu":
			open_menu()


func _on_released(id: String) -> void:
	if id == "ads" and not Settings.flag("ads_toggle"):
		ads.wanted = false
	elif id == "lean_l" or id == "lean_r":
		if not Settings.flag("lean_toggle"):
			body.set_lean(0.0)
		elif _lean_was_on and not _lean_dragged:
			body.set_lean(0.0)
	elif id == "breath" and body.holding_breath and not Settings.flag("breath_toggle"):
		body.holding_breath = false
		audio.play("breath_out", -9.0)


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
		"quality", "fps_cap", "auto_scale":
			perf.apply(get_viewport(), world, scope)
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
		audio.play("breath_in" if _breathed_in else "breath_out", lerpf(-20.0, -9.0, body.exertion))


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
			"zoom": "%dx" % roundi(scope.magnification()),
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


const PORT := 24567
const SPAWNS := [Vector3(-15, 40.1, 0), Vector3(15, 40.1, -30), Vector3(15, 40.1, 0), Vector3(-15, 40.1, -30)]
var _online := false
var _avatars := {}
var _arena: Node3D
var _net_label: Label
var _hp := 100
var _kills := 0
var _send := 0.0
var _scores := {}
var _limit := 20
var _minutes := 5
var _one_shot := false
var _ends_at := 0
var _clock := 0.0
var _score_label: Label


func _build_net() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	# top right corner, level with the title, in the same style as the menu
	var column := VBoxContainer.new()
	column.theme = menu.theme
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.offset_left = -480.0
	column.offset_right = -120.0
	column.offset_top = 36.0
	layer.add_child(column)
	var box := PanelContainer.new()
	box.visible = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.06, 0.065, 0.07)
	back.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", back)
	var panel := VBoxContainer.new()
	var open := _button(column, "MULTIPLAYER")
	open.pressed.connect(func(): box.visible = not box.visible)
	column.add_child(box)
	box.add_child(panel)
	var ip := LineEdit.new()
	ip.placeholder_text = "Host IP"
	ip.custom_minimum_size = Vector2(360, 70)
	panel.add_child(ip)
	var time_pick := _choice(panel, ["3 minutes", "5 minutes", "10 minutes"], 1)
	var kill_pick := _choice(panel, ["First to 10", "First to 20", "First to 30"], 1)
	var mode_pick := _choice(panel, ["Normal damage", "One shot kills"], 0)
	_button(panel, "HOST").pressed.connect(func():
		_minutes = [3, 5, 10][time_pick.selected]
		_limit = [10, 20, 30][kill_pick.selected]
		_one_shot = mode_pick.selected == 1
		_host())
	var top_layer := CanvasLayer.new()
	top_layer.layer = 5
	add_child(top_layer)
	_score_label = Label.new()
	_score_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 28)
	top_layer.add_child(_score_label)
	_button(panel, "JOIN").pressed.connect(func(): _join(ip.text.strip_edges()))
	_button(panel, "LEAVE").pressed.connect(_leave)
	_net_label = Label.new()
	panel.add_child(_net_label)
	layer.visible = menu.visible
	menu.visibility_changed.connect(func(): layer.visible = menu.visible)
	multiplayer.connected_to_server.connect(_enter_arena)
	multiplayer.connection_failed.connect(func(): _net_label.text = "Could not connect")
	multiplayer.server_disconnected.connect(_leave)
	multiplayer.peer_disconnected.connect(_drop)


func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 70)
	parent.add_child(b)
	return b


func _choice(parent: Node, items: Array, start: int) -> OptionButton:
	var pick := OptionButton.new()
	for item in items:
		pick.add_item(item)
	pick.selected = start
	pick.custom_minimum_size = Vector2(360, 60)
	parent.add_child(pick)
	return pick


func _host() -> void:
	_leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 7) != OK:
		_net_label.text = "Could not host"
		return
	multiplayer.multiplayer_peer = peer
	var mine := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.") or a.begins_with("10.") or a.begins_with("172.") or a.begins_with("100."):
			mine.append(a)
	_net_label.text = "Your IP: " + ", ".join(mine)
	_enter_arena()
	hud.say("Hosting. IP: " + ", ".join(mine), 8.0)


func _join(address: String) -> void:
	_leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT) != OK:
		_net_label.text = "Bad IP"
		return
	multiplayer.multiplayer_peer = peer
	_net_label.text = "Connecting..."


func _leave() -> void:
	multiplayer.multiplayer_peer = null
	for id in _avatars.keys():
		_drop(id)
	if _online:
		_arena.queue_free()
		body.position = Vector3(0, 0.1, 0)
	_online = false
	_score_label.text = ""


func _drop(id: int) -> void:
	if _avatars.has(id):
		_avatars[id].queue_free()
		_avatars.erase(id)


func _enter_arena() -> void:
	_online = true
	_hp = 100
	_kills = 0
	_scores = {}
	_ends_at = Time.get_ticks_msec() + _minutes * 60000
	_arena = Node3D.new()
	add_child(_arena)
	_block(Vector3(0, 39.75, -15), Vector3(36, 0.5, 36), Color(0.28, 0.28, 0.27))
	for side in [-1.0, 1.0]:
		_block(Vector3(18.0 * side, 41.75, -15), Vector3(0.5, 3.5, 36), Color(0.4, 0.38, 0.34))
		_block(Vector3(0, 41.75, -15 + 18.0 * side), Vector3(36, 3.5, 0.5), Color(0.4, 0.38, 0.34))
		_block(Vector3(8.0 * side, 41.0, -8), Vector3(5, 2, 0.6), Color(0.3, 0.34, 0.25))
		_block(Vector3(8.0 * side, 41.0, -22), Vector3(0.6, 2, 5), Color(0.3, 0.34, 0.25))
		_block(Vector3(3.0 * side, 40.55, -15 - 6.0 * side), Vector3(1.4, 1.1, 1.4), Color(0.35, 0.25, 0.15))
	_block(Vector3(0, 41.25, -15), Vector3(4, 2.5, 4), Color(0.25, 0.27, 0.3))
	_respawn()
	resume()


func _block(at: Vector3, size: Vector3, color: Color) -> void:
	var solid := StaticBody3D.new()
	solid.position = at
	solid.set_meta("surface", "concrete")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	solid.add_child(shape)
	var cube := BoxMesh.new()
	cube.size = size
	_mesh(solid, cube, color)
	_arena.add_child(solid)


func _mesh(parent: Node, mesh: Mesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	node.material_override = skin
	parent.add_child(node)
	return node


func _respawn() -> void:
	_hp = 100
	body.position = SPAWNS[randi() % SPAWNS.size()]
	body.velocity = Vector3.ZERO


func _net_tick(delta: float) -> void:
	if not _online:
		return
	_send += delta
	_clock += delta
	if multiplayer.is_server() and _clock >= 1.0:
		_clock = 0.0
		if Time.get_ticks_msec() >= _ends_at:
			_end_match()
		_send_board()
	if _send >= 0.05 and multiplayer.get_peers().size() > 0:
		_send = 0.0
		_state.rpc(body.position, view.aim_angles().y, body.stance)


@rpc("any_peer", "unreliable_ordered")
func _state(at: Vector3, yaw: float, stance: int) -> void:
	if not _online:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _avatars.has(id):
		var man := Node3D.new()
		var torso := CapsuleMesh.new()
		torso.radius = 0.28
		torso.height = 1.55
		_mesh(man, torso, Color(0.22, 0.27, 0.18)).position.y = 0.78
		var head := SphereMesh.new()
		head.radius = 0.15
		head.height = 0.3
		_mesh(man, head, Color(0.75, 0.55, 0.42)).position.y = 1.67
		var gun := BoxMesh.new()
		gun.size = Vector3(0.08, 0.12, 0.75)
		_mesh(man, gun, Color(0.05, 0.05, 0.05)).position = Vector3(0.18, 1.3, -0.45)
		add_child(man)
		man.position = at
		_avatars[id] = man
	var other: Node3D = _avatars[id]
	other.position = other.position.lerp(at, 0.6)
	other.rotation.y = yaw
	other.scale.y = PlayerBody.HEIGHT[stance] / 1.8


func _shoot_players() -> void:
	_bang.rpc(view.camera.global_position)
	var from: Vector3 = view.camera.global_position
	var to: Vector3 = from - anim.sight_basis().z * 80.0
	for id in _avatars:
		var man: Node3D = _avatars[id]
		var top: float = 1.8 * man.scale.y
		var near := Geometry3D.get_closest_points_between_segments(from, to, man.position + Vector3(0, 0.2, 0), man.position + Vector3(0, top - 0.1, 0))
		if near[0].distance_to(near[1]) > 0.3:
			continue
		var wall := PhysicsRayQueryParameters3D.create(from, near[0], 1)
		if body.get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			_hurt.rpc_id(id, 100 if _one_shot or near[1].y > man.position.y + top - 0.35 else 34)
			hud.say("Hit", 0.4)


@rpc("any_peer", "unreliable")
func _bang(at: Vector3) -> void:
	if _online:
		audio.play_at("shot_%s" % stats["sound"], at, -6.0, 1.0)


@rpc("any_peer", "reliable")
func _hurt(damage: int) -> void:
	if not _online:
		return
	_hp -= damage
	if _hp > 0:
		hud.say("HP %d" % _hp, 1.0)
		return
	_report.rpc_id(1, multiplayer.get_remote_sender_id())
	hud.say("You died", 1.5)
	_respawn()


@rpc("any_peer", "call_local", "reliable")
func _report(killer: int) -> void:
	if not multiplayer.is_server():
		return
	_scores[killer] = int(_scores.get(killer, 0)) + 1
	_send_board()
	if _scores[killer] >= _limit:
		_end_match()


func _send_board() -> void:
	var left: int = maxi(0, int((_ends_at - Time.get_ticks_msec()) / 1000.0))
	_board.rpc(_scores, left, _limit, _one_shot)


@rpc("authority", "call_local", "reliable")
func _board(scores: Dictionary, left: int, limit: int, one_shot: bool) -> void:
	if not _online:
		return
	_one_shot = one_shot
	var me: int = multiplayer.get_unique_id()
	var mine: int = int(scores.get(me, 0))
	if mine > _kills:
		hud.say("Kill!", 1.5)
	_kills = mine
	var best: int = 0
	for id in scores:
		if id != me:
			best = maxi(best, int(scores[id]))
	_score_label.text = "%d:%02d   You %d   Best enemy %d   First to %d" % [left / 60, left % 60, mine, best, limit]


func _end_match() -> void:
	var top: int = 0
	for id in _scores:
		top = maxi(top, int(_scores[id]))
	_over.rpc(top)
	_scores = {}
	_ends_at = Time.get_ticks_msec() + _minutes * 60000


@rpc("authority", "call_local", "reliable")
func _over(top: int) -> void:
	if not _online:
		return
	var word: String = "You win!" if top > 0 and _kills == top else "Match over"
	hud.say("%s Top score: %d. New round." % [word, top], 6.0)
	_kills = 0
	_respawn()
