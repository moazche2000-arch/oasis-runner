extends Node3D

const Routes = preload("res://scripts/routes.gd")
const TrackVisual = preload("res://scripts/track_visual.gd")
const Art = preload("res://scripts/art.gd")
const BAKED_CITY = preload("res://assets/baked/city.scn")
const LENGTH := 18.0
const COUNT := 14
var segments: Array[Node3D] = []
var camera: Camera3D
var camera_aim := Vector3.ZERO
var fork_signs := {}
var environment: WorldEnvironment
var rng := RandomNumberGenerator.new()
var traveled := 0.0
var fork_root: Node3D
var other_arm: Node3D
var fork_position := -10000.0
var fork_side := -1.0
var fork_target_side := -1.0
var fork_visual := false
var theme_tint := Color.WHITE
var target_tint := Color.WHITE
var target_fog := Color("c6b1a0")
var signs: Array[Label3D] = []
var garden_accents: Array[Node3D] = []
var market_accents: Array[Node3D] = []
var bake_mode := false
var mobile_profile := OS.has_feature("mobile") or "--mobile-preview" in OS.get_cmdline_user_args()

func _ready() -> void:
	if bake_mode:
		build_procedural()
		return
	TrackVisual.initialize()
	TrackVisual.traveled = traveled
	TrackVisual.set_fork(-10000, -1, 0)
	var city := BAKED_CITY.instantiate()
	add_child(city)
	for i in COUNT:
		segments.append(city.get_node("Chunk%02d" % i))
	camera = city.get_node("Camera")
	camera.far = 700
	environment = city.get_node("Environment")
	_apply_soft_rendering(city)
	_build_route_accents()
	for chunk in segments: TrackVisual.apply(chunk)
	_collect_signs(city)
	_hide_underlay(city)
	_build_ground()
	_build_fork()
	if mobile_profile:
		Engine.max_fps = 60
		for child in city.get_children():
			if child is DirectionalLight3D: child.shadow_enabled = false
	set_camera(0, 0, 0, true)

func _apply_soft_rendering(city: Node3D) -> void:
	# Apply at runtime so the existing Android launcher also receives the improvement.
	get_viewport().msaa_3d = Viewport.MSAA_2X if mobile_profile else Viewport.MSAA_4X
	get_viewport().scaling_3d_scale = 0.85 if mobile_profile else 1.0
	var env := environment.environment
	env.ambient_light_energy = 0.60
	env.ambient_light_color = Color("d8e0df")
	env.fog_light_color = Color("c6b1a0")
	env.fog_light_energy = 0.60
	env.fog_density = 0.0038
	env.fog_sky_affect = 0.25
	var sky_material := env.sky.sky_material as ProceduralSkyMaterial
	if sky_material:
		sky_material.sky_top_color = Color("6d879b")
		sky_material.sky_horizon_color = Color("e8bf96")
		sky_material.ground_bottom_color = Color("c3a276")
		sky_material.ground_horizon_color = Color("d8bc96")
		sky_material.sky_curve = 0.28
	for child in city.get_children():
		if child is DirectionalLight3D:
			if child.light_energy > 0.5:
				child.light_energy = 0.72
				child.light_color = Color("ffe1ba")
				child.shadow_opacity = 0.42
			else:
				child.light_energy = 0.24
				child.light_color = Color("c1d8dc")
	Art.soften_materials(city)

func build_procedural() -> void:
	rng.seed = 90721
	_build_sky()
	for i in COUNT:
		var chunk := Node3D.new()
		add_child(chunk)
		chunk.position.z = 18.0 - i * LENGTH
		_build_chunk(chunk, i)
		_batch_chunk(chunk)
		segments.append(chunk)
	_build_horizon()
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.fov = 66
	camera.far = 280
	set_camera(0, 0, 0, true)

func _build_sky() -> void:
	environment = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = Color("26394f")
	material.sky_horizon_color = Color("eb9179")
	material.sky_curve = 0.19
	material.ground_bottom_color = Color("172d3c")
	material.ground_horizon_color = Color("df8b76")
	sky.sky_material = material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b5d5e6")
	env.ambient_light_energy = 0.37
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("b7837b")
	env.fog_light_energy = 0.7
	env.fog_density = 0.0033
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -35, 0)
	sun.light_color = Color("ffd2a1")
	sun.light_energy = 1.05
	sun.shadow_bias = 0.07
	sun.shadow_normal_bias = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 140, 0)
	fill.light_color = Color("68c6db")
	fill.light_energy = 0.25
	add_child(fill)

