shader_type spatial;
// Bearville's ice blocks: hand-cut, with milky clouds, cracks and air bubbles
// that lie deeper than the surface, frosty rims, snow settled on top and
// blown against the foot of the wall. After dark the lamps inside shine
// through thin ice. Solid (never see-through), so it is cheap to draw.
// Pictures made by tools/village_textures.py.

#include "block_shape.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.6, 0.85, 0.95);
uniform float glow = 0.0; // light of deep, magical ice (VillageConfig.glow_energy)
uniform float night = 0.0; // 0 = day, 1 = night
uniform float inner_light = 0.0; // how much lamplight comes through the walls
uniform float lit_height = 1.4; // m, where it is brightest
uniform vec3 lamp : source_color = vec3(1.0, 0.62, 0.28);
uniform sampler2D ice : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float bevel = 0.028; // m
uniform float tile = 1.3; // m one picture covers
uniform float roughness_wet = 0.13;
uniform float drift : hint_range(0.0, 1.0) = 1.0; // snow blown against the foot of the walls
uniform float snow_top : hint_range(0.0, 1.0) = 0.75;

void vertex() {
	Block b = shape_block(VERTEX, NORMAL, MODEL_MATRIX, bevel * (0.8 + 0.6 * pick_for(MODEL_MATRIX[3].xyz).x), true);
	KEEP_BLOCK(b);
}

void fragment() {
	vec2 at;
	vec3 along;
	vec3 upward;
	face_of(at, along, upward);
	vec2 uv = at / tile + pick.xy * 7.0;
	if (pick.z > 0.5) {
		uv = uv.yx;
	}
	// What is inside the ice slides behind the surface as you walk past.
	vec2 slide = vec2(dot(VIEW, along), dot(VIEW, upward)) / max(dot(VIEW, NORMAL), 0.35);
	if (pick.z > 0.5) {
		slide = slide.yx;
	}
	vec4 top = texture(ice, uv);
	vec4 deep = texture(ice, uv * 0.8 - slide * 0.075 + 0.37);
	vec4 deeper = texture(ice, uv * 0.55 - slide * 0.16 + 0.71);

	vec3 bump = texture(ice_normal, uv).xyz * 2.0 - 1.0;
	if (pick.z > 0.5) {
		bump.xy = bump.yx;
	}
	NORMAL = normalize(NORMAL + (along * bump.x + upward * bump.y) * 0.55);

	float edge = to_edge();
	float rim_frost = (1.0 - smoothstep(0.0, 0.075, edge)) * (0.45 + 0.75 * top.b);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float milky = deep.r * 0.55 + deeper.r * 0.45;
	float shade = 0.80 + 0.32 * pick.w;
	vec3 clear = albedo * mix(vec3(0.42, 0.55, 0.72), vec3(1.0), 0.35 + 0.4 * deeper.r) * shade;
	vec3 pale = mix(albedo * 1.12, vec3(0.88, 0.94, 0.98), 0.38);
	vec3 body = mix(clear, pale, milky * 0.62);
	float inside = max(deep.g * 0.75, deeper.g * 0.45) + deep.a * 0.5;
	body = mix(body, mix(vec3(0.93, 0.97, 1.0), albedo * 1.5, 0.35), clamp(inside, 0.0, 0.85));
	float frost = clamp(rim_frost + top.g * 0.4 + top.b * top.b * 0.16 + pow(1.0 - facing, 4.0) * 0.4, 0.0, 1.0);
	body = mix(body, mix(vec3(0.9, 0.95, 1.0), albedo * 1.6, 0.4), frost * 0.62);

	// Snow on ledges, and drifted against the lowest blocks.
	vec4 flakes = texture(snow, at * 0.6 + pick.xy);
	float cover = smoothstep(0.55, 0.85, up + (top.b - 0.5) * 0.5) * snow_top;
	cover = max(cover, drift * (1.0 - smoothstep(0.02, 0.34, ground + (top.b - 0.5) * 0.35)));
	cover = clamp(cover, 0.0, 1.0);
	NORMAL = normalize(mix(NORMAL, normalize(NORMAL + (along * (flakes.r - 0.5) + upward * (flakes.g - 0.5)) * 0.9), cover));
	ALBEDO = mix(body, vec3(0.88, 0.92, 0.97), cover);
	ROUGHNESS = mix(roughness_wet + 0.5 * frost + 0.12 * top.b, 0.92, cover);
	SPECULAR = mix(0.55, 0.25, cover);

	// Lamplight finds its way out through clear ice and the thin joints.
	float through = inner_light * night * exp(-pow((ground - lit_height) / 1.1, 2.0)) * (1.0 - cover)
			* (0.35 + 0.65 * (1.0 - milky)) * (0.55 + 1.3 * (1.0 - smoothstep(0.0, 0.06, edge)));
	EMISSION = mix(clear, albedo, 0.5) * glow * mix(0.3, 1.0, night) * (0.35 + 0.75 * deeper.r + 0.8 * inside) * (1.0 - cover)
			+ lamp * mix(albedo, vec3(1.0), 0.45) * through;
}
