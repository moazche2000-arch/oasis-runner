extends SceneTree

const Runner = preload("res://scripts/runner.gd")

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var mount := Runner.new()
	mount.bake_mode = true
	root.add_child(mount)
	mount.transform = Transform3D.IDENTITY
	_own(mount, mount)
	mount.set_script(null)
	mount.name = "OstrichMount"
	var packed := PackedScene.new()
	assert(packed.pack(mount) == OK)
	assert(ResourceSaver.save(packed, "res://assets/baked/ostrich.scn", ResourceSaver.FLAG_COMPRESS) == OK)
	print("OSTRICH BAKED: reusable animated mount, no geometry generation on the phone.")
	mount.queue_free()
	await process_frame
	quit()

func _own(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		if child is MeshInstance3D and child.mesh is PrimitiveMesh:
			var baked := ArrayMesh.new()
			for surface in child.mesh.get_surface_count():
				baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, child.mesh.surface_get_arrays(surface))
			child.mesh = baked
		_own(child, owner_root)
