extends RefCounted
## Render-only curvature: collision coordinates remain flat and deterministic.
const SHADER = preload("res://scripts/curved_world.gdshader")
static var initialized := false
static var materials := {}
static var fork_z := -10000.0
static var fork_side := -1.0
static var fork_weight := 0.0

static func initialize() -> void:
	if initialized: return
	initialized = true
	RenderingServer.global_shader_parameter_add("oasis_fork", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(-10000, -1, 0))
	RenderingServer.global_shader_parameter_add("oasis_tint", RenderingServer.GLOBAL_VAR_TYPE_COLOR, Color.WHITE)

static func height_at(z: float) -> float:
	var d := maxf(0, 4.0 - z - 10.0)
	return -d * d * 0.0015

static func branch_shape(d: float) -> float:
	return pow(maxf(0, d), 1.4) * 0.065

static func offset_at(z: float) -> float:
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
				material.set_shader_parameter("glowing", source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
				material.set_shader_parameter("split_scenery", split_scenery)
				materials[key] = material
			root.set_surface_override_material(surface, materials[key])
		root.material_override = null
		root.extra_cull_margin = 140
	for child in root.get_children(): apply(child, split_scenery)
