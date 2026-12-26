// The clear ice in the museum's arched windows: you see the sky and the
// mountains through it, wavy frost creeps over it, and it is bright with
// daylight from inside and warm with lamplight from outside at night
// (`daylight`, set by MuseumLight). Normals point out of the building.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 day_color : source_color = vec3(0.72, 0.88, 1.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.78, 0.5);
uniform float day_glow = 0.55;
uniform float lamp_glow = 0.9;
uniform float clear_opacity : hint_range(0.0, 1.0) = 0.38;
uniform float frost_opacity : hint_range(0.0, 1.0) = 0.8;
uniform float daylight : hint_range(0.0, 1.0) = 1.0;

varying vec3 local_pos;
varying float outside;  // above 0 when seen from outside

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
	local_pos = VERTEX;
	vec3 to_camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	outside = dot(to_camera, NORMAL);
}

void fragment() {
	float frost = smoothstep(0.3, 0.95, noise3(local_pos * 1.3) * 0.5 + noise3(local_pos * 5.0) * 0.3 + noise3(local_pos * 17.0) * 0.2);
	vec3 color = mix(day_color * 0.8, vec3(0.95, 0.98, 1.0), frost);
	ALBEDO = color;
	ROUGHNESS = 0.12 + frost * 0.4;
	float day_part = daylight * day_glow * (outside > 0.0 ? 0.25 : 1.0);
	float lamp_part = (1.0 - daylight) * lamp_glow * (outside > 0.0 ? 1.0 : 0.05);
	EMISSION = color * (day_color * day_part + lamp_color * lamp_part);
	ALPHA = mix(clear_opacity, frost_opacity, frost);
}
