// The built part of a blueprint (BlueprintLook.solid): the machine's own
// colour below the cut plane, nothing above it, with a glowing seam where
// the ice is setting. The cut plane is per instance (clip_plane: xyz =
// normal, w = distance), so one material serves every blueprint.
shader_type spatial;

#include "res://core/look/worn_look.gdshaderinc"

// True for models built by MeshForge, which carry their colours themselves.
uniform bool from_forge = false;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float metallic = 0.0;
uniform float roughness = 0.8;
uniform vec3 emission : source_color = vec3(0.0);
uniform vec3 seam_color : source_color = vec3(0.35, 0.95, 1.0);
instance uniform vec4 clip_plane = vec4(0.0, 1.0, 0.0, 100000.0);

varying vec3 world_pos;
varying vec3 model_at;
varying float sky;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	model_at = VERTEX;
	sky = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	float pixel = length(fwidth(model_at));
	float over = dot(world_pos, clip_plane.xyz) - clip_plane.w;
	if (over > 0.0) {
		discard;
	}
	ALBEDO = albedo.rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	vec3 glow = emission;
	if (from_forge) {
		Look look = worn_look(model_at, sky, pixel, COLOR, UV, UV2);
		ALBEDO = look.albedo;
		METALLIC = look.metallic;
		ROUGHNESS = look.roughness;
		glow = look.emission;
	}
	float seam = 1.0 - smoothstep(0.0, 0.08, -over);
	EMISSION = glow + seam_color * seam * 2.5;
}
