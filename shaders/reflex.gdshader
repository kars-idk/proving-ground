// Collimated reticle for red dot and holographic sights: it sits at infinity along the sight axis.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform int reticle = 0;
uniform float round_lens = 1.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.16, 0.10);
uniform float z_clip = 0.35;

varying vec3 local_pos;
varying vec3 eye_local;

void vertex() {
	local_pos = VERTEX;
	eye_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	Z_CLIP_SCALE = z_clip;
}

float stroke(float d, float width, float soft) {
	return 1.0 - smoothstep(width - soft, width + soft, d);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = round_lens > 0.5 ? length(p) : max(abs(p.x), abs(p.y));
	if (edge > 1.0) {
		discard;
	}
	vec3 d = normalize(local_pos - eye_local);
	vec2 a = d.xy / -d.z;
	float r = length(a);
	float soft = max(fwidth(a.x) * 0.8, 0.00012);
	float lit = 0.0;
	if (reticle == 0) {
		lit = stroke(r, 0.0017, soft) + 0.30 * exp(-r * r / (0.0042 * 0.0042));
	} else {
		lit = stroke(r, 0.0011, soft);
		lit += stroke(abs(r - 0.0105), 0.0006, soft);
		if (abs(a.y) < 0.0007 && abs(a.x) > 0.0105 && abs(a.x) < 0.0142) {
			lit += 1.0;
		}
		if (abs(a.x) < 0.0007 && a.y < -0.0105 && a.y > -0.0142) {
			lit += 1.0;
		}
		lit += 0.18 * exp(-r * r / (0.008 * 0.008));
	}
	lit = clamp(lit, 0.0, 1.0);
	vec3 glass = mix(vec3(0.16, 0.24, 0.34), vec3(0.45, 0.30, 0.22), clamp(edge * 1.2 - 0.3, 0.0, 1.0));
	float haze = 0.05 + 0.20 * smoothstep(0.82, 1.0, edge);
	ALBEDO = mix(glass, glow_color * 1.35, lit);
	ALPHA = mix(haze, 1.0, lit);
}
