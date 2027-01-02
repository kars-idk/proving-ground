// The bright star you see when a weapon light points at you.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;

void vertex() {
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 forward = normalize((VIEW_MATRIX * vec4(-MODEL_MATRIX[2].xyz, 0.0)).xyz);
	// only from the front, and it stays a good size however far away it is
	float facing = smoothstep(0.86, 0.995, dot(forward, normalize(-centre)));
	float size = (0.04 + facing * 0.09) * max(1.0, -centre.z * 0.35);
	POSITION = PROJECTION_MATRIX * vec4(centre + vec3(VERTEX.xy * size, 0.05), 1.0);
	COLOR.a = facing;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = exp(-r * r * 22.0);
	float rays = exp(-abs(p.y) * 22.0) * exp(-abs(p.x) * 2.4) + exp(-abs(p.x) * 22.0) * exp(-abs(p.y) * 3.5);
	float glow = exp(-r * 4.5) * 0.7;
	ALBEDO = vec3(1.0, 0.97, 0.9) * 1.6;
	ALPHA = clamp(core + (glow + rays * 0.5) * COLOR.a, 0.0, 1.0) * (0.35 + 0.65 * COLOR.a) * (1.0 - smoothstep(0.85, 1.0, r));
}
