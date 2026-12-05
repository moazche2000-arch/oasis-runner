extends Node3D

const Art = preload("res://scripts/art.gd")
const BAKED_CITY = preload("res://assets/baked/city.scn")
const LENGTH := 18.0
const COUNT := 14
var segments: Array[Node3D] = []
var camera: Camera3D
var environment: WorldEnvironment
var rng := RandomNumberGenerator.new()
var traveled := 0.0
var bake_mode := false
var mobile_profile := OS.has_feature("mobile") or "--mobile-preview" in OS.get_cmdline_user_args()

func _ready() -> void:
	if bake_mode:
		build_procedural()
		return
	var city := BAKED_CITY.instantiate()
	add_child(city)
	for i in COUNT:
		segments.append(city.get_node("Chunk%02d" % i))
	camera = city.get_node("Camera")
	environment = city.get_node("Environment")
	_apply_soft_rendering(city)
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
	env.ambient_light_energy = 0.55
	env.ambient_light_color = Color("d8e0df")
	env.fog_light_color = Color("c6b1a0")
	env.fog_light_energy = 0.60
	env.fog_density = 0.0085
	env.fog_sky_affect = 0.25
	var sky_material := env.sky.sky_material as ProceduralSkyMaterial
	if sky_material:
		sky_material.sky_top_color = Color("718b9b")
		sky_material.sky_horizon_color = Color("e8bb9e")
		sky_material.ground_bottom_color = Color("a2b5ba")
		sky_material.ground_horizon_color = Color("dbb9a5")
		sky_material.sky_curve = 0.28
	for child in city.get_children():
		if child is DirectionalLight3D:
			if child.light_energy > 0.5:
				child.light_energy = 0.78
				child.light_color = Color("ffe1ba")
				child.shadow_opacity = 0.42
			else:
				child.light_energy = 0.23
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
	var sun := Art.cylinder(self, Vector3(-42, 31, -190), 21, 0.2, "ffb27b")
	sun.rotation.x = PI / 2
	sun.material_override = Art.mat("ffb27b", true)
	for i in 5:
		Art.box(self, Vector3(-42, 17 + i * 2.3, -189.7), Vector3(47, 0.2 + (5 - i) * 0.22, 0.3), "cb7c70", true)
	for i in 15:
		var x := -170.0 + i * 26
		Art.ellipsoid(self, Vector3(x, -6, -205 - (i % 3) * 8), Vector3(rng.randf_range(45, 80), rng.randf_range(22, 40), 45), "b18c79" if i % 2 == 0 else "a98376")
	Art.box(self, Vector3(0, -12, -75), Vector3(450, 1, 420), "997e75")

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
	Art.rounded_box(b, Vector3(0, h / 2, 0), Vector3(w, h, d), colors[index % colors.size()], 0.32)
	Art.rounded_box(b, Vector3(0, h - 0.08, 0), Vector3(w + 0.20, 0.35, d + 0.20), "d6c29e", 0.13)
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
		var key := str(material.get_instance_id()) + ":" + str(instance.cast_shadow)
		if not groups.has(key):
			groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array(), "material": material, "cast": instance.cast_shadow}
		var group: Dictionary = groups[key]
		var vertices: PackedVector3Array = group.v
		var normals: PackedVector3Array = group.n
		var indices: PackedInt32Array = group.i
		var transform_local := chunk.global_transform.affine_inverse() * instance.global_transform
		var normal_basis := transform_local.basis.inverse().transposed()
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var surface_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var offset := vertices.size()
			for i in points.size():
				vertices.append(transform_local * points[i])
				normals.append((normal_basis * surface_normals[i]).normalized() if i < surface_normals.size() else Vector3.UP)
			if arrays[Mesh.ARRAY_INDEX] != null and arrays[Mesh.ARRAY_INDEX].size() > 0:
				for index in arrays[Mesh.ARRAY_INDEX]: indices.append(offset + index)
			else:
				for index in points.size(): indices.append(offset + index)
		group.v = vertices
		group.n = normals
		group.i = indices
		instance.get_parent().remove_child(instance)
		instance.queue_free()
	for group in groups.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group.v
		arrays[Mesh.ARRAY_NORMAL] = group.n
		arrays[Mesh.ARRAY_INDEX] = group.i
		var merged := ArrayMesh.new()
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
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
	for c in segments:
		c.position.z += amount
		if c.position.z > 36:
			c.position.z -= LENGTH * COUNT
		c.visible = c.position.z >= -96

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
	if delta <= 0:
		camera.position = dest
	else:
		camera.position = camera.position.lerp(dest, 1.0 - exp(-delta * 4))
	camera.look_at(target)
	camera.fov = lerpf(camera.fov, base_fov + maxf(0, speed - 17) * 0.25, 0.04)
