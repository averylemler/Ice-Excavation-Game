// The unbuilt part of a blueprint (BlueprintLook.ghost): a see-through,
// glowing outline of the machine above the cut plane (Avery: bright blue).
// Also the placing preview (cut plane far below, red tint when it can't
// go there). clip_plane and tint are per instance.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 clip_plane = vec4(0.0, 1.0, 0.0, -100000.0);
instance uniform vec4 tint : source_color = vec4(0.25, 0.85, 1.0, 1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float over = dot(world_pos, clip_plane.xyz) - clip_plane.w;
	if (over < 0.0) {
		discard;
	}
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint.rgb * (0.6 + 0.9 * rim);
	ALPHA = clamp(0.18 + 0.75 * rim, 0.0, 1.0) * tint.a;
}
