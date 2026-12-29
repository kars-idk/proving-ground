class_name MaterialLibrary
extends RefCounted


const TEX: = 256

const VIEW_Z_CLIP: = 0.35


const SPECS: Dictionary = {
	"alloy": [0.46, 0.7, "grain", 9.0, 0.5],
	"steel": [0.38, 0.85, "scratch", 9.0, 0.4],
	"bright": [0.28, 0.95, "scratch", 14.0, 0.3],
	"polymer": [0.7, 0.02, "grain", 14.0, 0.8],
	"rubber": [0.92, 0.0, "grain", 12.0, 1.0],
	"gunwood": [0.4, 0.0, "wood", 5.0, 0.4],
	"glove": [0.88, 0.0, "weave", 18.0, 1.0],
	"sleeve": [0.95, 0.0, "camo", 5.0, 0.6],
	"dark": [0.9, 0.0, "", 1.0, 0.0],
	"tritium": [0.5, 0.0, "", 1.0, 0.0],
	"brass": [0.32, 0.9, "scratch", 20.0, 0.2],
	"ground": [0.97, 0.0, "dirt", 0.45, 1.6],
	"concrete": [0.9, 0.0, "concrete", 0.7, 1.0],
	"plank": [0.82, 0.0, "wood", 0.9, 0.8],
	"paint_metal": [0.55, 0.45, "scratch", 2.0, 0.5],
	"corrugated": [0.55, 0.55, "corrugated", 1.0, 1.0],
	"sandbag": [0.98, 0.0, "weave", 6.0, 1.0],
	"tyre": [0.9, 0.0, "grain", 6.0, 1.0],
	"foliage": [1.0, 0.0, "camo", 0.8, 1.0],
	"bark": [0.95, 0.0, "wood", 1.5, 1.0],
	"paint": [0.75, 0.0, "concrete", 1.0, 0.3],
	"card": [0.95, 0.0, "grain", 3.0, 0.2],
	}

const VIEW_KEYS: Array = ["alloy", "steel", "bright", "polymer", "rubber", "gunwood", "glove", "sleeve", "dark", "tritium", "brass"]

var _cache: Dictionary = { }
var _albedo: Dictionary = { }
var _normal: Dictionary = { }


func get_material(key: String, viewmodel: = false) -> StandardMaterial3D:
	var id: = key + ("#v" if viewmodel else "")
	if _cache.has(id):
		return _cache[id]
	var spec: Array = SPECS[key]
	var m: = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = spec[0]
	m.metallic = spec[1]
	var tex_name: String = spec[2]
	if tex_name != "":
		_make_texture(tex_name)
		m.albedo_texture = _albedo[tex_name]
		m.normal_enabled = true
		m.normal_texture = _normal[tex_name]
		m.normal_scale = spec[4]
		m.uv1_triplanar = true
		m.uv1_world_triplanar = not (key in VIEW_KEYS)
		m.uv1_scale = Vector3.ONE * float(spec[3])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if key == "tritium":
		m.emission_enabled = true
		m.emission = Color(0.35, 1.0, 0.45)
		m.emission_energy_multiplier = 0.9
	if viewmodel:
		m.use_z_clip_scale = true
		m.z_clip_scale = VIEW_Z_CLIP
		m.disable_fog = true
	_cache[id] = m
	return m


func _noise(seed_value: int, frequency: float, octaves: int, cellular: = false) -> Image:
	var n: = FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	n.fractal_octaves = octaves
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img: = n.get_seamless_image(TEX, TEX)
	img.convert(Image.FORMAT_L8)
	return img


func _make_texture(name: String) -> void:
	if _albedo.has(name):
		return
	var a: = _noise(3, 0.02, 4)
	var b: = _noise(11, 0.16, 3)
	var da: = a.get_data()
	var db: = b.get_data()
	var cells: = PackedByteArray()
	if name == "dirt":
		cells = _noise(23, 0.07, 1, true).get_data()
	var height: = PackedByteArray()
	height.resize(TEX * TEX)
	var color: = PackedByteArray()
	color.resize(TEX * TEX * 3)
	var bump: = 3.0
	for y in TEX:
		for x in TEX:
			var i: = y * TEX + x
			var lo: = da[i] / 255.0 - 0.5
			var hi: = db[i] / 255.0 - 0.5
			var h: = 0.5
			var shade: = 0.9
			var tint: = Vector3.ONE
			match name:
				"grain":
					shade = 0.9 + hi * 0.14 + lo * 0.08
					h = 0.5 + hi * 0.5
					bump = 2.0
				"scratch":
					var s: = maxf(0.0, hi - 0.16)
					shade = 0.88 + lo * 0.16 + s * 0.9
					h = 0.5 + hi * 0.15
					bump = 1.5
				"concrete":
					var pit: = -0.35 if hi < -0.22 else 0.0
					shade = 0.86 + lo * 0.34 + hi * 0.14 + pit * 0.3
					h = 0.5 + lo * 0.3 + hi * 0.25 + pit
					bump = 4.0
				"dirt":
					var stone: = maxf(0.0, 0.28 - cells[i] / 255.0) * 2.2
					shade = 0.8 + lo * 0.36 + hi * 0.3 + stone * 0.35
					h = 0.4 + hi * 0.35 + stone * 0.7
					bump = 6.0
				"wood":
					var ring: = sin((float(y) / TEX * 11.0 + lo * 2.6) * TAU)
					var streak: float = db[(y * 7 % TEX) * TEX + x / 6] / 255.0 - 0.5
					shade = 0.86 + ring * 0.07 + streak * 0.3 + lo * 0.12
					h = 0.5 + streak * 0.3 + ring * 0.08
					bump = 2.0
				"weave":
					var weave: = sin(x * PI / 3.2) * sin(y * PI / 3.2)
					shade = 0.88 + weave * 0.1 + lo * 0.12
					h = 0.5 + weave * 0.3
					bump = 2.5
				"camo":
					var weave2: = sin(x * PI / 3.2) * sin(y * PI / 3.2)
					if lo > 0.08:
						shade = 0.96
						tint = Vector3(1.06, 1.02, 0.86)
					elif lo < -0.08:
						shade = 0.62
					else:
						shade = 0.82
						tint = Vector3(0.92, 1.0, 0.88)
					if hi > 0.22:
						shade *= 0.72
					h = 0.5 + weave2 * 0.25 + lo * 0.3
					bump = 2.0
				"corrugated":
					var fold: = sin(float(x) / TEX * 8.0 * TAU)
					var rust: = maxf(0.0, lo - 0.14) * 1.6
					shade = 0.88 + fold * 0.05 - rust * 0.4 + hi * 0.06
					tint = Vector3(1.0 + rust * 0.5, 1.0 - rust * 0.1, 1.0 - rust * 0.5)
					h = 0.5 + fold * 0.45
					bump = 8.0
			height[i] = clampi(int(h * 255.0), 0, 255)
			color[i * 3] = clampi(int(shade * tint.x * 255.0), 0, 255)
			color[i * 3 + 1] = clampi(int(shade * tint.y * 255.0), 0, 255)
			color[i * 3 + 2] = clampi(int(shade * tint.z * 255.0), 0, 255)
	var albedo: = Image.create_from_data(TEX, TEX, false, Image.FORMAT_RGB8, color)
	albedo.generate_mipmaps()
	var normal: = Image.create_from_data(TEX, TEX, false, Image.FORMAT_L8, height)
	normal.bump_map_to_normal_map(bump)
	normal.generate_mipmaps()
	_albedo[name] = ImageTexture.create_from_image(albedo)
	_normal[name] = ImageTexture.create_from_image(normal)
