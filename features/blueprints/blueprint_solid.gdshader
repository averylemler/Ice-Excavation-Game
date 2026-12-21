// The built part of a blueprint (BlueprintLook.solid): the machine's own
// colour below the cut plane, nothing above it, with a glowing seam where
// the ice is setting. The cut plane is per instance (clip_plane: xyz =
// normal, w = distance), so one material serves every blueprint.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float metallic = 0.0;
uniform float roughness = 0.8;
uniform vec3 emission : source_color = vec3(0.0);
uniform vec3 seam_color : source_color = vec3(0.35, 0.95, 1.0);
instance uniform vec4 clip_plane = vec4(0.0, 1.0, 0.0, 100000.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float over = dot(world_pos, clip_plane.xyz) - clip_plane.w;
	if (over > 0.0) {
		discard;
	}
	ALBEDO = albedo.rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	float seam = 1.0 - smoothstep(0.0, 0.08, -over);
	EMISSION = emission + seam_color * seam * 2.5;
}
