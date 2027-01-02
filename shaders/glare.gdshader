// Being dazzled by a weapon light: about 40% of the view washes out, most around the lamp.
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec2 source = vec2(0.5);
uniform float aspect = 1.777;

void fragment() {
	vec2 d = (SCREEN_UV - source) * vec2(aspect, 1.0);
	float r = length(d);
	float veil = 0.40;
	float bloom = exp(-r * 5.5) * 0.55 + exp(-r * 22.0) * 0.35;
	float streak = exp(-abs(d.y) * 60.0) * exp(-abs(d.x) * 2.5) * 0.3;
	COLOR = vec4(1.0, 0.97, 0.92, clamp((veil + bloom + streak) * amount, 0.0, 0.92));
}
