// Sunlight falling in through the museum's windows, as faint shafts. Each
// shaft starts at a window; its far end (vertex colour alpha 0) is pushed
// along the sunlight, so the shafts swing through the hall with the sun and
// only the windows the sun shines on have one. Set by MuseumLight.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 shaft_color : source_color = vec3(1.0, 0.95, 0.84);
uniform float strength = 0.1;
uniform float reach = 11.0;
// Which way the sunlight travels, in museum space, and how strong the sun is
// (0 = no sun: night).
uniform vec3 sun_way = vec3(0.0, -0.7, -0.7);
uniform float sun_power : hint_range(0.0, 1.0) = 1.0;

varying float along;  // 0 at the window .. 1 at the far end
varying float lit;

void vertex() {
	along = 1.0 - COLOR.a;
	lit = smoothstep(0.05, 0.4, dot(NORMAL, -sun_way)) * sun_power;
	VERTEX += sun_way * reach * along;
	if (lit <= 0.0) {
		VERTEX = vec3(0.0, -100.0, 0.0);
	}
}

void fragment() {
	vec3 side = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float edge_on = abs(dot(side, VIEW));
	ALBEDO = shaft_color;
	ALPHA = strength * lit * pow(1.0 - along, 1.4) * smoothstep(0.0, 0.7, edge_on);
}
