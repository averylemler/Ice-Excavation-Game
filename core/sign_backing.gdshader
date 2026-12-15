shader_type spatial;
// Rounded backing behind a world sign's text (core/sign_tag.gd): a soft
// panel with a thin light border. Faces the camera when `billboard` is on.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 fill : source_color = vec4(0.07, 0.14, 0.22, 0.78);
uniform vec4 border : source_color = vec4(0.67, 0.9, 1.0, 0.6);
uniform vec2 size = vec2(1.0, 0.5);       // metres
uniform float radius = 0.08;              // metres
uniform float border_width = 0.012;       // metres
uniform bool billboard = true;
uniform float fade = 1.0;                 // 0..1, set by the sign for distance fading

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 q = abs(p) - (size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float aa = fwidth(d);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float rim = smoothstep(-border_width - aa, -border_width + aa, d);
	vec4 c = mix(fill, border, rim);
	ALBEDO = c.rgb;
	ALPHA = c.a * inside * fade;
}
