extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	game.save_path = "user://motion-test-unused.json"
	root.add_child(game)
	game.set_physics_process(false)
	assert(physics_interpolation and game.runner.is_physics_interpolated())
	assert(not "hunter" in game)
	for chunk in game.world.segments:
		var batches := 0
		for child in chunk.get_children():
			if child is MeshInstance3D: batches += 1
		assert(batches <= 4, "City reverted to a draw for each individual color")
	for i in 140: game._warm_pool()
	assert(game.warm_index == game.Pickup.KINDS.size())
	for kind in game.Pickup.KINDS:
		assert(game.allocated_by_kind[kind] >= (56 if kind == "coin" else (1 if kind == "package" else 2)))
	game._clear_entities()
	var item: Node3D = game._add_entity("coin", 1, -20)
	item.get_global_transform_interpolated()
	await physics_frame
	item.position.z += 1
	await process_frame
	game._clear_entities()
	var reused: Node3D = game._add_entity("coin", 2, -170)
	assert(reused == item, "Actor pool stopped reusing nodes")
	await process_frame
	assert(reused.get_global_transform_interpolated().origin.distance_to(reused.global_position) < 0.001, "Recycled actor interpolated across the track")
	var created: int = game.entities_created
	for i in 200:
		game._clear_entities()
		game._add_entity("coin", i % 3, -50)
	assert(game.entities_created == created)
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	print("MOTION PASS: interpolation enabled, recycled actors teleport without trails, bounded city batches, gradual reusable pool")
	quit()
