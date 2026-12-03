extends SceneTree

func _initialize() -> void:
	_probe.call_deferred()

func _probe() -> void:
	Engine.max_fps = 0
	var game: Node = load("res://main.tscn").instantiate()
	game.save_path = "user://performance-probe.json"
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.shutdown()
	game._clear_entities()
	await process_frame
	var batches: Array[int] = []
	for sample in 30:
		var start := Time.get_ticks_usec()
		for i in 12: game._add_entity("coin", i % 3, -20.0 - i * 4)
		for kind in ["barrier", "gate", "train"]: game._add_entity(kind, 0, -90)
		game._clear_entities()
		batches.append(Time.get_ticks_usec() - start)
		await process_frame
	batches.sort()
	print("SPAWN CPU PROBE: 30 rows / 450 actors, median_us=", batches[15], " p95_us=", batches[28], " max_us=", batches[29])
	if "entities_created" in game: print("POOLED ACTORS CREATED: ", game.entities_created)
	quit()
