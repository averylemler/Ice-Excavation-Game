shader_type spatial;
// The ice of Bearville's tall buildings: every block has frosty edges, milky
// clouds inside and a cold rim, so a skyscraper still reads as stacked ice.
// Instance colour = the block's own shade. `glow` lights deep, magical ice
// from inside (VillageConfig.glow_energy).

uniform vec3 albedo : source_color = vec3(0.6, 0.85, 0.95);
uniform vec3 frost : source_color = vec3(0.9, 0.96, 1.0);
uniform float glow = 0.0;
uniform float edge_width = 0.07; // m
uniform float edge_frost : hint_range(0.0, 1.0) = 0.38;
uniform float cloud_frost : hint_range(0.0, 1.0) = 0.22;
uniform float rim_frost : hint_range(0.0, 1.0) = 0.35;

varying vec3 block_pos; // m from the block's middle
varying flat vec3 block_half;
varying vec3 town_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
				mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	block_half = size * 0.5;
	block_pos = VERTEX * size;
	town_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Distance to the nearest edge of the face: the middle one of the three,
	// because the smallest is the face itself.
	vec3 d = block_half - abs(block_pos);
	float edge = max(min(d.x, d.y), min(max(d.x, d.y), d.z));
	float blur = fwidth(edge) + 0.001;
	// Far away the edges are thinner than a pixel: fade them instead of flickering.
	float line = (1.0 - smoothstep(edge_width * 0.4, edge_width + blur, edge)) * clamp(edge_width * 1.5 / blur, 0.0, 1.0);
	float cloud = smoothstep(0.35, 0.85, noise3(town_pos * vec3(0.7, 0.45, 0.7)) * 0.65 + noise3(town_pos * 2.7) * 0.35);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 ice = albedo * COLOR.rgb;
	float white = clamp(line * edge_frost + cloud * cloud_frost + rim * rim_frost, 0.0, 1.0);
	ALBEDO = mix(ice, mix(frost, albedo * 1.9, 0.5), white);  // frost on dark ice stays dark
	ROUGHNESS = mix(0.18, 0.55, white);
	SPECULAR = 0.7;
	EMISSION = mix(ice, albedo, 0.5) * glow * (0.45 + 0.55 * cloud);
}
