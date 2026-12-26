// Shared by everything in Bearville that is stacked from blocks (ice, wood,
// snow). One block mesh (VillageBlockMesh) is stretched to every size; this
// keeps its rounded edges the same width in metres however it is stretched,
// and gives each face its own flat picture coordinates in metres.
// In the mesh a coordinate of 0.5 is the outside, 0.25 is where the rounding
// starts, and less is in between.

varying vec3 block_pos;         // m from the block's middle
varying flat vec3 block_half;   // half its size, m
varying vec3 block_normal;      // in the block's own directions
varying flat vec3 view_x;       // the block's own directions as the camera sees them
varying flat vec3 view_y;
varying flat vec3 view_z;
varying flat vec4 pick;         // four numbers 0..1, different for each block
varying float up;               // 1 = faces the sky
varying float ground;           // m above the snow

vec4 pick_for(vec3 at) {
	vec4 p = fract(vec4(at.xyzx) * vec4(0.7131, 0.3937, 0.5273, 0.9173) + 0.137);
	p += dot(p, p.wzxy + 19.19);
	return fract((p.xxyz + p.yzzw) * p.zywx);
}

struct Block {
	vec3 half_size;
	vec3 point;
	vec3 normal;
	mat3 turn;
};

// Hands a shaped block on to fragment() (only vertex() may set varyings).
#define KEEP_BLOCK(b) \
	block_half = b.half_size; \
	block_pos = b.point; \
	block_normal = b.normal; \
	pick = pick_for(MODEL_MATRIX[3].xyz); \
	up = (b.turn * b.normal).y; \
	ground = (b.turn * b.point + MODEL_MATRIX[3].xyz).y; \
	view_x = (VIEW_MATRIX * vec4(b.turn[0], 0.0)).xyz; \
	view_y = (VIEW_MATRIX * vec4(b.turn[1], 0.0)).xyz; \
	view_z = (VIEW_MATRIX * vec4(b.turn[2], 0.0)).xyz; \
	VERTEX = b.point / (b.half_size * 2.0); \
	NORMAL = b.normal / (b.half_size * 2.0)

// The point and normal of a corner of the mesh, in metres from the middle.
Block shape_block(vec3 corner, vec3 flat_normal, mat4 model, float bevel, bool sharp) {
	Block shaped;
	vec3 size = vec3(length(model[0].xyz), length(model[1].xyz), length(model[2].xyz));
	vec3 block_half_size = size * 0.5;
	float b = min(bevel, min(block_half_size.x, min(block_half_size.y, block_half_size.z)) * 0.98);
	vec3 inner = block_half_size - b;
	vec3 a = abs(corner);
	vec3 far = mix(inner * a * 4.0, mix(inner, block_half_size, (a - 0.25) * 4.0), step(0.2501, a));
	vec3 at = sign(corner) * far;
	vec3 core = clamp(at, -inner, inner);
	vec3 out_by = at - core;
	vec3 normal = length(out_by) > 0.00001 ? normalize(out_by) : vec3(0.0, 1.0, 0.0);
	vec3 point = core + normal * b;
	if (min(a.x, min(a.y, a.z)) > 0.49 && sharp) { // a sharp corner: the block for far away
		point = sign(corner) * block_half_size;
		normal = flat_normal;
	}
	shaped.half_size = block_half_size;
	shaped.point = point;
	shaped.normal = normal;
	shaped.turn = mat3(model[0].xyz / size.x, model[1].xyz / size.y, model[2].xyz / size.z);
	return shaped;
}

// Picture coordinates (m) on the face this pixel is on, and the directions
// they run in as the camera sees them.
void face_of(out vec2 at, out vec3 along, out vec3 upward) {
	vec3 n = abs(block_normal);
	if (n.x > n.y && n.x > n.z) {
		at = block_pos.zy; along = view_z; upward = view_y;
	} else if (n.y > n.z) {
		at = block_pos.xz; along = view_x; upward = view_z;
	} else {
		at = block_pos.xy; along = view_x; upward = view_y;
	}
}

// How close (m) this pixel is to the nearest edge of its face.
float to_edge() {
	vec3 d = block_half - abs(block_pos);
	return max(min(d.x, d.y), min(max(d.x, d.y), d.z));
}
