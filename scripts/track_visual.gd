extends RefCounted
## Render-only curvature: collision coordinates remain flat and deterministic.
const SHADER = preload("res://scripts/curved_world.gdshader")
static var initialized := false
static var materials := {}
static var fork_z := -10000.0
static var fork_side := -1.0
static var fork_weight := 0.0
static var traveled := 0.0

static func initialize() -> void:
	if initialized: return
	initialized = true
	RenderingServer.global_shader_parameter_add("oasis_fork", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(-10000, -1, 0))
	RenderingServer.global_shader_parameter_add("oasis_tint", RenderingServer.GLOBAL_VAR_TYPE_COLOR, Color.WHITE)

static func height_at(z: float) -> float:
	var d := maxf(0, 4.0 - z - 10.0)
	return -d * d * 0.0008

static func branch_shape(d: float) -> float:
	var ahead := maxf(0, d)
	return 8.0 * (1.0 - exp(-ahead * ahead / 4050.0))

static func surface_height(z: float) -> float:
	# Match the actual 18 m road triangles, not just the analytical curve.
	var origin := fposmod(27.0 + traveled, 18.0)
	var low := floorf((z - origin) / 18.0) * 18.0 + origin
	return lerpf(height_at(low), height_at(low + 18), (z - low) / 18.0) + 0.09

static func surface_slope(z: float) -> float:
	return (surface_height(z + 0.05) - surface_height(z - 0.05)) / 0.1

static func offset_at(z: float) -> float:
	if fork_weight <= 0.0001: return 0.0
	return fork_side * fork_weight * (branch_shape(fork_z - z) - branch_shape(fork_z - 4.0))

static func set_fork(z: float, side: float, weight: float) -> void:
	fork_z = z
	fork_side = side
	fork_weight = weight
	RenderingServer.global_shader_parameter_set("oasis_fork", Vector3(z, side, weight))

static func apply(root: Node, split_scenery: bool = true) -> void:
	if root is MeshInstance3D and root.mesh:
		for surface in root.mesh.get_surface_count():
			var source: Material = root.get_active_material(surface)
			if not source is StandardMaterial3D: continue
			var key := str(source.get_instance_id()) + str(split_scenery)
			if not materials.has(key):
				var material := ShaderMaterial.new()
				material.shader = SHADER
				material.set_shader_parameter("base_color", source.albedo_color)
				material.set_shader_parameter("vertex_painted", source.vertex_color_use_as_albedo)
				material.set_shader_parameter("glowing", source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
				material.set_shader_parameter("split_scenery", split_scenery)
				material.set_shader_parameter("road_surface", source.albedo_color.is_equal_approx(Color("53646b")))
				material.set_shader_parameter("sand_surface", source.albedo_color.is_equal_approx(Color("c8ac87")))
				materials[key] = material
			root.set_surface_override_material(surface, materials[key])
		root.material_override = null
		# Curvature moves Y and bounded forks move X; Z bounds stay exact.
		var bounds: AABB = root.mesh.get_aabb()
		root.custom_aabb = AABB(bounds.position - Vector3(26, 50, 0), bounds.size + Vector3(52, 50, 0))
		root.extra_cull_margin = 0
	for child in root.get_children(): apply(child, split_scenery)
