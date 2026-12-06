shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert_wrap, specular_disabled;
global uniform vec3 oasis_fork;
global uniform vec4 oasis_tint;
uniform vec4 base_color : source_color = vec4(1.0);
uniform bool vertex_painted = false;
uniform bool glowing = false;
uniform bool split_scenery = true;
uniform bool road_surface = false;
uniform bool sand_surface = false;
varying float original_height;
varying float road_x;
varying vec3 paint;
varying float surface_role;
float branch(float d) { float a = max(0.0, d); return 8.0 * (1.0 - exp(-a * a / 4050.0)); }
void vertex() {
	vec3 original = VERTEX;
	original_height = VERTEX.y;
	road_x = VERTEX.x;
	paint = COLOR.rgb;
	int tag = int(round(COLOR.a * 8.0));
	float scenery_side = vertex_painted ? float(tag % 3 - 1) : 0.0;
	surface_role = vertex_painted ? float(tag / 3) : (sand_surface ? 2.0 : (road_surface ? 1.0 : 0.0));
	float d = max(0.0, -VERTEX.z - 6.0);
	VERTEX.y -= d * d * 0.0008;
	float dx_dz = 0.0;
	// The usual straight section needs no exponential fork calculations.
	if (oasis_fork.z > 0.0001) {
		float curve = branch(oasis_fork.x - VERTEX.z);
		VERTEX.x += oasis_fork.y * oasis_fork.z * (curve - branch(oasis_fork.x - 4.0));
		if (abs(scenery_side) < 0.5 && original.y > 8.4 && abs(original.x) > 4.0) {
			scenery_side = sign(original.x);
		}
		if (split_scenery && scenery_side * oasis_fork.y < -0.5) {
			VERTEX.x -= 2.0 * oasis_fork.y * oasis_fork.z * curve;
		}
		float a = max(0.0, oasis_fork.x - VERTEX.z);
		dx_dz = -oasis_fork.y * oasis_fork.z * 16.0 * a / 4050.0 * exp(-a * a / 4050.0);
	}
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z - dx_dz * NORMAL.x - 0.0016 * d * NORMAL.y));
}
void fragment() {
	bool sand = surface_role > 1.5;
	bool road = surface_role > 0.5 && surface_role < 1.5;
	ALBEDO = (vertex_painted ? paint : base_color.rgb) * mix(vec3(1.0), oasis_tint.rgb, sand ? 0.15 : 0.32);
	if (!sand && !glowing) { ALBEDO *= mix(0.96, 1.0, smoothstep(0.1, 3.0, original_height)); }
	if (road) { float lane = mod(road_x + 1.5, 3.0) - 1.5; float wear = max(0.0, 1.0 - lane * lane); ALBEDO *= 1.0 - 0.025 * wear * wear; }
	ROUGHNESS = 0.97;
	SPECULAR = 0.0;
	if (glowing) { EMISSION = ALBEDO * 0.32; }
}
