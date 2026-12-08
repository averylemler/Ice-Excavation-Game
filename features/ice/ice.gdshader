// Ice material (visuals pass 2).
// What you see, from back to front:
// 1. Whatever is behind/inside the ice (the find, the ground), refracted.
// 2. Light absorption: the thicker the ice in front of something, the bluer
//    and darker it gets (Beer-Lambert law, using the depth buffer). So a find
//    deep inside reads as a dark blue shape and sharpens as you dig closer.
// 3. Tiny air bubbles and hairline cracks inside the ice (procedural, seen
//    with parallax so they look like they sit at different depths).
// 4. Freshly cut surfaces (vertex colour red = "frost", set by ice_mesher.gd)
//    are cloudy, white and rough; the original block faces stay glassy.
//    Cut ice clears up where a find is just behind it (clear_near_depth).
// 5. Fresnel rim: edges reflect more sky.
// 6. Pit layers (vertex colour green, 0 = top layer, 1 = deepest): deeper,
//    older ice is denser and bluer, so you can see when you reach a new layer.
// Every number is a uniform, tweakable in features/ice/ice_material.tres.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.08, 0.32, 0.5);
uniform vec3 absorption = vec3(2.2, 0.9, 0.45);  // per metre, red absorbed most
uniform vec3 frost_color : source_color = vec3(0.9, 0.95, 1.0);
uniform float refraction_strength : hint_range(0.0, 0.2) = 0.04;
uniform float blur_lod : hint_range(0.0, 6.0) = 1.2;
uniform float frost_opacity : hint_range(0.0, 1.0) = 0.85;
// Cut ice clears up (less frost, less blur) where a find or other solid
// thing is this close (m) behind it, so the last centimetres over a find
// turn see-through as you chip them away (Avery).
uniform float clear_near_depth : hint_range(0.0, 2.0) = 0.4;
uniform float frost_scale = 18.0;
uniform float bubble_scale = 70.0;
uniform float bubble_amount : hint_range(0.0, 1.0) = 0.5;
uniform float crack_amount : hint_range(0.0, 1.0) = 0.15;
uniform vec3 deep_layer_tint : source_color = vec3(0.45, 0.68, 1.0);
// Graphics quality (GraphicsSettings): 2 = full, 1 = one inclusion step and
// no fine frost noise, 0 = also no blur through the ice. Frosty cut ice skips
// the inclusions at every level (they barely show through frost).
uniform int detail : hint_range(0, 2) = 2;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying float frost;
varying float layer_shade;
varying vec3 local_pos;
varying vec3 world_pos;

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

// Distance (view space, metres) to the opaque scene behind this pixel.
float scene_depth(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	vec4 v = inv_proj * ndc;
	return -v.z / v.w;
}

// Bubbles + cracks seen through the surface at a few depths.
float inclusions(vec3 p, vec3 ray, int steps) {
	float sum = 0.0;
	for (int i = 1; i <= steps; i++) {
		vec3 q = p + ray * (0.06 * float(i));
		float b = noise3(q * bubble_scale);
		sum += smoothstep(0.9, 0.95, b) * bubble_amount;
		float c = noise3(q * 2.2 + vec3(float(i) * 7.1));
		sum += (1.0 - smoothstep(0.0, 0.005, abs(c - 0.5))) * crack_amount * step(0.55, noise3(q * 1.3));
	}
	return clamp(sum, 0.0, 1.0);
}

void vertex() {
	frost = COLOR.r;
	layer_shade = COLOR.g;
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = detail >= 2 ? noise3(local_pos * frost_scale) * 0.6 + noise3(local_pos * frost_scale * 3.1) * 0.4
			: noise3(local_pos * frost_scale);
	float f = clamp(frost * (0.75 + 0.5 * n), 0.0, 1.0);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);

	vec2 offset = NORMAL.xy * refraction_strength * (0.4 + 0.6 * n);
	vec2 uv = SCREEN_UV - offset;
	float behind_depth = scene_depth(uv, INV_PROJECTION_MATRIX) - (-VERTEX.z);
	if (behind_depth < 0.0) {
		// The bent ray landed on something IN FRONT of the ice (a find sticking
		// out of the wall, the tool): look straight through instead. Without
		// this the ice went clear and dark in sharp patches (BUGS B-013).
		uv = SCREEN_UV;
		behind_depth = scene_depth(uv, INV_PROJECTION_MATRIX) - (-VERTEX.z);
	}
	float thickness = max(behind_depth, 0.0);
	f *= smoothstep(clear_near_depth * 0.2, clear_near_depth, thickness);
	vec3 behind = textureLod(screen_tex, uv, detail >= 1 ? blur_lod + f * 3.0 : 0.0).rgb;
	vec3 transmit = exp(-absorption * thickness);
	vec3 through = behind * transmit + deep_color * (1.0 - transmit) * 0.6;

	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	// Most of a dug pit is frosty, where the inclusions can't be seen: skip them.
	float inc = 0.0;
	if (f < 0.9) {
		inc = inclusions(world_pos, normalize(world_pos - cam), detail >= 2 ? 3 : 1) * (1.0 - f);
	}

	// The view through the ice is "emitted" (it is already lit), the surface
	// itself is dark glass (only shows highlights) or white frost.
	float cover = f * frost_opacity;
	vec3 tint = mix(vec3(1.0), deep_layer_tint, layer_shade);
	ALBEDO = mix(vec3(0.03, 0.06, 0.08) + inc * 0.35, frost_color * tint, cover);
	EMISSION = mix(through, vec3(0.85, 0.93, 1.0), inc * 0.4) * (1.0 - cover);
	ALPHA = mix(0.9, 0.97, f);
	ROUGHNESS = mix(0.03, 0.65, f);
	SPECULAR = 0.65;
	RIM = fresnel * 0.5;
	RIM_TINT = 0.7;
	NORMAL_MAP = vec3(0.5 + (n - 0.5) * 0.12 * (1.0 - f), 0.5, 1.0);
}
