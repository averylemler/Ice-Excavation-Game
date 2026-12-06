// Ice material (Milestone 1 look pass).
// - Clear, slightly blue, refracts what is behind it (so the specimen shows
//   through as a dark, blurry shape that sharpens as ice gets thinner).
// - Fresnel: edges reflect more sky.
// - Freshly cut surfaces (vertex colour red = "frost", set by ice_mesher.gd)
//   are cloudy, white and rough; the original block faces are glassy.
// Tunables are uniforms so they can be tweaked in the material, not code.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.62, 0.82, 0.95);
uniform vec3 frost_color : source_color = vec3(0.9, 0.95, 1.0);
uniform float clarity : hint_range(0.0, 1.0) = 0.55;
uniform float refraction_strength : hint_range(0.0, 0.2) = 0.05;
uniform float blur_lod : hint_range(0.0, 6.0) = 1.5;
uniform float frost_opacity : hint_range(0.0, 1.0) = 0.8;
uniform float frost_scale = 18.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture;

varying float frost;
varying vec3 local_pos;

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
	frost = COLOR.r;
	local_pos = VERTEX;
}

void fragment() {
	float n = noise3(local_pos * frost_scale) * 0.6 + noise3(local_pos * frost_scale * 3.1) * 0.4;
	float f = clamp(frost * (0.75 + 0.5 * n), 0.0, 1.0);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// Refraction: bend the screen lookup along the surface normal.
	vec2 offset = NORMAL.xy * refraction_strength * (0.4 + 0.6 * n);
	vec3 behind = textureLod(screen_tex, SCREEN_UV - offset, blur_lod + f * 3.0).rgb;
	vec3 ice_col = mix(behind * tint, tint * 0.6, 1.0 - clarity);
	ALBEDO = mix(ice_col, frost_color, f * frost_opacity);
	ALPHA = mix(0.88, 0.97, f);
	ROUGHNESS = mix(0.04, 0.6, f);
	SPECULAR = 0.6;
	EMISSION = behind * tint * 0.25 * (1.0 - f);
	RIM = fresnel * 0.4;
	RIM_TINT = 0.6;
	// Slight surface wobble so flat faces don't look like plastic.
	NORMAL_MAP = vec3(0.5 + (n - 0.5) * 0.15 * (1.0 - f), 0.5, 1.0);
}
