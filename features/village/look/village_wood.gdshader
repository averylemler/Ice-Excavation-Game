shader_type spatial;
// Weathered timber in Bearville (doors, beams, roofs, benches): grain along
// the longest side of every board, worn pale edges, end grain, and a little
// snow and frost on what faces the sky.

#include "block_shape.gdshaderinc"

uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float bevel = 0.012; // m
uniform float tile = 0.55; // m one picture covers across the grain
uniform float snow_top : hint_range(0.0, 1.0) = 0.6;

void vertex() {
	Block b = shape_block(VERTEX, NORMAL, MODEL_MATRIX, bevel, true);
	KEEP_BLOCK(b);
}

void fragment() {
	// Grain runs along the longest side.
	vec3 h = block_half;
	vec3 n = abs(block_normal);
	bool grain_x = h.x >= h.y && h.x >= h.z;
	bool grain_y = !grain_x && h.y >= h.z;
	float long_at = grain_x ? block_pos.x : (grain_y ? block_pos.y : block_pos.z);
	vec3 long_dir = grain_x ? view_x : (grain_y ? view_y : view_z);
	vec3 rest = grain_x ? vec3(0.0, 1.0, 1.0) : (grain_y ? vec3(1.0, 0.0, 1.0) : vec3(1.0, 1.0, 0.0));
	bool side_x = rest.x > 0.0 && (rest.y == 0.0 ? n.z >= n.x : (rest.z == 0.0 ? n.y >= n.x : false));
	bool side_y = !side_x && rest.y > 0.0 && (rest.x == 0.0 ? n.z >= n.y : n.x >= n.y);
	float cross_at = side_x ? block_pos.x : (side_y ? block_pos.y : block_pos.z);
	vec3 cross_dir = side_x ? view_x : (side_y ? view_y : view_z);
	float on_end = step(0.7, dot(n, vec3(1.0) - rest));
	vec2 uv = vec2(cross_at / tile + pick.x * 5.0, long_at / (tile * 3.2) + pick.y * 5.0);
	uv = mix(uv, block_pos.xz / tile + block_pos.yy / tile + pick.xy, on_end);
	vec3 color = texture(wood, uv).rgb * (0.7 + 0.65 * pick.w) * mix(1.0, 0.62, on_end);
	vec3 bump = texture(wood_normal, uv).xyz * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (cross_dir * bump.x + long_dir * bump.y) * 0.6 * (1.0 - on_end));
	float worn = 1.0 - smoothstep(0.0, 0.03, to_edge());
	color = mix(color, color * 1.7 + 0.02, worn * 0.4);
	vec4 flakes = texture(snow, block_pos.xz * 0.9 + pick.xy);
	float cover = smoothstep(0.62, 0.92, up + (flakes.r - 0.5) * 0.9) * snow_top;
	cover = max(cover, 0.7 * (1.0 - smoothstep(0.0, 0.16, ground + (flakes.g - 0.5) * 0.2)));
	ALBEDO = mix(color, vec3(0.88, 0.92, 0.97), cover);
	ROUGHNESS = mix(0.78, 0.92, cover);
	SPECULAR = 0.3;
}
