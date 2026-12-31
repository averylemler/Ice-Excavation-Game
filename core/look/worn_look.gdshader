// Draws the tools and machines built by MeshForge (see worn_look.gdshaderinc).
shader_type spatial;

#include "res://core/look/worn_look.gdshaderinc"

varying vec3 model_at;
varying float sky;

void vertex() {
	model_at = VERTEX;
	sky = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	Look look = worn_look(model_at, sky, length(fwidth(model_at)), COLOR, UV, UV2);
	ALBEDO = look.albedo;
	METALLIC = look.metallic;
	ROUGHNESS = look.roughness;
	EMISSION = look.emission;
}
