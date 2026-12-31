shader_type spatial;
// Snow lying on roofs and ledges and drifted round the buildings: soft,
// lumpy pillows with fine grain, bluish in the hollows, and a few sparkles.

#include "block_shape.gdshaderinc"

uniform sampler2D snow : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lumps = 0.055; // m
uniform float roundness = 0.16; // m, at most

float wave(vec3 p) {
	return sin(p.x * 2.3 + sin(p.z * 1.7)) * 0.5 + sin(p.z * 3.1 + p.x * 1.3 + 1.0) * 0.3 + sin(p.x * 6.1 - p.z * 4.7) * 0.2;
}

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float thin = min(size.x, min(size.y, size.z)) * 0.5;
	// Drifts (thick) are round all over, blankets (thin) only at their rim.
	float bevel = thin > roundness ? thin : min(thin, roundness);
	Block b = shape_block(VERTEX, NORMAL, MODEL_MATRIX, bevel, false);
	vec3 town = (MODEL_MATRIX * vec4(b.point / size, 1.0)).xyz;
	float lump = min(lumps, thin * 0.5);
	float here = wave(town);
	b.point += b.normal * here * lump;
	vec3 slope = vec3(wave(town + vec3(0.1, 0.0, 0.0)) - here, 0.0, wave(town + vec3(0.0, 0.0, 0.1)) - here) * lump * 10.0;
	b.normal = normalize(b.normal - slope * b.turn);
	KEEP_BLOCK(b);
}

void fragment() {
	vec2 at;
	vec3 along;
	vec3 upward;
	face_of(at, along, upward);
	vec4 grain = texture(snow, at * 0.7 + pick.xy);
	vec4 fine = texture(snow, at * 2.9 + pick.zw);
	vec2 bump = (grain.rg - 0.5) * 0.9 + (fine.rg - 0.5) * 0.6;
	NORMAL = normalize(NORMAL + along * bump.x + upward * bump.y);
	float hollow = clamp((grain.r + fine.g) - 0.6, 0.0, 1.0);
	ALBEDO = mix(vec3(0.74, 0.82, 0.93), vec3(0.93, 0.95, 0.98), hollow);
	float sparkle = step(0.72, fine.b) * pow(clamp(dot(normalize(NORMAL + (fine.rgg - 0.5) * 2.0), VIEW), 0.0, 1.0), 8.0);
	ROUGHNESS = mix(0.88, 0.25, sparkle);
	SPECULAR = mix(0.3, 0.9, sparkle);
	// Light goes a little way into snow, so its shaded side stays soft.
	BACKLIGHT = vec3(0.16, 0.2, 0.26);
}
