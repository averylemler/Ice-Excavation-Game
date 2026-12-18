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
// 7. Depth light (pass 3, Avery: "it should darken as it goes" and "hard to
//    see which spots have been dug deeper"): sunlight and sky light fade the
//    further below the original ice top a surface is (top_y, set by the
//    terrain), and so does the glow of the ice seen through it. A deeper
//    hole is a darker hole, and you can't see down to the pit's bottom.
//    Lamps (the chamber light) are not dimmed: they are down there with you.
// 8. Crevices (vertex colour blue, 1 = open, 0 = deep crease, ice_mesher.gd)
//    get less sky light, so chip edges and pockets read as 3D.
// 9. Dark pit (pass 4, Avery: "I don't want to be able to see more than a
//    few meters down" and finds should be a surprise, found with the
//    scanner): the ice is opaque to the scene behind it (ALPHA 1; the view
//    through comes only from the screen texture, with absorption), what is
//    seen through the ice fades into the deep glow within a few metres
//    (see_range), and it only gets the sunlight its own depth gets. So
//    finds and dug shafts deep below can't be seen from the surface.
//    Light deep down comes from lamps (headlamp upgrades, features/headlamp).
// 10. Dug ice (pass 5, Avery: "I would still like to be able to see the ice
//    I've dug"): dug spaces under the ice are transparent ice too, which
//    the view through can't show (only opaque things are in the screen
//    texture). PitDugMap gives, per column, the depth of the shallowest dug
//    run; the shader marches into the ice along the view and shows dug space
//    it meets as a pale hollow, fading with the ice in between (dug_see_range)
//    and with depth. Dug space inside a mound is in the map too (above the
//    flat top: negative depth). Find hollows and hidden caves are not.
// Every number is a uniform, tweakable in features/ice/ice_material.tres.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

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
// Height (terrain-local, m) of the original ice top. Far above any ice by
// default, so ice without a terrain (tests, previews) is never darkened.
uniform float top_y = -100000.0;
// How fast sun and sky light fade going down into the ice (per metre), and
// the least light left at any depth (so the bottom is dim, not black).
uniform float depth_light_falloff = 0.35;
uniform float depth_light_min : hint_range(0.0, 1.0) = 0.18;
// Day and night (set by features/daynight/day_night_look.gd): 1 by day,
// low at night, so the light "seen through" the ice doesn't glow in the dark.
uniform float sky_light : hint_range(0.0, 1.0) = 1.0;
// How far into the ice (m) the glow seen through it is taken from: looking
// down, the glow comes from this much deeper, darker ice.
uniform float see_depth = 6.0;
// Colour the fading light turns towards (deep ice glows a dark blue, and
// deep cut surfaces turn bluer).
// Pass 4: things seen through the ice fade into the deep glow over this
// distance (m): at 1x still clear-ish, at 3x all but gone.
uniform float see_range = 1.2;
uniform vec3 depth_tint : source_color = vec3(0.35, 0.6, 1.0);
// How much crevices (vertex colour blue) darken sky light and the glow.
uniform float crease_strength : hint_range(0.0, 1.0) = 0.7;
// Lit, matte look of cut ice: how much of a cut surface takes sunlight like
// snow does (shows which way each facet faces), on top of frost.
uniform float cut_diffuse : hint_range(0.0, 1.0) = 0.35;
// Graphics quality (GraphicsSettings): 2 = full, 1 = one inclusion step and
// no fine frost noise, 0 = also no blur through the ice. Frosty cut ice skips
// the inclusions at every level (they barely show through frost).
uniform int detail : hint_range(0, 2) = 2;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// Pass 5: the dug map (PitDugMap): B = 1 in columns with a dug run, R/G =
// depth (m) of its top/bottom times B; covers dug_map_size m.
uniform bool dug_map_on = false;
uniform sampler2D dug_map : filter_linear, repeat_disable;
uniform vec2 dug_map_size = vec2(1.0);
// How far (m) into the ice the march looks, where it starts (past the
// surface's own column), how much ice (m) fades a dug space out, and its look.
uniform float dug_reach = 4.5;
uniform float dug_start = 0.3;
uniform float dug_see_range = 1.6;
uniform float dug_strength : hint_range(0.0, 1.0) = 0.7;
uniform vec3 dug_color : source_color = vec3(0.72, 0.86, 1.0);

varying float frost;
varying float layer_shade;
varying float crease;
varying float sun_left;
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

// View-space position of the opaque scene behind this pixel.
vec3 scene_point(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	vec4 v = inv_proj * ndc;
	return v.xyz / v.w;
}

// Distance (view space, metres) to the opaque scene behind this pixel.
float scene_depth(vec2 uv, mat4 inv_proj) {
	return -scene_point(uv, inv_proj).z;
}

// Share of sun and sky light left at this many metres below the ice top.
float depth_light(float below) {
	return mix(depth_light_min, 1.0, exp(-depth_light_falloff * max(below, 0.0)));
}

