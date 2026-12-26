shader_type spatial;
render_mode cull_disabled;
// What bears wear. kind: 0 scarf (Tripo's knit, dyed), 1 safety vest, 2 hard
// hat, 3 smock, 4 beret. UV: metres round and up for sewn clothes.
// UV2: x metres round from the middle of the front, y metres from the hem;
// hat: x 1 on the band.

uniform int kind = 0;
uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 dye : source_color = vec3(0.8, 0.1, 0.1);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float weave(vec2 uv, float threads, float near) {
	vec2 w = sin(uv * threads * PI);
	return mix(0.5, 0.5 + 0.5 * w.x * w.y, near);
}

void fragment() {
	float near = 1.0 - smoothstep(0.0006, 0.0025, length(fwidth(UV)));
	vec3 color = dye;
	float rough = 0.95;
	float bump = 1.0;
	if (kind == 0) {
		vec3 knit = texture(colors, UV).rgb;
		color = dye * clamp(max(knit.r, max(knit.g, knit.b)) * 1.45, 0.12, 1.3);
	} else if (kind == 1) {
		bump = mix(0.82, 1.08, weave(UV, 260.0, near));
		rough = 0.8;
		float from_zip = UV2.x;
		float up = UV2.y;
		float across = step(0.075, up) * step(up, 0.125) + step(0.215, up) * step(up, 0.265);
		float down = step(0.13, from_zip) * step(from_zip, 0.18) * step(0.265, up);
		float edge = 1.0 - smoothstep(0.010, 0.014, min(from_zip, up));
		if (max(across, down) > 0.5) {  // silver tape
			color = vec3(0.72, 0.75, 0.78) * mix(0.93, 1.05, hash(floor(UV * 900.0)));
			rough = 0.32;
			METALLIC = 0.35;
			bump = 1.0;
		}
		if (edge > 0.5) {
			color = vec3(0.05);
		}
		if (from_zip < 0.006) {
			color = vec3(0.5);
			METALLIC = 0.8;
			rough = 0.35;
		}
	} else if (kind == 2) {
		rough = 0.28;
		color = mix(dye, vec3(0.06), UV2.x);
	} else if (kind == 3) {
		bump = mix(0.84, 1.06, weave(UV, 210.0, near)) * mix(0.93, 1.03, hash(floor(UV * vec2(500.0, 30.0))));
		// Dried paint, wiped on the front.
		float side = UV.x < 1.41372 ? UV2.x : -UV2.x;
		for (int i = 0; i < 16; i++) {
			vec2 r = vec2(hash(vec2(float(i), 3.0)), hash(vec2(float(i), 11.0)));
			vec2 at = vec2((r.x - 0.5) * 0.56, 0.06 + r.y * 0.42);
			vec2 off = (vec2(side, UV2.y) - at) * vec2(1.0, 0.7 + 0.5 * r.x);
			float size = 0.012 + 0.026 * hash(vec2(float(i), 19.0));
			float edge = size * (0.85 + 0.1 * sin(atan(off.y, off.x) * 3.0 + float(i)) + 0.07 * sin(atan(off.y, off.x) * 7.0));
			if (length(off) < edge) {
				vec3 paints[4] = {vec3(0.05, 0.24, 0.6), vec3(0.72, 0.28, 0.04), vec3(0.08, 0.35, 0.12), vec3(0.75, 0.55, 0.08)};
				color = paints[i % 4];
				rough = 0.55;
			}
		}
	} else {
		bump = mix(0.8, 1.05, hash(floor(UV * 700.0)));
	}
	ALBEDO = color * bump;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	if (kind != 2) {
		RIM = 0.25;
		RIM_TINT = 0.8;
	}
	if (!FRONT_FACING) {
		ALBEDO *= 0.5;
	}
}
