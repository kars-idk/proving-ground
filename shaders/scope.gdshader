// Magnified optic: picture from a second camera, etched reticle and eye-box shadow.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D scope_image : source_color, filter_linear;
uniform int reticle = 2;
uniform float tan_true = 0.06;
uniform float lens_radius = 0.0166;
uniform float eye_relief = 0.068;
uniform float aligned = 0.0;
uniform vec3 drops = vec3(0.0015, 0.003, 0.0048);
uniform float z_clip = 0.35;

varying vec3 eye_local;

void vertex() {
	eye_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	Z_CLIP_SCALE = z_clip;
}

float line_h(vec2 a, float y, float half_len, float width) {
	return step(abs(a.y - y), width) * step(abs(a.x), half_len);
}

float line_v(vec2 a, float x, float y0, float y1, float width) {
	return step(abs(a.x - x), width) * step(y0, a.y) * step(a.y, y1);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec2 a = p * tan_true;
	float px = max(fwidth(a.x), 0.00001);

	// Eye box: the visible circle slides with the eye and closes when the eye relief is wrong.
	vec2 offset = eye_local.xy / lens_radius;
	float relief = abs(eye_local.z - eye_relief);
	float radius = 1.22 - relief * 15.0;
	float window = 1.0 - smoothstep(radius - 0.16, radius + 0.04, length(p - offset * 1.5));
	window *= 1.0 - smoothstep(0.93, 1.0, r);

	vec3 picture = texture(scope_image, UV).rgb * (1.0 - 0.28 * r * r * r);
	float black = 0.0;
	float red = 0.0;
	if (reticle == 2) {
		float w = max(0.00018, px * 0.7);
		float chevron = min(segment(a, vec2(0.0), vec2(-0.0013, -0.0017)), segment(a, vec2(0.0), vec2(0.0013, -0.0017)));
		red = 1.0 - smoothstep(w, w + px, chevron);
		black += line_h(a, -drops.x - 0.0017, 0.0017, w) + line_h(a, -drops.y - 0.0019, 0.0013, w) + line_h(a, -drops.z - 0.0021, 0.0009, w);
		black += line_v(a, 0.0, -0.012, -drops.x - 0.0017, w * 0.8);
		black += line_h(a, 0.0, 1.0, w) * step(0.010, abs(a.x));
		black += line_v(a, 0.0, -1.0, -0.014, max(0.00045, px * 0.8));
	} else {
		float w = max(0.00009, px * 0.6);
		float thick = max(0.0008, px * 1.3);
		black += line_h(a, 0.0, 1.0, w) * step(0.0011, abs(a.x));
		black += line_v(a, 0.0, -1.0, -0.0011, w) + line_v(a, 0.0, 0.0011, 0.010, w);
		black += line_h(a, 0.0, 1.0, thick) * step(0.011, abs(a.x));
		black += line_v(a, 0.0, -1.0, -0.011, thick);
		for (int i = 1; i <= 4; i++) {
			float s = float(i) * 0.002;
			black += line_v(a, s, -0.0006, 0.0006, w) + line_v(a, -s, -0.0006, 0.0006, w) + line_h(a, -s, 0.0006, w);
		}
		float dot_r = max(0.00035, px * 1.8);
		red = 1.0 - smoothstep(dot_r, dot_r + px, length(a));
	}
	picture = mix(picture, vec3(0.012), clamp(black, 0.0, 1.0));
	picture = mix(picture, vec3(1.0, 0.13, 0.07), clamp(red, 0.0, 1.0));

	vec3 idle = vec3(0.012, 0.018, 0.028) + vec3(0.04, 0.07, 0.12) * pow(max(0.0, 1.0 - length(p - vec2(-0.35, 0.4))), 2.0);
	ALBEDO = mix(idle, picture * window, aligned);
}
