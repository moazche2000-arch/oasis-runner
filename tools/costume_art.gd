extends RefCounted
## Authoring only. Each animated clothing part becomes one colored mesh.
const Art = preload("res://scripts/art.gd")

static func make(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	var parts := {}
	for key in ["Torso", "Head", "Neck", "WingLeft", "WingRight", "BootLeft", "BootRight"]:
		var part := Node3D.new()
		part.name = key
		root.add_child(part)
		parts[key] = part
	var coat: String = item.coat
	var trim: String = item.trim
	var style: String = item.style
	var body: Node3D = parts.Torso
	var head: Node3D = parts.Head
	Art.ellipsoid(body, Vector3(0, 1.43, 0.05), Vector3(1.28, 1.06, 1.65), coat)
	# A back panel is readable from the gameplay camera; the rider is untouched.
	Art.ellipsoid(body, Vector3(0, 1.51, 0.85), Vector3(0.59, 0.52, 0.08), trim)
	Art.tube(parts.Neck, PackedVector3Array([Vector3.ZERO, Vector3(0.06, 0.35, -0.03), Vector3(-0.05, 0.82, -0.04)]), 0.122, coat, 0.94)
	for side in [-1, 1]:
		var wing: Node3D = parts.WingLeft if side < 0 else parts.WingRight
		Art.ellipsoid(wing, Vector3(0, -0.08, 0.04), Vector3(0.31, 0.58, 1.12), coat)
		Art.ellipsoid(wing, Vector3(side * 0.10, -0.18, 0.34), Vector3(0.17, 0.22, 0.34), trim)
		var boot: Node3D = parts.BootLeft if side < 0 else parts.BootRight
		Art.capsule(boot, Vector3(0, -0.27, 0), 0.083, 0.59, coat)
		Art.ellipsoid(boot, Vector3(0, -0.56, -0.20), Vector3(0.35, 0.17, 0.59), trim)
	match style:
		"helmet":
			_dome(head, coat, 0.38)
			Art.rounded_box(head, Vector3(0, 0.42, 0), Vector3(0.075, 0.12, 0.56), trim, 0.03)
			for x in [-0.23, 0.23]: Art.ellipsoid(body, Vector3(x, 1.47, 0.87), Vector3(0.09, 0.62, 0.05), "eee4c3")
		"cap", "medical", "sailor":
			_dome(head, coat if style == "cap" else "eae6d0", 0.26)
			Art.ellipsoid(head, Vector3(0, 0.16, -0.31), Vector3(0.60, 0.07, 0.43), trim)
			if style == "medical": _cross(body, "c86c65")
			else: Art.sphere(head, Vector3(0, 0.27, -0.32), 0.075, trim)
		"chef":
			Art.cylinder(head, Vector3(0, 0.41, 0), 0.28, 0.48, "eee7d5")
			for x in [-0.19, 0.0, 0.19]: Art.ellipsoid(head, Vector3(x, 0.66, 0), Vector3(0.40, 0.35, 0.49), "f4eddb")
			for y in [1.38, 1.61]: Art.sphere(body, Vector3(0, y, 0.90), 0.055, trim)
		"straw", "flower", "detective":
			_dome(head, trim, 0.32, 0.48)
			if style == "flower": _flower(head, Vector3(0.32, 0.30, 0), "d49ba1")
			if style == "detective": Art.rounded_box(head, Vector3(0, 0.30, 0), Vector3(0.57, 0.08, 0.63), coat, 0.03)
		"goggles", "diver":
			_dome(head, coat, 0.30)
			for x in [-0.24, 0.24]:
				Art.ellipsoid(head, Vector3(x, 0.08, -0.22), Vector3(0.19, 0.25, 0.31), trim)
				Art.ellipsoid(head, Vector3(x * 1.10, 0.08, -0.29), Vector3(0.13, 0.16, 0.19), "4c7680")
			if style == "diver":
				for x in [-0.27, 0.27]: Art.capsule(body, Vector3(x, 1.44, 0.87), 0.15, 0.73, trim)
		"beekeeper":
			_dome(head, trim, 0.38, 0.43)
			for x in [-0.32, 0.32]: Art.capsule(head, Vector3(x, -0.02, 0.04), 0.025, 0.48, trim)
			for y in [-0.14, 0.0, 0.13]: Art.rounded_box(head, Vector3(0, y, -0.33), Vector3(0.62, 0.024, 0.035), trim, 0.01)
		"graduate":
			Art.cylinder(head, Vector3(0, 0.28, 0), 0.27, 0.19, coat)
			Art.rounded_box(head, Vector3(0, 0.40, 0), Vector3(0.77, 0.075, 0.77), coat, 0.03)
			Art.tube(head, PackedVector3Array([Vector3(0, 0.45, 0), Vector3(0.40, 0.44, 0.10), Vector3(0.42, 0.05, 0.10)]), 0.025, trim)
		"beret":
			var beret := Art.ellipsoid(head, Vector3(0.08, 0.30, 0), Vector3(0.79, 0.27, 0.74), coat)
			beret.rotation.z = -0.18
			for i in 5: Art.sphere(body, Vector3(-0.20 + i * 0.10, 1.5 + sin(i) * 0.12, 0.91), 0.055, ["e5bc6f", "87b499", "9aabc9"][i % 3])
		"wizard", "cone":
			_dome(head, coat, 0.22, 0.39)
			Art.cylinder(head, Vector3(0, 0.55, 0), 0.29, 0.65, coat, 0.015)
			Art.cylinder(head, Vector3(0, 0.48, 0), 0.21, 0.08, trim, 0.17)
		"teapot":
			Art.ellipsoid(head, Vector3(0, 0.37, 0), Vector3(0.66, 0.46, 0.63), trim)
			Art.sphere(head, Vector3(0, 0.66, 0), 0.075, coat)
			Art.tube(head, PackedVector3Array([Vector3(0.25, 0.35, 0), Vector3(0.49, 0.37, 0), Vector3(0.55, 0.58, 0)]), 0.085, trim)
			var handle := Art.ring(head, 0.19, 0.04, coat)
			handle.position = Vector3(-0.36, 0.36, 0)
		"cactus":
			Art.capsule(head, Vector3(0, 0.43, 0), 0.23, 0.69, coat)
			for side in [-1, 1]: Art.tube(head, PackedVector3Array([Vector3(side * 0.13, 0.34, 0), Vector3(side * 0.37, 0.34, 0), Vector3(side * 0.37, 0.63, 0)]), 0.085, coat)
			_flower(head, Vector3(0, 0.78, 0), "d4939a")
		"banana":
			for side in [-1, 0, 1]:
				Art.tube(head, PackedVector3Array([Vector3(side * 0.20, 0.20, 0.08), Vector3(side * 0.35, 0.47, 0), Vector3(side * 0.23, 0.83, -0.05)]), 0.11, coat, 0.3)
		"watermelon":
			_dome(head, coat, 0.36)
			for x in [-0.19, 0, 0.19]: Art.ellipsoid(head, Vector3(x, 0.39, 0.10), Vector3(0.055, 0.10, 0.40), "4a795e")
			for x in [-0.17, 0, 0.17]: Art.ellipsoid(body, Vector3(x, 1.52, 0.90), Vector3(0.045, 0.10, 0.04), "4e5146")
		"mushroom":
			Art.ellipsoid(head, Vector3(0, 0.37, 0), Vector3(1.01, 0.50, 0.91), coat)
			for p in [Vector3(-0.27, 0.51, 0.1), Vector3(0.12, 0.60, 0), Vector3(0.30, 0.46, -0.14)]: Art.ellipsoid(head, p, Vector3(0.17, 0.055, 0.17), trim)
		"spider", "ninja":
			Art.ellipsoid(head, Vector3(0, 0.03, 0.02), Vector3(0.52, 0.49, 0.62), coat)
			for side in [-1, 1]: Art.ellipsoid(head, Vector3(side * 0.25, 0.11, -0.19), Vector3(0.09, 0.20, 0.23), "f0e8d5")
			if style == "spider":
				Art.ellipsoid(body, Vector3(0, 1.52, -0.80), Vector3(0.20, 0.34, 0.065), "344453")
				for side in [-1, 1]:
					for i in 3: Art.tube(body, PackedVector3Array([Vector3(0, 1.57, -0.83), Vector3(side * 0.21, 1.72 - i * 0.13, -0.83), Vector3(side * 0.29, 1.62 - i * 0.13, -0.80)]), 0.018, "344453")
				Art.ellipsoid(body, Vector3(0, 1.52, 0.92), Vector3(0.16, 0.27, 0.04), "344453")
				for side in [-1, 1]:
					for i in 3: Art.tube(body, PackedVector3Array([Vector3(0, 1.57, 0.93), Vector3(side * 0.20, 1.70 - i * 0.13, 0.93), Vector3(side * 0.27, 1.61 - i * 0.13, 0.90)]), 0.018, "344453")
		"astronaut":
			Art.ellipsoid(head, Vector3(0, 0.10, 0.05), Vector3(0.71, 0.72, 0.77), coat)
			Art.ellipsoid(head, Vector3(0, 0.03, -0.28), Vector3(0.54, 0.46, 0.34), "466f7d")
			Art.rounded_box(body, Vector3(0, 1.50, 0.90), Vector3(0.62, 0.65, 0.30), trim, 0.12)
		"knight", "robot":
			Art.rounded_box(head, Vector3(0, 0.17, 0.01), Vector3(0.60, 0.55, 0.64), coat, 0.15)
			for x in [-0.17, 0.17]: Art.ellipsoid(head, Vector3(x, 0.13, -0.32), Vector3(0.12, 0.12, 0.04), trim)
			if style == "robot":
				Art.capsule(head, Vector3(0, 0.58, 0), 0.028, 0.31, trim)
				Art.sphere(head, Vector3(0, 0.76, 0), 0.08, trim)
			else: Art.ellipsoid(head, Vector3(0, 0.57, 0.03), Vector3(0.12, 0.47, 0.56), trim)
		"pirate":
			Art.ellipsoid(head, Vector3(0, 0.33, 0), Vector3(0.91, 0.38, 0.56), coat)
			Art.sphere(head, Vector3(0, 0.37, -0.27), 0.10, trim)
		"pharaoh":
			_dome(head, trim, 0.32)
			for side in [-1, 1]:
				Art.ellipsoid(head, Vector3(side * 0.30, -0.04, 0.12), Vector3(0.20, 0.71, 0.43), coat)
				for y in [-0.20, 0, 0.20]: Art.ellipsoid(head, Vector3(side * 0.34, y, 0.13), Vector3(0.18, 0.06, 0.43), trim)
		"dragon", "phoenix", "peacock":
			_dome(head, coat, 0.29)
			for side in [-1, 1]:
				var wing: Node3D = parts.WingLeft if side < 0 else parts.WingRight
				for i in 4:
					var plume := Art.ellipsoid(wing, Vector3(side * (0.04 + i * 0.06), 0.05 + i * 0.08, 0.24 + i * 0.17), Vector3(0.13, 0.52, 0.83), trim if i % 2 == 0 else coat)
					plume.rotation.x = -0.25 - i * 0.15
				if style == "dragon": Art.cylinder(head, Vector3(side * 0.24, 0.46, 0.05), 0.10, 0.42, trim, 0.01)
			if style == "peacock":
				for i in 7:
					var p := Vector3((i - 3) * 0.20, 1.67 + (1.0 - absf(i - 3) / 4.0) * 0.35, 1.0)
					Art.ellipsoid(body, p, Vector3(0.30, 0.67, 0.14), coat)
					Art.sphere(body, p + Vector3(0, 0.13, 0.07), 0.095, trim)
			else:
				for i in 3: Art.ellipsoid(head, Vector3((i - 1) * 0.14, 0.48 + i * 0.04, 0.07), Vector3(0.13, 0.55, 0.23), trim)
		"cosmic":
			Art.sphere(head, Vector3(0, 0.42, 0), 0.29, trim)
			var orbit := Art.ring(head, 0.48, 0.035, "e1c695")
			orbit.position.y = 0.42
			orbit.rotation_degrees = Vector3(52, 0, 22)
			for i in 7: Art.sphere(body, Vector3(sin(i * 2.3) * 0.36, 1.35 + cos(i * 2.3) * 0.27, 0.87), 0.045, trim)
	for part in root.get_children(): _merge(part)
	return root

static func _dome(parent: Node3D, color: String, tall: float, brim: float = 0.36) -> void:
	Art.ellipsoid(parent, Vector3(0, 0.24, 0.02), Vector3(0.65, tall, 0.70), color)
	var rim := Art.cylinder(parent, Vector3(0, 0.16, -0.015), brim, 0.055, color)
	rim.scale.z = 1.12

static func _cross(parent: Node3D, color: String) -> void:
	Art.rounded_box(parent, Vector3(0, 1.54, 0.91), Vector3(0.10, 0.39, 0.05), color, 0.02)
	Art.rounded_box(parent, Vector3(0, 1.54, 0.92), Vector3(0.37, 0.10, 0.05), color, 0.02)

static func _flower(parent: Node3D, center: Vector3, color: String) -> void:
	for i in 5: Art.sphere(parent, center + Vector3(cos(i * TAU / 5), sin(i * TAU / 5), 0) * 0.09, 0.07, color)
	Art.sphere(parent, center + Vector3(0, 0, -0.05), 0.055, "efd597")

static func _merge(part: Node3D) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for child in part.get_children():
		var transform_local: Transform3D = child.transform
		var normal_basis := transform_local.basis.inverse().transposed()
		for surface in child.mesh.get_surface_count():
			var a: Array = child.mesh.surface_get_arrays(surface)
			var offset := vertices.size()
			for i in a[Mesh.ARRAY_VERTEX].size():
				vertices.append(transform_local * a[Mesh.ARRAY_VERTEX][i])
				normals.append((normal_basis * a[Mesh.ARRAY_NORMAL][i]).normalized())
				colors.append(child.material_override.albedo_color)
			for index in a[Mesh.ARRAY_INDEX]: indices.append(offset + index)
		part.remove_child(child)
		child.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(60.0, 0.0, [])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.94
	material.metallic_specular = 0.12
	Art.mesh(part, importer.get_mesh(), Vector3.ZERO, material)
