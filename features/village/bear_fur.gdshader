shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// One bear's fur, all layers at once (BearFur). Every point knows its place on
// the bear when it stands still (CUSTOM0), so hairs stay where they grow, and
// its layer (UV2.y, 0 skin to 1 tips). TANGENT is the way the fur is combed.
// COLOR: fur colour, and how long the fur is there (a). Covered by the
// trader's apron, the vest (UV) and the smock (UV2.x).

uniform float fur_length = 0.05;
uniform float ends_at = 28.0;
uniform vec3 tone : source_color = vec3(1.0);
uniform vec3 clothes = vec3(0.0);

varying vec3 root;
varying float layer;
varying float length_here;
varying vec3 fur_color;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.1370));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float soft_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	root = CUSTOM0.xyz;
	layer = UV2.y;
	fur_color = COLOR.rgb;
	float covered = clamp(UV.x * clothes.x + UV.y * clothes.y + UV2.x * clothes.z, 0.0, 1.0);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fade = 1.0 - smoothstep(ends_at * 0.6, ends_at * 0.97, distance(world, CAMERA_POSITION_WORLD));
	length_here = COLOR.a * (1.0 - covered) * fade;
	float reach = fur_length * length_here;
	float tuft = soft_noise(root * 22.0) - 0.5;
	vec3 side = cross(NORMAL, TANGENT);
	// Hairs leave the skin and bend over the way they are combed, in tufts.
	vec3 comb = normalize(TANGENT + side * tuft * 1.3);
	float wind = sin(TIME * 1.7 + world.x * 2.0 + world.z * 1.3) * 0.08;
	VERTEX += reach * (NORMAL * layer * (0.72 - 0.25 * layer) + (comb + side * wind) * layer * layer * 0.85);
	NORMAL = normalize(NORMAL + comb * layer * 0.35);
}

void fragment() {
	if (length_here < 0.03) {
		discard;
	}
	const float DENSITY = 260.0;
	vec3 at = root * DENSITY;
	vec3 cell = floor(at);
	// Too small to see one by one: let the average show instead of flicker.
	float blur = clamp(length(fwidth(root)) * DENSITY * 0.8 - 0.4, 0.0, 1.0);
	float strand = mix(hash(cell), 0.55, blur);
	float tuft = soft_noise(root * 38.0);
	float tuft_here = mix(tuft, 0.5, blur * 0.6);
	float tall = mix(0.45, 1.0, strand) * mix(0.62, 1.12, tuft_here);
	// A hair gets thinner toward its tip.
	float away = length(fract(at) - 0.5 - (vec3(hash(cell + 7.0), hash(cell + 13.0), hash(cell + 29.0)) - 0.5) * 0.35);
	float thick = 0.95 * (1.0 - layer / tall);
	if (layer > tall || mix(away, 0.5 + 0.12 * strand, blur) > thick + 0.12 * (1.0 - layer)) {
		discard;
	}
	float shade = mix(mix(0.74, 1.12, pow(layer, 0.7)), 1.0, blur * 0.7) * mix(0.93, 1.07, strand) * mix(0.9, 1.05, tuft);
	ALBEDO = pow(fur_color, vec3(2.2)) * tone * shade;
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	RIM = 0.35 * layer;
	RIM_TINT = 0.6;
	AO = mix(0.7, 1.0, max(layer, blur * 0.8));
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = vec3(0.24, 0.22, 0.19) * layer;
}
