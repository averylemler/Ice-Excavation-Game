shader_type spatial;
// Windows of Bearville's tall buildings: dark ice glass by day, warm light in
// some of them at night. INSTANCE_CUSTOM.x (0..1, random per window) picks which.

uniform vec3 glass : source_color = vec3(0.16, 0.24, 0.36);
uniform vec3 light : source_color = vec3(1.0, 0.72, 0.38);
uniform float energy = 1.6;
uniform float lit_share = 0.6;
uniform float night = 0.0; // 0 = day, 1 = full night

varying flat float pick;

void vertex() {
	pick = INSTANCE_CUSTOM.x;
}

void fragment() {
	// Each window goes on a little earlier or later than the next.
	float on = step(pick, lit_share) * smoothstep(pick * 0.5, pick * 0.5 + 0.3, night);
	ALBEDO = mix(glass, light, on * 0.6);
	EMISSION = light * energy * on * (0.75 + 0.5 * fract(pick * 37.0));
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
}
