// Scanner highlight: the find's own meshes drawn again, glowing and seen
// through the ice (no depth test). Rim glow so the shape reads clearly.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_back;

uniform vec4 glow_color : source_color = vec4(0.3, 1.0, 0.85, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glow_color.rgb * (0.25 + 1.2 * rim) * strength;
}
