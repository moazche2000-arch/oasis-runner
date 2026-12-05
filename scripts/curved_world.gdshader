shader_type spatial;
render_mode world_vertex_coords;
global uniform vec3 oasis_fork;
global uniform vec4 oasis_tint;
uniform vec4 base_color : source_color = vec4(1.0);
uniform bool glowing = false;
uniform bool split_scenery = true;
float branch(float d) { return pow(max(0.0, d), 1.4) * 0.065; }
void vertex() {
	float d = max(0.0, 4.0 - VERTEX.z - 10.0);
	VERTEX.y -= d * d * 0.0015;
	VERTEX.x += oasis_fork.y * oasis_fork.z * (branch(oasis_fork.x - VERTEX.z) - branch(oasis_fork.x - 4.0));
	// Leave a corridor for the other branch instead of driving it into buildings.
	float scenery_side = (COLOR.r - 0.5) * 2.0;
	if (split_scenery && scenery_side * oasis_fork.y < -0.5) {
		VERTEX.x -= 2.0 * oasis_fork.y * oasis_fork.z * branch(oasis_fork.x - VERTEX.z);
	}
	float dx_dz = -oasis_fork.y * oasis_fork.z * 0.091 * pow(max(0.001, oasis_fork.x - VERTEX.z), 0.4);
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z - dx_dz * NORMAL.x - 0.003 * d * NORMAL.y));
}
void fragment() {
	ALBEDO = base_color.rgb * mix(vec3(1.0), oasis_tint.rgb, 0.55);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	if (glowing) { EMISSION = ALBEDO * 0.6; }
}
