shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A small fire on a flat card that always turns to the camera (upright).

uniform float energy = 2.4;
uniform sampler2D ice : hint_default_white, filter_linear_mipmap, repeat_enable; // its clouds shape the tongues

void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	float turn = atan(to_eye.x, to_eye.z);
	mat3 card = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(card[0] * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(card[1] * length(MODEL_MATRIX[1].xyz), 0.0), vec4(card[2], 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float high = 1.0 - UV.y;
	float a = texture(ice, vec2(UV.x * 0.35, UV.y * 0.3 + TIME * 0.42)).b;
	float b = texture(ice, vec2(UV.x * 0.7 + 0.4, UV.y * 0.5 + TIME * 0.7)).b;
	float x = (UV.x - 0.5 + (a - 0.5) * 0.5 * high) * 2.0;
	float body = 1.0 - smoothstep(0.0, 1.0, abs(x) / max(0.75 * pow(1.0 - high, 0.6), 0.01));
	float heat = clamp(body * 1.5 - high * 0.75 + (b - 0.5) * 0.9, 0.0, 1.0) * smoothstep(0.0, 0.06, high);
	ALBEDO = mix(vec3(0.9, 0.12, 0.01), mix(vec3(1.0, 0.42, 0.05), vec3(1.0, 0.86, 0.45), smoothstep(0.5, 0.95, heat)), smoothstep(0.05, 0.55, heat)) * energy;
	ALPHA = smoothstep(0.02, 0.5, heat);
}
