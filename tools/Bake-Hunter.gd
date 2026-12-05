extends SceneTree
const Hunter = preload("res://scripts/hunter.gd")
const World = preload("res://scripts/world.gd")

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var hunter := Hunter.new()
	hunter.bake_mode = true
	root.add_child(hunter)
	var batcher := World.new()
	for limb in ["LeftLeg", "RightLeg", "LeftArm", "RightArm"]:
		batcher._batch_chunk(hunter.figure.get_node(limb))
	# Preserve animated pivots; batch only the remaining rigid torso meshes.
	var torso := Node3D.new()
	hunter.figure.add_child(torso)
	for child in hunter.figure.get_children():
		if child is MeshInstance3D: child.reparent(torso)
	batcher._batch_chunk(torso)
	_own(hunter, hunter)
	hunter.set_script(null)
	hunter.name = "HunterModel"
	var packed := PackedScene.new()
	assert(packed.pack(hunter) == OK)
	assert(ResourceSaver.save(packed, "res://assets/baked/hunter.scn", ResourceSaver.FLAG_COMPRESS) == OK)
	batcher.free()
	hunter.queue_free()
	await process_frame
	await process_frame
	print("HUNTER BAKED: animated safari pursuer and net, batched geometry, no runtime mesh construction")
	quit()

func _own(node: Node, root_node: Node) -> void:
	for child in node.get_children():
		child.owner = root_node
		_own(child, root_node)
