// Additive muzzle flash card.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float stretch = 0.0;
uniform float z_clip = 0.35;

void vertex() {
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spikes = pow(abs(sin(a * 2.5 + seed * 6.3)), 5.0);
	if (stretch > 0.5) {
		r = length(vec2(p.x, p.y * 2.6));
		spikes = 0.5 + 0.5 * sin(p.x * 9.0 + seed * 20.0);
	}
	float core = exp(-r * r * 13.0);
	float flare = max(0.0, 1.0 - r / (0.40 + 0.60 * spikes));
	ALBEDO = vec3(1.0, 0.85, 0.55) * core * 1.9 + vec3(1.0, 0.46, 0.13) * flare * flare * 1.3;
	ALPHA = 1.0;
}
