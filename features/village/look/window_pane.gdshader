shader_type spatial;
// Windows of Bearville with a room behind each: the picture of a small room is
// worked out from where you look in, so it shifts as you walk past. Wooden
// glazing bars, frost in the corners, sky on the glass by day, and at night
// lamplight and drawn curtains in some of them.
// The pane is a stretched 1 m cube. INSTANCE_CUSTOM.x (0..1) picks the room.

uniform vec3 glass : source_color = vec3(0.16, 0.24, 0.36); // tint of what is behind it
uniform vec3 light : source_color = vec3(1.0, 0.66, 0.32);
uniform float energy = 2.2;
uniform float lit_share = 0.62;
uniform float night = 0.0; // 0 = day, 1 = full night
uniform sampler2D ice : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying flat float pick;
varying flat vec3 size;
varying vec3 pos; // m from the pane's middle
varying vec3 look; // from the eye to here, in the pane's own directions

void vertex() {
	pick = INSTANCE_CUSTOM.x;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	pos = VERTEX * size;
	mat3 turn = mat3(MODEL_MATRIX[0].xyz / size.x, MODEL_MATRIX[1].xyz / size.y, MODEL_MATRIX[2].xyz / size.z);
	look = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD) * turn;
}

float random(float n) {
	return fract(sin(n * 91.7 + pick * 317.3) * 4375.85);
}

float box(vec2 p, vec2 middle, vec2 half_size) {
	vec2 d = abs(p - middle) - half_size;
	return 1.0 - step(0.0, max(d.x, d.y));
}

void fragment() {
	vec3 ray = normalize(look);
	// The room: a bit wider than its window, 2.2 m deep.
	vec3 half_room = vec3(size.x * 0.5 + 0.35, size.y * 0.5 + 0.45, 0.0);
	float deep = 2.2;
	vec3 from = vec3(pos.xy, 0.0);
	vec3 r = vec3(ray.xy, min(ray.z, -0.02));
	vec3 hits = vec3((sign(r.x) * half_room.x - from.x) / (abs(r.x) < 0.001 ? 0.001 : r.x),
			(sign(r.y) * half_room.y - from.y) / (abs(r.y) < 0.001 ? 0.001 : r.y), -deep / r.z);
	float reach = min(hits.x, min(hits.y, hits.z));
	vec3 at = from + r * reach;
	float back = smoothstep(0.0, deep, -at.z);
	vec3 wall = mix(vec3(0.42, 0.26, 0.15), vec3(0.34, 0.40, 0.46), step(0.55, random(1.0)));
	wall *= 0.86 + 0.14 * step(0.08, fract(at.x * 3.0 + at.z * 3.0)); // boards
	if (hits.y <= hits.x && hits.y <= hits.z) {
		wall = r.y < 0.0 ? vec3(0.23, 0.14, 0.08) : vec3(0.3, 0.2, 0.12);
	} else if (hits.z <= hits.x) { // the back wall: a picture or a shelf, and a dark piece of furniture
		float x = (random(2.0) - 0.5) * half_room.x;
		wall = mix(wall, vec3(0.62, 0.5, 0.34), box(at.xy, vec2(x, half_room.y * 0.25), vec2(0.24, 0.18)));
		wall = mix(wall, vec3(0.2, 0.32, 0.42) + 0.2 * random(3.0), box(at.xy, vec2(x, half_room.y * 0.25), vec2(0.2, 0.14)));
		wall = mix(wall, vec3(0.13, 0.08, 0.05), box(at.xy, vec2(-x * 1.6, -half_room.y * 0.62), vec2(0.42, half_room.y * 0.4)));
	}
	// A lamp hangs in the room: brighter near it.
	vec3 bulb = vec3((random(4.0) - 0.5) * 0.5, half_room.y * 0.45, -deep * 0.55);
	float near_lamp = 1.0 / (0.55 + dot(at - bulb, at - bulb) * 0.7);
	float to_bulb = length(cross(bulb - from, r));
	float shine = exp(-to_bulb * to_bulb * 90.0);
	// Curtains, drawn more or less.
	float open = 0.52 + 0.55 * random(5.0);
	float side = abs(pos.x) / (size.x * 0.5);
	float curtain = smoothstep(open, open + 0.03, side) * step(0.25, random(6.0));
	vec3 cloth = mix(vec3(0.55, 0.12, 0.1), mix(vec3(0.2, 0.33, 0.45), vec3(0.62, 0.5, 0.3), step(0.6, random(7.0))), step(0.35, random(7.0)));
	cloth *= 0.7 + 0.3 * sin(pos.x * 90.0);

	float on = step(pick, lit_share) * smoothstep(pick * 0.5, pick * 0.5 + 0.3, night);
	vec3 room = mix(wall * near_lamp, cloth * 0.55, curtain);
	// Glazing bars: one down the middle, one across, and the frame.
	vec2 edge = size.xy * 0.5 - abs(pos.xy);
	float wide = clamp(size.x * 0.05, 0.018, 0.035);
	float blur = fwidth(pos.x) + fwidth(pos.y);
	float bar = 1.0 - smoothstep(wide, wide + blur, min(min(edge.x, edge.y) - wide, min(abs(pos.x), abs(pos.y - size.y * 0.12))));
	// Frost grows in from the frame.
	float grown = texture(ice, pos.xy * 1.7 + pick * 9.0).b;
	float frost = (1.0 - smoothstep(0.0, 0.13 + 0.16 * grown, min(edge.x, edge.y * 0.8))) * (0.35 + 0.65 * grown);

	vec3 seen = mix(glass * 0.35, glass * 0.55 + room * 0.10, 0.7) * mix(1.0, 0.45, night);
	ALBEDO = mix(mix(seen, vec3(0.8, 0.88, 0.95), frost * 0.75), vec3(0.17, 0.105, 0.06), bar);
	EMISSION = light * (room * 1.5 + shine * 1.4 * (1.0 - curtain) + 0.05) * energy * on * (1.0 - bar) * (1.0 - frost * 0.45);
	ROUGHNESS = mix(mix(0.06, 0.6, frost), 0.75, bar);
	SPECULAR = mix(0.9, 0.3, bar);
	METALLIC = mix(0.25, 0.0, max(bar, frost)); // reflects the sky a bit more than plain glass
}
