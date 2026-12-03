extends SceneTree
const Pickup = preload("res://scripts/pickup.gd")

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	for kind in Pickup.KINDS:
		var item := Pickup.new()
		item.bake_mode = true
		root.add_child(item)
		item.setup(kind, 1, 0)
		if item.spin: item.spin.name = "Spin"
		_own(item, item)
		item.set_script(null)
		var packed := PackedScene.new()
		assert(packed.pack(item) == OK)
		assert(ResourceSaver.save(packed, "res://assets/baked/pickup-" + kind + ".scn", ResourceSaver.FLAG_COMPRESS) == OK)
		item.queue_free()
	await process_frame
	print("PICKUPS BAKED: 11 reusable appearances, no runtime geometry generation")
	quit()

func _own(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		if child is MeshInstance3D and child.mesh is PrimitiveMesh:
			var mesh := ArrayMesh.new()
			for surface in child.mesh.get_surface_count(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, child.mesh.surface_get_arrays(surface))
			child.mesh = mesh
		_own(child, owner_root)
