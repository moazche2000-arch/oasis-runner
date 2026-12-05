shader_type spatial;
render_mode world_vertex_coords;
global uniform vec3 oasis_fork;
global uniform vec4 oasis_tint;
uniform vec4 base_color : source_color = vec4(1.0);
uniform bool glowing = false;
uniform bool split_scenery = true;
uniform bool road_surface = false;
uniform bool sand_surface = false;
varying float original_height;
varying float road_x;
float branch(float d) { float a = max(0.0, d); return 8.0 * (1.0 - exp(-a * a / 4050.0)); }
void vertex() {
	vec3 original = VERTEX;	original_height = VERTEX.y;	road_x = VERTEX.x;
	float d = max(0.0, 4.0 - VERTEX.z - 10.0);
	VERTEX.y -= d * d * 0.0008;
	VERTEX.x += oasis_fork.y * oasis_fork.z * (branch(oasis_fork.x - VERTEX.z) - branch(oasis_fork.x - 4.0));
	// Leave a corridor for the other branch instead of driving it into buildings.
	float scenery_side = (COLOR.r - 0.5) * 2.0;
	// The overhead bridge widens with its posts instead of leaving an open end.
	if (abs(scenery_side) < 0.5 && original.y > 8.4 && abs(original.x) > 4.0) {
		scenery_side = sign(original.x);
	}
	if (split_scenery && scenery_side * oasis_fork.y < -0.5) {
		VERTEX.x -= 2.0 * oasis_fork.y * oasis_fork.z * branch(oasis_fork.x - VERTEX.z);
	}
	float a = max(0.0, oasis_fork.x - VERTEX.z);
	float dx_dz = -oasis_fork.y * oasis_fork.z * 16.0 * a / 4050.0 * exp(-a * a / 4050.0);
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z - dx_dz * NORMAL.x - 0.0016 * d * NORMAL.y));
}
void fragment() {
	ALBEDO = base_color.rgb * mix(vec3(1.0), oasis_tint.rgb, sand_surface ? 0.18 : 0.55);
	if (!sand_surface && !glowing) { ALBEDO *= mix(0.84, 1.0, smoothstep(0.1, 3.0, original_height)); }
	if (road_surface) { float lane = mod(road_x + 1.5, 3.0) - 1.5; ALBEDO *= 1.0 - 0.04 * exp(-lane * lane * 4.0); }
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	if (glowing) { EMISSION = ALBEDO * 0.6; }
}
