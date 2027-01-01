// The smoked magazine shell: see-through, so the cartridges inside show.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform float opacity = 0.46;
uniform float z_clip = 0.35;

void vertex() {
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	ALPHA = opacity;
}
