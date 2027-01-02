// Magnified optic: picture from a second camera, etched reticle and eye-box shadow.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D scope_image : source_color, filter_linear;
uniform int reticle = 2;
uniform float tan_true = 0.06;
uniform float lens_radius = 0.0166;
uniform float aligned = 0.0;
uniform vec3 drops = vec3(0.0015, 0.003, 0.0048);
uniform float z_clip = 0.35;
// where the reticle sits against the middle of the picture, as tangents
uniform vec2 shift = vec2(0.0);
// how far the eye is from the middle of the eye box (sway, turning, recoil) and how far
// it is from the right distance; both only ever shade an edge, never the whole picture
uniform vec2 eyebox = vec2(0.0);
uniform float squeeze = 0.0;
uniform float thermal = 0.0;

void vertex() {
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
	// a: true angles (used by marks that measure range); b: the same size at any power
	vec2 a = p * tan_true - shift;
	vec2 b = (p - shift / tan_true) * 0.05;
	float px = max(fwidth(p.x) * tan_true, 0.00001);
	float bx = max(fwidth(p.x) * 0.05, 0.00001);

	vec3 picture = texture(scope_image, UV).rgb * (1.0 - 0.28 * r * r * r);
	if (thermal > 0.5) {
		float heat = dot(picture, vec3(0.3, 0.6, 0.1));
		float grain = fract(sin(dot(floor(UV * 240.0) + floor(TIME * 20.0), vec2(12.9, 78.2))) * 43758.5);
		float hot = smoothstep(0.86, 0.97, heat);
		picture = vec3(0.86, 1.0, 0.9) * (mix(0.06 + heat * 0.34, 0.97, hot) + (grain - 0.5) * 0.04);
	}
	float black = 0.0;
	float red = 0.0;
	vec3 lit = vec3(1.0, 0.13, 0.07);
	if (reticle == 2) {            // prism: chevron with drop marks
		float w = max(0.00018, px * 0.7);
		float chevron = min(segment(a, vec2(0.0), vec2(-0.0013, -0.0017)), segment(a, vec2(0.0), vec2(0.0013, -0.0017)));
		red = 1.0 - smoothstep(w, w + px, chevron);
		black += line_h(a, -drops.x - 0.0017, 0.0017, w) + line_h(a, -drops.y - 0.0019, 0.0013, w) + line_h(a, -drops.z - 0.0021, 0.0009, w);
		black += line_v(a, 0.0, -0.012, -drops.x - 0.0017, w * 0.8);
		black += line_h(a, 0.0, 1.0, w) * step(0.010, abs(a.x));
		black += line_v(a, 0.0, -1.0, -0.014, max(0.00045, px * 0.8));
	} else if (reticle == 3) {     // mil crosshair with a lit centre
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
	} else if (reticle == 4) {     // broken ring and dot
		float w = max(0.00042, bx * 0.9);
		float ring = abs(length(b) - 0.0072);
		red = (1.0 - smoothstep(w, w + bx, ring)) * step(-0.0036, b.y);
		red += 1.0 - smoothstep(0.0008, 0.0008 + bx, length(b));
		black += line_h(b, 0.0, 1.0, w) * step(0.011, abs(b.x));
		black += line_v(b, 0.0, -1.0, -0.0105, w * 1.3);
	} else if (reticle == 5) {     // small lit ring, fine cross, drop ticks
		float w = max(0.00014, bx * 0.6);
		red = 1.0 - smoothstep(w * 2.0, w * 2.0 + bx, abs(length(b) - 0.0029));
		red += 1.0 - smoothstep(0.00045, 0.00045 + bx, length(b));
		black += line_h(b, 0.0, 1.0, w) * step(0.0055, abs(b.x));
		black += line_v(b, 0.0, -1.0, -0.0055, w);
		black += line_h(b, 0.0, 1.0, w * 4.0) * step(0.022, abs(b.x));
		for (int i = 1; i <= 3; i++) {
			black += line_h(b, -0.0055 - float(i) * 0.0042, 0.0028 - float(i) * 0.0005, w);
		}
	} else if (reticle == 6) {     // lit cross with a hold-over tree
		float w = max(0.00012, bx * 0.6);
		float inner = step(max(abs(b.x), abs(b.y)), 0.016);
		red = (line_h(b, 0.0, 0.016, w) * step(0.0007, abs(b.x)) + line_v(b, 0.0, -0.016, 0.016, w) * step(0.0007, abs(b.y))) * inner;
		red += 1.0 - smoothstep(0.00032, 0.00032 + bx, length(b));
		black += line_h(b, 0.0, 1.0, w * 4.5) * step(0.018, abs(b.x));
		black += line_v(b, 0.0, -1.0, -0.027, w * 4.5);
		for (int i = 1; i <= 5; i++) {
			float s = float(i) * 0.0032;
			red += line_v(b, s, -0.0007, 0.0007, w) + line_v(b, -s, -0.0007, 0.0007, w);
			red += line_h(b, -s, 0.0008, w);
			// wind dots either side of each drop line
			for (int k = 1; k <= i && k <= 3; k++) {
				black += 1.0 - smoothstep(0.00022, 0.00022 + bx, length(vec2(abs(b.x) - float(k) * 0.0028, b.y + s)));
			}
		}
	} else if (reticle == 8) {     // fine cross, heavy posts, hash marks
		float w = max(0.00011, bx * 0.55);
		black += line_h(b, 0.0, 1.0, w) * step(0.0012, abs(b.x));
		black += line_v(b, 0.0, -1.0, 0.018, w) * step(0.0012, abs(b.y));
		black += line_h(b, 0.0, 1.0, w * 6.0) * step(0.019, abs(b.x));
		black += line_v(b, 0.0, -1.0, -0.019, w * 6.0);
		for (int i = 1; i <= 7; i++) {
			float s = float(i) * 0.0025;
			float l = mod(float(i), 2.0) < 0.5 ? 0.0011 : 0.0006;
			black += line_v(b, s, -l, l, w) + line_v(b, -s, -l, l, w) + line_h(b, -s, l, w) + line_h(b, s, l, w);
		}
		red = 1.0 - smoothstep(0.00042, 0.00042 + bx, length(b));
	} else {                       // thermal: open green cross
		float w = max(0.00025, bx * 0.8);
		lit = vec3(0.15, 1.0, 0.3);
		red = line_h(b, 0.0, 0.012, w) * step(0.002, abs(b.x)) + line_v(b, 0.0, -0.012, 0.012, w) * step(0.002, abs(b.y));
		red += line_h(b, 0.04, 0.003, w) + line_h(b, -0.04, 0.003, w);
		red += 1.0 - smoothstep(0.00035, 0.00035 + bx, length(b));
	}
	picture = mix(picture, vec3(0.012), clamp(black, 0.0, 1.0));
	picture = mix(picture, lit, clamp(red, 0.0, 1.0));

	// the eye box: a soft shadow creeps in from the side away from the eye
	float radius = 1.17 - squeeze;
	float window = 1.0 - smoothstep(radius - 0.24, radius + 0.04, length(p - eyebox));
	window *= 1.0 - smoothstep(0.93, 1.0, r);

	vec3 idle = vec3(0.012, 0.018, 0.028) + vec3(0.04, 0.07, 0.12) * pow(max(0.0, 1.0 - length(p - vec2(-0.35, 0.4))), 2.0);
	ALBEDO = mix(idle, picture * window, aligned);
}
