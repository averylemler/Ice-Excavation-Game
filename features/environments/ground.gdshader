// Ground of an environment. The same picture is laid at two sizes and two
// angles and mixed by soft patches, so its repeat never shows as a grid.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform float glow_strength = 0.0;
uniform float scale = 0.7;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 near_uv = UV * scale;
	vec2 wide_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * UV * scale * 0.31;
	float patches = 0.6 * soft_noise(UV * 0.23) + 0.4 * soft_noise(UV * 0.61 + 7.0);
	float away = smoothstep(25.0, 110.0, -VERTEX.z);
	float mixing = clamp(smoothstep(0.42, 0.62, patches) * 0.85 + away * 0.6, 0.0, 1.0);
	vec3 base = mix(texture(albedo_tex, near_uv).rgb, texture(albedo_tex, wide_uv).rgb, mixing);
	vec3 average = textureLod(albedo_tex, near_uv, 8.0).rgb;
	base = mix(base, average, away * 0.55);
	ALBEDO = base * (0.84 + 0.32 * soft_noise(UV * 0.07 + 3.0));
	NORMAL_MAP = mix(texture(normal_tex, near_uv).rgb, texture(normal_tex, wide_uv).rgb, mixing);
	NORMAL_MAP_DEPTH = 1.0 - 0.7 * away;
	ROUGHNESS = 0.95;
	EMISSION = mix(texture(glow_tex, near_uv).rgb, texture(glow_tex, wide_uv).rgb, mixing) * glow_strength * (1.0 - 0.6 * away) * smoothstep(0.35, 0.6, soft_noise(UV * 0.13 + 11.0));
}
