// A curtain of northern lights: bright foot, soft rays, fading upward.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 low : source_color = vec3(0.25, 1.0, 0.55);
uniform vec3 high : source_color = vec3(0.35, 0.35, 0.95);
uniform float strength = 0.75;

float hash(float n) { return fract(sin(n) * 43758.5453); }

float line_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float x = UV.x;
	float drift = TIME * 0.05;
	float rays = 0.35 + 0.65 * line_noise(x * 22.0 + drift * 5.0) * line_noise(x * 6.0 - drift);
	float patches = smoothstep(0.25, 0.75, line_noise(x * 1.3 + drift));
	float rise = smoothstep(0.0, 0.07, UV.y) * pow(1.0 - UV.y, 1.7);
	ALBEDO = mix(low, high, smoothstep(0.1, 0.75, UV.y));
	ALPHA = rise * rays * patches * strength * COLOR.a;
}
