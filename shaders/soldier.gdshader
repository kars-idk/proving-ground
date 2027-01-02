// Uniform for the player model: camouflage, gloves, boots and balaclava picked by
// where each point of the body sits in the standing rest pose (stored in CUSTOM0).
shader_type spatial;

uniform vec3 base : source_color = vec3(0.23, 0.25, 0.16);
uniform vec3 patch_a : source_color = vec3(0.33, 0.29, 0.18);
uniform vec3 patch_b : source_color = vec3(0.12, 0.15, 0.09);
uniform vec3 patch_c : source_color = vec3(0.16, 0.12, 0.08);

// bullet wounds: rest-pose position and stain radius, radius 0 = unused
uniform vec4 wounds[6];

varying vec3 rest;

uniform float thermal_warm = 1.0;

void vertex() {
	rest = CUSTOM0.xyz;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 c = base;
	c = mix(c, patch_a, step(0.56, noise(rest * 13.0)));
	c = mix(c, patch_b, step(0.6, noise(rest * 17.0 + 7.3)));
	c = mix(c, patch_c, step(0.66, noise(rest * 25.0 + 2.9)));
	float weave = 0.9 + 0.2 * noise(rest * 260.0);
	float rough = 0.95;
	bool hand = abs(rest.x) > 0.66 && rest.y > 1.3;
	if (rest.y < 0.17) {
		c = vec3(0.045, 0.035, 0.025);
		rough = 0.7;
	} else if (hand) {
		// gloves in the colours of SpacetrekPMC's: sand gauntlet, strap, brown palm and pads
		float along = abs(rest.x);
		c = along < 0.725 ? vec3(0.45, 0.37, 0.24) : vec3(0.22, 0.145, 0.072);
		if (along > 0.695 && along < 0.712) {
			c = vec3(0.09, 0.056, 0.026);
		}
		if (along > 0.765 && along < 0.795) {
			c = vec3(0.11, 0.07, 0.032);
		}
		rough = 0.8;
	} else if (rest.y > 1.52) {
		c = vec3(0.035, 0.037, 0.033);
		// eye opening in the balaclava
		if (rest.z > 0.045 && rest.y > 1.655 && rest.y < 1.695 && abs(rest.x) < 0.062) {
			c = vec3(0.42, 0.27, 0.19);
			rough = 0.6;
		}
	}
	c *= weave;
	// soaked cloth: ragged edge, runs further downwards than sideways, wet shine
	for (int i = 0; i < 6; i++) {
		float r = wounds[i].w;
		if (r <= 0.0) {
			continue;
		}
		vec3 d = rest - wounds[i].xyz;
		if (d.y < 0.0) {
			d.y *= 0.45;
		}
		float edge = length(d) + (noise(rest * 55.0) - 0.5) * r * 0.9;
		float wet = 1.0 - smoothstep(r * 0.7, r, edge);
		float hole = 1.0 - smoothstep(0.008, 0.014, length(rest - wounds[i].xyz));
		c = mix(c, vec3(0.085, 0.003, 0.003) + c * 0.08, wet * 0.95);
		c = mix(c, vec3(0.012, 0.0, 0.0), hole);
		rough = mix(rough, 0.28, wet);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	// seen through the thermal sight (only its camera draws layers 1 and 11 alone), a person glows
	if (CAMERA_VISIBLE_LAYERS == 1025u && thermal_warm > 0.5) {
		ALBEDO = vec3(1.0);
		EMISSION = vec3(1.4);
	}
}
