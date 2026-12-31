// The ice the owl's museum is built of: solid (you can't see through it),
// frosty, with paler clouds and hairline cracks that sit deeper inside than
// the surface, and a soft glow of daylight in it. Cheap next to the pit's
// ice.gdshader, because it never looks at the screen behind it.
// Vertex colour = which kind of ice (ArchedWall: red wall, green trim, blue
// deep, black plaque); its alpha picks what is cut into the surface (HallMesh):
// 0 plain, 0.5 ice block joints, 1 floor tiles. UV = where, in metres, so the
// joints follow the curve of a bent hall.
// The colours are set for the expedition's site (MuseumTint).
// `daylight` follows the time of day (MuseumLight). Numbers: museum_ice.tres.
shader_type spatial;
render_mode cull_back;

uniform vec3 wall_color = vec3(0.42, 0.67, 0.88);
uniform vec3 trim_color = vec3(0.80, 0.92, 1.0);
uniform vec3 dark_color = vec3(0.10, 0.34, 0.62);
uniform vec3 plaque_color = vec3(0.03, 0.10, 0.20);
uniform vec3 frost_color : source_color = vec3(0.93, 0.97, 1.0);
uniform vec3 deep_color : source_color = vec3(0.16, 0.42, 0.68);
// How much deep blue shows in the clearer parts.
uniform float depth_mix : hint_range(0.0, 1.0) = 0.3;
uniform float frost_amount : hint_range(0.0, 1.0) = 0.5;
uniform float crack_amount : hint_range(0.0, 1.0) = 0.5;
uniform float inner_glow : hint_range(0.0, 1.0) = 0.16;
// Share of that glow left at night, when the lamps light the ice up.
uniform float night_glow = 0.5;
uniform float rim_glow : hint_range(0.0, 1.0) = 0.25;
uniform vec2 block_size = vec2(1.5, 0.75);
uniform float tile_size = 1.6;
// How white the joints are.
uniform float joint_frost : hint_range(0.0, 1.0) = 0.55;
uniform float joint_width = 0.018;
uniform float smooth_roughness : hint_range(0.0, 1.0) = 0.18;
uniform float frost_roughness : hint_range(0.0, 1.0) = 0.6;
// 1 by day, 0 at night (MuseumLight).
uniform float daylight : hint_range(0.0, 1.0) = 1.0;
// Graphics quality, as in ice.gdshader: 0 leaves the cracks out.
uniform int detail : hint_range(0, 2) = 2;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 local_view;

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
	local_normal = NORMAL;
	local_view = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

void fragment() {
	vec3 n = normalize(local_normal);
	vec3 v = normalize(local_view);
	float facing = clamp(dot(n, v), 0.0, 1.0);
	vec3 inside = local_pos - v * 0.3 / max(facing, 0.35);  // a point under the surface
	float clean = clamp(1.0 - COLOR.r - COLOR.g - COLOR.b, 0.0, 1.0);  // plaques: no frost or glare on their text
	vec3 tint = wall_color * COLOR.r + trim_color * COLOR.g + dark_color * COLOR.b + plaque_color * clean;

	float cloud = noise3(inside * vec3(0.9, 0.5, 0.9)) * 0.7 + noise3(inside * 3.1) * 0.3;
	float frost = smoothstep(0.3, 0.95, noise3(local_pos * 1.3) * 0.65 + noise3(local_pos * 6.0) * 0.35) * frost_amount * (1.0 - clean);
	float crack = 0.0;
	if (detail > 0) {
		// Fracture planes inside the ice: a sharp bright edge that fades out
		// to one side, like the sheets you see in a clear block.
		float field = noise3(inside * vec3(0.8, 1.1, 0.8) + 3.7) - 0.5;
		float wide = fwidth(field) + 0.002;
		float plane = smoothstep(-wide, wide, field) * (1.0 - smoothstep(0.0, 0.07, field));
		crack = plane * smoothstep(0.45, 0.7, noise3(inside * 0.5 + 9.0)) * crack_amount * clamp(0.03 / wide, 0.0, 1.0);
	}

	// Joints between ice blocks (walls) or tiles (floor).
	float joint = 0.0;
	if (COLOR.a > 0.25) {
		bool tiles = COLOR.a > 0.75;
		vec2 at = UV;
		vec2 size = tiles ? vec2(tile_size) : block_size;
		vec2 cell = at / size;
		if (!tiles) {
			cell.x += 0.5 * mod(floor(cell.y), 2.0);
		}
		vec2 id = floor(cell);
		vec2 edge = (0.5 - abs(fract(cell) - 0.5)) * size;
		vec2 blur = fwidth(at) + 0.001;
		vec2 near = (1.0 - smoothstep(vec2(joint_width), vec2(joint_width) + blur, edge)) * clamp(joint_width * 2.0 / blur, 0.0, 1.0);
		joint = max(near.x, near.y);
		float own = hash(vec3(id, 5.0));
		if (tiles) {
			tint = mix(tint, deep_color, mod(id.x + id.y, 2.0) * 0.62);
			frost *= 0.45;
		}
		tint *= 0.92 + own * 0.14;
		// Every block was cut by hand: each leans a hair its own way.
		vec3 lean = (vec3(own, hash(vec3(id, 11.0)), hash(vec3(id, 23.0))) - 0.5) * (tiles ? 0.012 : 0.05);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(lean, 0.0)).xyz);
	}

	vec3 body = mix(mix(tint, deep_color, depth_mix), tint, smoothstep(0.25, 0.75, cloud));
	body = mix(body, frost_color, clamp(frost + crack + joint * joint_frost, 0.0, 1.0));
	float rim = pow(1.0 - facing, 4.0);
	ALBEDO = body;
	ROUGHNESS = mix(smooth_roughness, frost_roughness, clamp(frost * 1.3 + joint, 0.0, 1.0));
	SPECULAR = 0.55;
	ROUGHNESS = max(ROUGHNESS, clean);
	EMISSION = mix(body, tint, 0.5) * (inner_glow * (0.5 + cloud) + rim * rim_glow) * mix(night_glow, 1.0, daylight);
}
