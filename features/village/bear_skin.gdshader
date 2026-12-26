shader_type spatial;
// The bear under its fur, and all of it from far away. COLOR: fur colour, and
// how much of it is fur (a); the rest (nose, eyes, claws) shows the picture.
// UV2.x: how shiny (eyes 1, nose and claws less).

uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tone : source_color = vec3(1.0);

void fragment() {
	vec3 bare = texture(colors, UV).rgb;
	float shine = UV2.x;
	bare = mix(bare, bare * bare * 0.6, smoothstep(0.8, 1.0, shine));
	ALBEDO = mix(bare, pow(COLOR.rgb, vec3(2.2)) * tone * 0.94, COLOR.a);
	ROUGHNESS = mix(0.95, 0.12, shine);
	SPECULAR = mix(0.2, 0.42, shine);
	RIM = 0.3 * COLOR.a;
	RIM_TINT = 0.6;
}