// How strongly the march from `p0` along `dir` (terrain space) meets dug
// space in the dug map within max_d: the strongest hit, faded by the ice in
// front of it (0 = none). The map is premultiplied (R, G = top and bottom
// depth times B, B = 1 where dug) so linear filtering gives soft edges.
// jitter (0..1) shifts the steps per pixel so they don't show as bands.
float dug_amount(vec3 p0, vec3 dir, float max_d, int steps, float jitter) {
	float best = 0.0;
	float step_len = (dug_reach - dug_start) / float(steps);
	for (int i = 0; i < steps; i++) {
		float d = dug_start + step_len * (float(i) + jitter);
		if (d > max_d) {
			break;
		}
		vec3 p = p0 + dir * d;
		vec2 uv = p.xz / dug_map_size;
		vec3 m = textureLod(dug_map, uv, 0.0).rgb;
		if (m.b < 0.05) {
			continue;
		}
		float top = m.r / m.b;
		float bottom = m.g / m.b;
		float depth = top_y - p.y;
		float inside = smoothstep(top - 0.12, top + 0.05, depth) * (1.0 - smoothstep(bottom - 0.05, bottom + 0.12, depth));
		float fade = exp(-(d - dug_start) / max(dug_see_range, 0.01)) * depth_light(depth);
		best = max(best, smoothstep(0.2, 0.8, m.b) * inside * fade);
	}
	return best;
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
	crease = COLOR.b;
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

	// Light down here, and along the view into the ice: looking down, the
	// ice you see through sits deeper and gets less light (so a deep pit
	// fades to dark blue instead of showing its bottom).
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = normalize(world_pos - cam);
	float below = top_y - local_pos.y;
	float light_here = depth_light(below);
	float seen = min(thickness, see_depth);
	float light_seen = depth_light(below + max(-ray.y, 0.0) * seen);
	float open = mix(1.0, crease, crease_strength);
	sun_left = light_here;
	vec3 deep_glow = mix(depth_tint * deep_color, deep_color, light_seen) * light_seen * sky_light;

	vec3 behind = textureLod(screen_tex, uv, detail >= 1 ? blur_lod + f * 3.0 : 0.0).rgb;
	// What's back there was drawn in full sun; it only gets the light of its
	// own depth (pass 4), and a few metres of ice hide it in the glow.
	float behind_y = local_pos.y + ((INV_VIEW_MATRIX * vec4(scene_point(uv, INV_PROJECTION_MATRIX), 1.0)).y - world_pos.y);
	behind *= depth_light(top_y - behind_y);
	vec3 transmit = exp(-absorption * thickness);
	float clear = exp(-thickness / max(see_range, 0.01));
	vec3 glow = deep_glow * 0.6;
	vec3 through = mix(glow, behind * transmit + glow * (1.0 - transmit), clear);
	// Dug space under the ice in front of what's behind (pass 5).
	if (dug_map_on) {
		float jitter = hash(floor(vec3(FRAGCOORD.xy, 0.0)));
		float dug = dug_amount(local_pos, ray, min(dug_reach, thickness), detail >= 2 ? 16 : (detail >= 1 ? 10 : 6), jitter);
		through = mix(through, dug_color * deep_color * 1.6, dug * dug_strength);
	}

	// Most of a dug pit is frosty, where the inclusions can't be seen: skip them.
	float inc = 0.0;
	if (f < 0.9) {
		inc = inclusions(world_pos, ray, detail >= 2 ? 3 : 1) * (1.0 - f);
	}

	// The view through the ice is "emitted" (it is already lit), the surface
	// itself is dark glass (only shows highlights) or white frost. Cut ice
	// also takes some light like snow (cut_diffuse), so facets that face the
	// sun are brighter than ones that face away: you can see the shape.
	float cover = clamp(f * frost_opacity + f * cut_diffuse, 0.0, 1.0);
	// Deeper cut ice is also bluer, a cue that survives the tonemapper.
	vec3 tint = mix(vec3(1.0), deep_layer_tint, layer_shade) * mix(depth_tint, vec3(1.0), light_here);
	ALBEDO = mix(vec3(0.03, 0.06, 0.08) + inc * 0.35, frost_color * tint, cover);
	EMISSION = mix(through, vec3(0.85, 0.93, 1.0) * light_here * sky_light, inc * 0.4) * (1.0 - cover) * open;
	// Opaque to what's behind: the view through is already in EMISSION.
	// (0.9 let every sunlit find deep below show through at 10 %.)
	ALPHA = 1.0;
	ROUGHNESS = mix(0.03, 0.65, f);
	SPECULAR = 0.65;
	// Sky light (ambient) fades with depth and in creases; lamps don't.
	AO = light_here * open;
	AO_LIGHT_AFFECT = 0.0;
	RIM = fresnel * 0.5 * light_here;
	RIM_TINT = 0.7;
	NORMAL_MAP = vec3(0.5 + (n - 0.5) * 0.12 * (1.0 - f), 0.5, 1.0);
}

// Like the built-in lambert + GGX, except that the sun (directional lights)
// fades with depth: ice doesn't cast shadows (too costly), so without this a
// hole's floor was lit as brightly as the surface and depth was unreadable.
void light() {
	float k = LIGHT_IS_DIRECTIONAL ? sun_left : 1.0;
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ndl * k / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = max(dot(NORMAL, h), 0.0);
	// A lamp sits by your eyes, so its mirror glint lands on every glassy
	// facet that faces you and sparkled as white noise (headlamp): lamps get
	// a broader, capped highlight.
	float a = max(ROUGHNESS * ROUGHNESS, LIGHT_IS_DIRECTIONAL ? 0.002 : 0.25);
	float a2 = a * a;
	float d = ndh * ndh * (a2 - 1.0) + 1.0;
	float ggx = a2 / (PI * d * d);
	float vdh = max(dot(VIEW, h), 0.0);
	float fres = 0.04 + 0.96 * pow(1.0 - vdh, 5.0);
	float vis = 0.25 / max(ndl * max(dot(NORMAL, VIEW), 0.0), 0.1);  // rough Smith term
	float spec = ggx * fres * vis;
	if (!LIGHT_IS_DIRECTIONAL) {
		spec = min(spec, 0.5);
	}
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * ndl * spec * k / PI;
}
