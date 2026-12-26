// The surface of every tool and machine built by MeshForge: paint that has
// chipped to bare metal on the edges, brushed steel, wood grain, grime and
// (outdoors) a dusting of snow. One material draws a whole model, because
// each vertex says what it is made of:
//   COLOR.rgb = colour, COLOR.a = 1 on worn edges
//   UV  = metallic, roughness
//   UV2 = glow strength, wood grain (1 = wood, running along Y)
// Shared by worn_look.gdshader and the blueprint shader.

uniform float detail = 8.0; // spots per metre
uniform float wear : hint_range(0.0, 1.0) = 0.6;
uniform float grime : hint_range(0.0, 1.0) = 0.35;
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 bare_metal : source_color = vec3(0.66, 0.68, 0.71);

struct Look {
	vec3 albedo;
	float metallic;
	float roughness;
	vec3 emission;
};

float look_hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float look_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(look_hash(i), look_hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(look_hash(i + vec3(0.0, 1.0, 0.0)), look_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(look_hash(i + vec3(0.0, 0.0, 1.0)), look_hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(look_hash(i + vec3(0.0, 1.0, 1.0)), look_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// p = place on the model, up = how much the surface faces the sky,
// pixel = how much of the model one screen pixel covers (fades fine detail).
Look worn_look(vec3 p, float up, float pixel, vec4 color, vec2 surface, vec2 extra) {
	Look look;
	look.albedo = pow(color.rgb, vec3(2.2));
	look.metallic = surface.x;
	look.roughness = surface.y;
	look.emission = look.albedo * extra.x;
	float near = clamp(1.4 - pixel * detail * 1.6, 0.0, 1.0);
	float fine = mix(0.5, look_noise(p * detail * 3.1), near);
	float broad = look_noise(p * detail * 0.55 + 7.0);
	float solid = 1.0 - step(0.01, extra.x);

	// Wood: long streaks along the handle.
	float streak = mix(0.5, look_noise(p * detail * vec3(9.0, 0.7, 9.0)), near);
	look.albedo *= mix(1.0, 0.62 + 0.62 * streak, extra.y);

	// Grime gathers in soft patches, and steel gets smudged.
	float dirt = smoothstep(0.35, 0.85, broad * 0.65 + fine * 0.35) * grime * solid;
	look.albedo *= 1.0 - 0.45 * dirt;
	look.roughness = clamp(look.roughness + (fine - 0.5) * 0.18 + dirt * 0.2, 0.04, 1.0);

	// Edges knocked back to bare metal (or pale wood).
	float chipped = smoothstep(0.42, 0.56, color.a * (0.45 * wear + 0.55 * fine + 0.12 * broad)) * solid;
	vec3 under = mix(bare_metal * bare_metal, look.albedo * 1.5, extra.y);
	look.albedo = mix(look.albedo, under, chipped * 0.85);
	look.metallic = mix(look.metallic, 0.85 * (1.0 - extra.y), chipped);
	look.roughness = mix(look.roughness, 0.38, chipped * (1.0 - extra.y));

	// Snow settles on what faces the sky.
	float cover = smoothstep(0.62, 0.95, up) * smoothstep(1.0 - snow, 1.25 - snow, broad * 0.75 + fine * 0.3) * solid;
	look.albedo = mix(look.albedo, vec3(0.86, 0.91, 0.97), cover);
	look.metallic *= 1.0 - cover;
	look.roughness = mix(look.roughness, 0.9, cover);
	return look;
}
