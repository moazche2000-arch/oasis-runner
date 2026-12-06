extends RefCounted
## Shared, texture-free art direction. All meshes and materials are generated locally.

static var materials: Dictionary = {}
static var shapes: Dictionary = {}
static var arabic_font: Font = preload("res://assets/Arabic.ttf")

static func mat(color: String, glow: bool = false, alpha: float = 1.0) -> StandardMaterial3D:
	var key := color + str(glow) + str(alpha)
	if materials.has(key):
		return materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.albedo_color.a = alpha
	m.roughness = 0.97
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.metallic_specular = 0.0
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials[key] = m
	return m

static func soften_materials(root: Node) -> void:
	_soften_node(root, {})

static func _soften_node(node: Node, seen: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh:
		var surfaces: Array[Material] = []
		if node.material_override: surfaces.append(node.material_override)
		for index in node.mesh.get_surface_count():
			var material: Material = node.get_active_material(index)
			if material: surfaces.append(material)
		for material in surfaces:
			if material is StandardMaterial3D and not seen.has(material.get_instance_id()):
				seen[material.get_instance_id()] = true
				material.roughness = maxf(material.roughness, 0.97)
				material.metallic_specular = 0.0
				material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for child in node.get_children(): _soften_node(child, seen)

static func mesh(parent: Node3D, shape: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = material
	n.position = pos
	parent.add_child(n)
	return n

static func box(parent: Node3D, pos: Vector3, dims: Vector3, color: String, glow: bool = false) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = dims
	return mesh(parent, b, pos, mat(color, glow))

static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: String, top: float = -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius if top < 0 else top
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 24
	return mesh(parent, c, pos, mat(color))

static func sphere(parent: Node3D, pos: Vector3, radius: float, color: String) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 28
	s.rings = 16
	return mesh(parent, s, pos, mat(color))

static func ellipsoid(parent: Node3D, pos: Vector3, dims: Vector3, color: String) -> MeshInstance3D:
	var n := sphere(parent, pos, 0.5, color)
	n.scale = dims
	return n

static func capsule(parent: Node3D, pos: Vector3, radius: float, height: float, color: String) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = maxf(height, radius * 2)
	c.radial_segments = 24
	c.rings = 8
	return mesh(parent, c, pos, mat(color))

static func rounded_box(parent: Node3D, pos: Vector3, dims: Vector3, color: String, radius: float = 0.15, glow: bool = false) -> MeshInstance3D:
	var r := minf(radius, minf(dims.x, minf(dims.y, dims.z)) * 0.48)
	var key := str(dims) + ":" + str(r)
	if not shapes.has(key):
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		var half := dims / 2.0
		var inner := half - Vector3.ONE * r
		# Rounded cube projection: flat central faces, smooth edge and corner normals.
		for axis in 3:
			for side in [-1.0, 1.0]:
				var u := (axis + 1) % 3
				var v := (axis + 2) % 3
				var us := [-half[u], -half[u] + r * 0.35, -inner[u], inner[u], half[u] - r * 0.35, half[u]]
				var vs := [-half[v], -half[v] + r * 0.35, -inner[v], inner[v], half[v] - r * 0.35, half[v]]
				var offset := vertices.size()
				for y in 6:
					for x in 6:
						var p := Vector3.ZERO
						p[axis] = half[axis] * side
						p[u] = us[x]
						p[v] = vs[y]
						var nearest := p.clamp(-inner, inner)
						var n := (p - nearest).normalized()
						vertices.append(nearest + n * r)
						normals.append(n)
				for y in 5:
					for x in 5:
						var a := offset + y * 6 + x
						if side > 0: indices.append_array(PackedInt32Array([a, a + 6, a + 1, a + 1, a + 6, a + 7]))
						else: indices.append_array(PackedInt32Array([a, a + 1, a + 6, a + 1, a + 7, a + 6]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var rounded := ArrayMesh.new()
		rounded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		shapes[key] = rounded
	return mesh(parent, shapes[key], pos, mat(color, glow))

static func tube(parent: Node3D, points: PackedVector3Array, radius: float, color: String, taper: float = 1.0) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const SIDES := 10
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]).normalized()
		var reference := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var across := tangent.cross(reference).normalized()
		var vertical := tangent.cross(across).normalized()
		var thickness := radius * lerpf(1, taper, float(i) / maxf(1, points.size() - 1))
		for j in SIDES:
			var normal := across * cos(j * TAU / SIDES) + vertical * sin(j * TAU / SIDES)
			vertices.append(points[i] + normal * thickness)
			normals.append(normal)
		if i > 0:
			for j in SIDES:
				var a := (i - 1) * SIDES + j
				var b := (i - 1) * SIDES + (j + 1) % SIDES
				indices.append_array(PackedInt32Array([a, b, a + SIDES, b, b + SIDES, a + SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh(parent, shape, Vector3.ZERO, mat(color))

static func arch(parent: Node3D, pos: Vector3, width: float, height: float, color: String, frame_color: String = "cdb590") -> void:
	var border := PackedVector3Array([Vector3(-width / 2, 0, 0)])
	var spring := height - width / 2
	for i in 17:
		var angle := PI - i * PI / 16.0
		border.append(Vector3(cos(angle) * width / 2, spring + sin(angle) * width / 2, 0))
	border.append(Vector3(width / 2, 0, 0))
	var vertices := PackedVector3Array([pos + Vector3(0, height * 0.4, 0)])
	vertices.append_array(border)
	for i in range(1, vertices.size()): vertices[i] += pos
	var indices := PackedInt32Array()
	for i in border.size(): indices.append_array(PackedInt32Array([0, i + 1, (i + 1) % border.size() + 1]))
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var panel := ArrayMesh.new()
	panel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := mat(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh(parent, panel, Vector3.ZERO, material)
	for i in border.size(): border[i] += pos + Vector3(0, 0, 0.03)
	tube(parent, border, 0.055, frame_color)

static func ring(parent: Node3D, radius: float, thickness: float, color: String) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = radius - thickness
	t.outer_radius = radius
	t.rings = 16
	t.ring_segments = 6
	var n := mesh(parent, t, Vector3.ZERO, mat(color, true))
	n.rotation.x = PI / 2.0
	return n

static func triangle(parent: Node3D, points: PackedVector3Array, color: String) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = points
	var a := ArrayMesh.new()
	a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var n := mesh(parent, a, Vector3.ZERO, mat(color, true))
	n.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	return n

static func sign_text(parent: Node3D, value: String, pos: Vector3, color: Color, size: int = 48) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.font = arabic_font
	label.font_size = size
	label.pixel_size = 0.012
	label.modulate = color
	label.position = pos
	label.outline_size = 0
	label.no_depth_test = false
	parent.add_child(label)
	return label
