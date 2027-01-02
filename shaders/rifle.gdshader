// The imported 416: colour (with baked contact shading) in the vertex colours,
// roughness and metallic in UV2, the author's surface relief in the normal map.
shader_type spatial;
render_mode cull_back, fog_disabled;

uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 0.0;
uniform float z_clip = 0.35;
// the range has no reflections, so dark metal would read as flat black: paint in the
// sheen that the author's studio renders get from their lights
uniform vec3 sky : source_color = vec3(0.56, 0.63, 0.72);
uniform vec3 ground : source_color = vec3(0.22, 0.20, 0.17);
uniform float sheen = 0.55;
uniform float lift = 1.7;

uniform float thermal_warm = 0.0;

void vertex() {
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	ALBEDO = COLOR.rgb * lift;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y * 0.4;
	vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirror = mix(0.035, 0.11, UV2.y) + pow(1.0 - facing, 4.0) * 0.5;
	EMISSION = mix(ground, sky, smoothstep(-0.35, 0.75, bounce.y)) * mirror * (1.0 - UV2.x * 0.65) * sheen
			* clamp(dot(COLOR.rgb, vec3(12.0)), 0.25, 1.0);
	// seen through the thermal sight (only its camera draws layers 1 and 11 alone), a person glows
	if (CAMERA_VISIBLE_LAYERS == 1025u && thermal_warm > 0.5) {
		ALBEDO = vec3(1.0);
		EMISSION = vec3(1.4);
	}
	if (normal_depth > 0.0) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