func _build_horizon() -> void:
	# Layered dune silhouettes meet a warm sand-colored lower sky.
	var sun := Art.cylinder(self, Vector3(-80, 44, -360), 24, 0.2, "ffdaa2")
	sun.rotation.x = PI / 2
	sun.material_override = Art.mat("ffdaa2", true)
	for layer in 3:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		for i in 81:
			var x := -640.0 + i * 16
			var ridge := -10.0 + sin(x * 0.011 + layer * 1.8) * 8.0 + sin(x * 0.025 + layer * 2.2) * 3.0 + layer * 4.0
			var z := -260.0 - layer * 85
			vertices.append(Vector3(x, ridge, z))
			vertices.append(Vector3(x, -300, z))
			normals.append(Vector3.FORWARD)
			normals.append(Vector3.FORWARD)
			if i > 0:
				var n := (i - 1) * 2
				indices.append_array(PackedInt32Array([n, n + 1, n + 2, n + 2, n + 1, n + 3]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var dune := ArrayMesh.new()
		dune.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := Art.mat(["b99a73", "c5aa84", "d3ba97"][layer], true)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		Art.mesh(self, dune, Vector3.ZERO, material)

func _build_chunk(c: Node3D, index: int) -> void:
	Art.box(c, Vector3(0, -0.40, 0), Vector3(10.5, 0.8, LENGTH), "273c49")
	var asphalt := Art.box(c, Vector3(0, 0.06, 0), Vector3(9.15, 0.06, LENGTH - 0.08), "53646b")
	asphalt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		Art.rounded_box(c, Vector3(side * 4.98, 0.12, 0), Vector3(0.65, 0.28, LENGTH), "d9c5a1", 0.12)
		var rail := Art.capsule(c, Vector3(side * 5.25, 0.68, 0), 0.07, LENGTH, "79978b")
		rail.rotation.x = PI / 2
		for z in [-6.0, 3.0]:
			Art.cylinder(c, Vector3(side * 5.25, 0.4, z), 0.07, 0.8, "658374")
		Art.box(c, Vector3(side * 3.0, 0.11, 0), Vector3(0.06, 0.02, LENGTH), "8f9995").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for z in [-6.0, 0.0, 6.0]:
			Art.box(c, Vector3(side * 1.5, 0.11, z), Vector3(0.07, 0.02, 2.6), "d5c0a2").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var x: float = side * rng.randf_range(9.5, 14.0)
		_building(c, Vector3(x, -2, rng.randf_range(-3, 3)), rng.randf_range(6, 19), index)
		_building(c, Vector3(side * rng.randf_range(22, 33), -6, -5), rng.randf_range(16, 34), index + 3)
		if index % 2 == 0:
			_palm(c, Vector3(side * 6.8, -0.5, -6))
		if index % 3 == 1:
			Art.box(c, Vector3(side * 5.8, 3.1, 0), Vector3(0.15, 6.2, 0.15), "254452")
			Art.box(c, Vector3(side * 5.5, 6.1, 0), Vector3(1.1, 0.15, 1), "63ddce", true)
	if index % 4 == 2:
		for side in [-1.0, 1.0]:
			Art.box(c, Vector3(side * 6.0, 4.6, -7), Vector3(0.5, 9.2, 0.7), "244451")
		Art.box(c, Vector3(0, 9.1, -7), Vector3(12.5, 0.8, 1.2), "244451")
		Art.box(c, Vector3(0, 8.65, -6.35), Vector3(10.5, 0.08, 0.08), "64ddcc", true)
		Art.sign_text(c, "الواحة", Vector3(0, 9.15, -6.35), Color("e8d7ad"), 60)

func _building(parent: Node3D, pos: Vector3, h: float, index: int) -> void:
	var b := Node3D.new()
	parent.add_child(b)
	b.position = pos
	var colors := ["baaa8e", "bd957e", "aeb3a0", "c69e7b", "a88c7c"]
	var w := rng.randf_range(4.5, 6.5)
	var d := rng.randf_range(6, 10)
	Art.rounded_box(b, Vector3(0, h / 2, 0), Vector3(w, h, d), colors[index % colors.size()], 0.50)
	Art.rounded_box(b, Vector3(0, h - 0.08, 0), Vector3(w + 0.20, 0.35, d + 0.20), "d6c29e", 0.17)
	if index % 3 != 1:
		Art.cylinder(b, Vector3(0, h + 0.16, 0), w * 0.40, 0.38, "ccb38d")
		Art.ellipsoid(b, Vector3(0, h + 0.22, 0), Vector3(w * 0.83, w * 0.65, w * 0.83), "709a8b" if index % 2 == 0 else "cbb18b")
		Art.sphere(b, Vector3(0, h + w * 0.36, 0), 0.13, "b3955d")
	else:
		Art.rounded_box(b, Vector3(-w * 0.21, h + 0.55, 0), Vector3(w * 0.4, 0.8, d * 0.4), "c5ac8a", 0.25)
	for floor_index in int(h / 2.8):
		var y := 1.2 + floor_index * 2.8
		for column in [-1.0, 1.0]:
			Art.arch(b, Vector3(column * w * 0.24, y, d / 2 + 0.025), 0.95, 1.55, "365b59", "e0cfaa")
			Art.rounded_box(b, Vector3(column * w * 0.24, y - 0.04, d / 2 + 0.12), Vector3(1.18, 0.13, 0.28), "d8c29b", 0.055)
		for column in [-1.0, 0.0, 1.0]:
			var window := Node3D.new()
			b.add_child(window)
			window.position = Vector3(-signf(pos.x) * (w / 2 + 0.025), y, column * d * 0.29)
			window.rotation.y = -signf(pos.x) * PI / 2
			Art.arch(window, Vector3.ZERO, 0.95, 1.55, "375b58", "ddc8a2")
	Art.arch(b, Vector3(0, 0.15, d / 2 + 0.03), 1.40, 2.45, "765c44", "dfcba2")
	if index % 3 == 0:
		Art.rounded_box(b, Vector3(0, h * 0.70, d / 2 + 0.18), Vector3(w * 0.78, 1.0, 0.20), "526f64", 0.18)
		Art.sign_text(b, "سوق النخيل", Vector3(0, h * 0.70, d / 2 + 0.30), Color("ffe0a5"), 42)

func _palm(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	Art.tube(root, PackedVector3Array([Vector3.ZERO, Vector3(0.08, 1.4, 0.06), Vector3(0.27, 3.0, 0.10), Vector3(0.25, 4.5, 0.03), Vector3(0, 5.6, 0)]), 0.18, "907352", 0.52)
	for i in 9:
		var frond := Node3D.new()
		root.add_child(frond)
		frond.position.y = 5.6
		frond.rotation.y = i * TAU / 9.0
		var spine := PackedVector3Array()
		for j in 12:
			var t := j / 11.0
			spine.append(Vector3(0, sin(t * PI) * 0.65 - t * t * 1.5, -t * 3.0))
		Art.tube(frond, spine, 0.035, "6a8d58", 0.15)
		for j in range(1, 11):
			var t := j / 11.0
			var start := spine[j]
			var spread := sin(t * PI) * 0.64
			for side in [-1.0, 1.0]:
				var tip := start + Vector3(side * spread, -0.12, -0.40)
				var middle := (start + tip) / 2 + Vector3(0, 0.07, 0)
				Art.triangle(frond, PackedVector3Array([start, middle + Vector3(0, 0, 0.08), tip, start, tip, middle - Vector3(0, 0, 0.08)]), "4c8661" if i % 2 == 0 else "61966a")
	for i in 5:
		Art.ellipsoid(root, Vector3(sin(i * 1.8) * 0.20, 5.35, cos(i * 1.8) * 0.20), Vector3(0.20, 0.28, 0.20), "7a8d4e")
## Bake static city geometry by material, preserving the tile's local transform.
## This keeps the full art detail while avoiding thousands of individual draws.
func _batch_chunk(chunk: Node3D) -> void:
	var source: Array[MeshInstance3D] = []
	_collect_meshes(chunk, source)
	var groups := {}
	for instance in source:
		var material := instance.material_override
		# Opaque city colors live in vertices, so walls/windows share a draw.
		var painted: bool = material is StandardMaterial3D and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		var key := ("paint:" + str(material.shading_mode) if painted else str(material.get_instance_id())) + ":" + str(instance.cast_shadow)
		if not groups.has(key):
			var shared: Material = material
			if painted:
				shared = StandardMaterial3D.new()
				shared.vertex_color_use_as_albedo = true
				shared.shading_mode = material.shading_mode
			groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "material": shared, "cast": instance.cast_shadow}
		var group: Dictionary = groups[key]
		var vertices: PackedVector3Array = group.v
		var normals: PackedVector3Array = group.n
		var colors: PackedColorArray = group.c
		var indices: PackedInt32Array = group.i
		var transform_local := chunk.global_transform.affine_inverse() * instance.global_transform
		var normal_basis := transform_local.basis.inverse().transposed()
		var side := signf(transform_local.origin.x) if absf(transform_local.origin.x) > 5.5 else 0.0
		var paint: Color = material.albedo_color if painted else Color.WHITE
		var role := 1 if material.albedo_color.is_equal_approx(Color("53646b")) else (2 if material.albedo_color.is_equal_approx(Color("c8ac87")) else 0)
		# Alpha is metadata; the opaque shader decodes side and road/sand role.
		paint.a = (side + 1.0 + 3.0 * role) / 8.0 if painted else 1.0
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var surface_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var offset := vertices.size()
			for i in points.size():
				vertices.append(transform_local * points[i])
				normals.append((normal_basis * surface_normals[i]).normalized() if i < surface_normals.size() else Vector3.UP)
				colors.append(paint)
			if arrays[Mesh.ARRAY_INDEX] != null and arrays[Mesh.ARRAY_INDEX].size() > 0:
				for index in arrays[Mesh.ARRAY_INDEX]: indices.append(offset + index)
			else:
				for index in points.size(): indices.append(offset + index)
		group.v = vertices
		group.n = normals
		group.c = colors
		group.i = indices
		instance.get_parent().remove_child(instance)
		instance.queue_free()
	for group in groups.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group.v
		arrays[Mesh.ARRAY_NORMAL] = group.n
		arrays[Mesh.ARRAY_COLOR] = group.c
		arrays[Mesh.ARRAY_INDEX] = group.i
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		# Offline simplification: retain the rounded near model, cheaper distant LODs.
		importer.generate_lods(60.0, 0.0, [])
		var merged := importer.get_mesh()
		var instance := Art.mesh(chunk, merged, Vector3.ZERO, group.material)
		instance.cast_shadow = group.cast

func _collect_meshes(parent: Node3D, result: Array[MeshInstance3D]) -> void:
	for child in parent.get_children():
		if child is MeshInstance3D:
			result.append(child)
		elif child is Node3D:
			_collect_meshes(child, result)

func advance(amount: float) -> void:
	traveled += amount
	TrackVisual.traveled = traveled
	if fork_visual:
		fork_position += amount
		fork_side = move_toward(fork_side, fork_target_side, amount * 0.13)
		var weight := 1.0 - smoothstep(44.0, 160.0, fork_position - 4.0)
		TrackVisual.set_fork(fork_position, fork_side, weight)
		fork_root.position.z = fork_position
		other_arm.scale.x = -fork_side
		if weight <= 0:
			fork_visual = false
			fork_root.hide()
	if not theme_tint.is_equal_approx(target_tint):
		theme_tint = theme_tint.lerp(target_tint, minf(1, amount * 0.035))
		RenderingServer.global_shader_parameter_set("oasis_tint", theme_tint)
	var env := environment.environment
	if not env.fog_light_color.is_equal_approx(target_fog):
		env.fog_light_color = env.fog_light_color.lerp(target_fog, minf(1, amount * 0.035))
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	if sky and not sky.sky_horizon_color.is_equal_approx(target_fog.lightened(0.12)):
		sky.sky_horizon_color = sky.sky_horizon_color.lerp(target_fog.lightened(0.12), minf(1, amount * 0.035))
	var wrapped: Array[Node3D] = []
	for c in segments:
		c.position.z += amount
		if c.position.z > 36:
			c.position.z -= LENGTH * COUNT
			wrapped.append(c)
		c.visible = c.position.z >= -200
	for sign in signs:
		var base: Vector3 = sign.get_meta("track_base")
		var p: Vector3 = sign.get_parent().to_global(base)
		var scenery_side := signf(p.x) if absf(p.x) > 5.5 else 0.0
		if TrackVisual.fork_weight > 0.0001 and scenery_side * TrackVisual.fork_side < -0.5:
			p.x -= 2 * TrackVisual.fork_side * TrackVisual.fork_weight * TrackVisual.branch_shape(TrackVisual.fork_z - p.z)
		p.x += TrackVisual.offset_at(p.z)
		p.y += TrackVisual.height_at(p.z)
		sign.global_position = p
	for c in wrapped: c.reset_physics_interpolation()

func _collect_signs(node: Node) -> void:
	if node is Label3D:
		node.set_meta("track_base", node.position)
		signs.append(node)
	for child in node.get_children(): _collect_signs(child)

func _hide_underlay(node: Node) -> void:
	if node is MeshInstance3D and node.material_override is StandardMaterial3D:
		if node.material_override.albedo_color.is_equal_approx(Color("997e75")): node.hide()
	for child in node.get_children(): _hide_underlay(child)

func _build_fork() -> void:
	fork_root = Node3D.new()
	add_child(fork_root)
	other_arm = Node3D.new()
	fork_root.add_child(other_arm)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in 25:
		var d := float(i) * 4
		var x := 2.0 * TrackVisual.branch_shape(d)
		for edge in [-1.0, 1.0]:
			vertices.append(Vector3(x + edge * 4.8, -0.02, -d))
			normals.append(Vector3.UP)
		if i > 0:
			var a := (i - 1) * 2
			indices.append_array(PackedInt32Array([a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var road := ArrayMesh.new()
	road.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Art.mesh(other_arm, road, Vector3.ZERO, Art.mat("53646b"))
	for edge in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for i in range(16 if edge < 0 else 7, 25):
			var d := float(i) * 4
			points.append(Vector3(2.0 * TrackVisual.branch_shape(d) + edge * 4.8, 0.25, -d))
		Art.tube(other_arm, points, 0.12, "d9c5a1")
	for i in range(16, 24, 2):
		var d := float(i) * 4
		Art.box(other_arm, Vector3(2 * TrackVisual.branch_shape(d), 0.005, -d), Vector3(0.10, 0.02, 2.6), "d5c0a2")
	_batch_chunk(other_arm)
	for side in [-1, 1]:
		Art.capsule(fork_root, Vector3(side * 5.9, 2.6, 1), 0.13, 5.2, "bc9a70")
		Art.rounded_box(fork_root, Vector3(side * 6.0, 4.25, 1), Vector3(4.1, 1.8, 0.3), "b88544" if side > 0 else "428e94", 0.18)
		var title := Art.sign_text(fork_root, "", Vector3(side * 6.0, 4.5, 1.2), Color("fff1d3"), 40)
		var perk := Art.sign_text(fork_root, "", Vector3(side * 6.0, 3.93, 1.2), Color("fff1d3"), 27)
		fork_signs["right" if side > 0 else "left"] = [title, perk]
	TrackVisual.apply(fork_root, false)
	_collect_signs(fork_root)
	fork_root.hide()

func _build_ground() -> void:
	# A subdivided desert surface follows the horizon; no floating road over sky.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in 81:
		for x in 33:
			vertices.append(Vector3((x - 16) * 24.0, -1.0, 40.0 - z * 8.0))
			normals.append(Vector3.UP)
			if z > 0 and x > 0:
				var a := (z - 1) * 33 + x - 1
				indices.append_array(PackedInt32Array([a, a + 33, a + 1, a + 1, a + 33, a + 34]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var ground_mesh := ArrayMesh.new()
	ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := Art.mesh(self, ground_mesh, Vector3.ZERO, Art.mat("c8ac87"))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	TrackVisual.apply(ground, false)

func _build_route_accents() -> void:
	for index in segments.size():
		var chunk := segments[index]
		var water := Node3D.new()
		chunk.add_child(water)
		for side in [-1, 1]:
			Art.rounded_box(water, Vector3(side * 6.8, 0.0, 0), Vector3(2.0, 0.6, 13.0), "bda17b", 0.2)
			Art.ellipsoid(water, Vector3(side * 6.8, 0.38, 0), Vector3(1.7, 0.7, 12.0), "7f9563")
		garden_accents.append(water)
		_batch_chunk(water)
		water.hide()
		if index % 3 != 0: continue
		var market := Node3D.new()
		chunk.add_child(market)
		for side in [-1, 1]:
			Art.capsule(market, Vector3(side * 5.8, 2.3, 0), 0.08, 4.6, "d6ad6d")
			Art.rounded_box(market, Vector3(side * 5.8, 3.5, 0), Vector3(0.8, 1.9, 0.12), "dfab49", 0.05)
		market_accents.append(market)
		_batch_chunk(market)
		market.hide()

func reset_route() -> void:
	fork_visual = false
	fork_position = -10000
	fork_side = -1
	fork_target_side = -1
	TrackVisual.set_fork(-10000, -1, 0)
	fork_root.hide()
	target_tint = Color.WHITE
	theme_tint = Color.WHITE
	target_fog = Color("c6b1a0")
	RenderingServer.global_shader_parameter_set("oasis_tint", Color.WHITE)
	for accent in garden_accents: accent.hide()
	for accent in market_accents: accent.hide()

func begin_fork(z: float, options: Dictionary) -> void:
	for key in ["left", "right"]:
		var info := Routes.info(options[key])
		fork_signs[key][0].text = info.name
		fork_signs[key][1].text = info.perk
	fork_visual = true
	fork_position = z
	fork_side = -1
	fork_target_side = -1
	fork_root.position.z = z
	fork_root.show()
	fork_root.reset_physics_interpolation()
	TrackVisual.set_fork(z, -1, 1)

func preview_choice(_side: int) -> void:
	# Selection changes the UI, not the entire city's bend on every lane swipe.
	pass

func choose_route(side: int, id: String) -> void:
	fork_target_side = float(side)
	var info := Routes.info(id)
	for accent in garden_accents: accent.visible = info.decor == "garden"
	for accent in market_accents: accent.visible = info.decor == "market"
	target_tint = Color(info.tint)
	target_fog = Color(info.fog)

func set_camera(delta: float, speed: float, player_x: float, menu: bool = false) -> void:
	var dest := Vector3(-4.8, 5.5, 13.5) if menu else Vector3(player_x * 0.14, 5.5, 13)
	var target := Vector3(-0.5, 1.2, -23) if menu else Vector3(player_x * 0.18, 1.1, -22)
	var view_size := get_viewport().get_visible_rect().size
	var portrait := view_size.x < view_size.y
	var base_fov := 66.0
	if portrait:
		# Keep the same horizontal view on 16:9, 20:9 and taller phones.
		base_fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(70.0) / 2.0) * (720.0 / 1280.0) / (view_size.x / view_size.y)))
		dest = Vector3(-1.3, 7.8, 18.5) if menu else Vector3(player_x * 0.10, 7.8, 18)
		target = Vector3(0, 1.6, -18) if menu else Vector3(player_x * 0.14, 1.2, -18)
	if not menu:
		var turn := TrackVisual.offset_at(target.z)
		dest.x -= (dest.z - 4.0) / (4.0 - target.z) * turn
		target.x += turn
	if delta <= 0:
		camera.position = dest
		camera_aim = target
	else:
		var blend := 1.0 - exp(-delta * 3.0)
		camera.position = camera.position.lerp(dest, blend)
		camera_aim = camera_aim.lerp(target, blend)
	camera.look_at(camera_aim, Vector3.UP)
	camera.fov = lerpf(camera.fov, base_fov + maxf(0, speed - 17) * 0.25, 1.0 if delta <= 0 else 1.0 - exp(-delta * 2.45))
	if delta <= 0: camera.reset_physics_interpolation()
