class_name AudioController
extends Node



const FLAT: Dictionary = {
	"shot_kestrel": 20, "shot_shrike": 20, "shot_osprey": 18,
	"shot_kestrel_s": 10, "shot_hk416": 20, "shot_hk416_s": 10, "shot_shrike_s": 10, "shot_osprey_s": 10,
	"tail": 10, "action": 6, "dry": 2, "selector": 2, "mag_out": 1, "mag_in": 1, "bolt_back": 1, "bolt_release": 1,
	"hit_marker": 4, "kill": 2, "ui": 2, "breath_in": 1, "breath_out": 1, "cloth": 2, "land": 1,
	"step_concrete1": 2, "step_concrete2": 2, "step_concrete3": 2,
	"step_dirt1": 2, "step_dirt2": 2, "step_dirt3": 2,
	}
const WORLD: Dictionary = {
	"hit_steel": 26.0, "hit_metal": 12.0, "hit_wood": 7.0, "hit_concrete": 8.0, "hit_dirt": 6.0,
	"shot_hk416": 40.0, "shot_kestrel": 40.0, "shot_shrike": 40.0, "shot_osprey": 45.0,
	"shot_hk416_s": 9.0, "shot_kestrel_s": 9.0, "shot_shrike_s": 9.0, "shot_osprey_s": 10.0,
	"hit_flesh": 6.0, "hit_paper": 4.0, "hit_dummy": 7.0, "ricochet": 12.0, "casing": 1.4,
	}
const VOICES: = 18

var _flat: Dictionary = { }
var _world_streams: Dictionary = { }
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice: = 0
var _queue: Array = []
var _rng: = RandomNumberGenerator.new()


func _ready() -> void:
	for name in FLAT:
		var randomizer: = AudioStreamRandomizer.new()
		randomizer.add_stream(-1, load("res://audio/%s.wav" % name))
		randomizer.random_pitch_semitones = 0.35
		var player: = AudioStreamPlayer.new()
		player.stream = randomizer
		player.max_polyphony = FLAT[name]
		add_child(player)
		_flat[name] = player
	for name in WORLD:
		_world_streams[name] = load("res://audio/%s.wav" % name)
	for i in VOICES:
		var voice: = AudioStreamPlayer3D.new()
		voice.max_distance = 700.0
		add_child(voice)
		_voices.append(voice)
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter: = AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.8
		AudioServer.add_bus_effect(0, limiter)


func set_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))


func play(name: String, volume_db: = 0.0) -> void:
	var player: AudioStreamPlayer = _flat[name]
	player.volume_db = volume_db
	player.play()


func play_at(name: String, position: Vector3, volume_db: = 0.0, pitch: = 1.0) -> void:
	var listener: = get_viewport().get_camera_3d()
	var delay: = 0.0
	if listener:
		delay = listener.global_position.distance_to(position) / Ballistics.SOUND_SPEED
	_queue.append([delay, name, position, volume_db, pitch])


func impact(surface: String, point: Vector3) -> void:
	var name: = "hit_" + surface
	if not WORLD.has(name):
		name = "hit_concrete"
	play_at(name, point, 0.0, _rng.randf_range(0.93, 1.07))


func update(delta: float) -> void:
	var i: = 0
	while i < _queue.size():
		var entry: Array = _queue[i]
		entry[0] -= delta
		if entry[0] <= 0.0:
			_start(entry[1], entry[2], entry[3], entry[4])
			_queue.remove_at(i)
		else:
			i += 1


func _start(name: String, position: Vector3, volume_db: float, pitch: float) -> void:
	var voice: = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _world_streams[name]
	voice.unit_size = WORLD[name]
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.global_position = position
	voice.play()
