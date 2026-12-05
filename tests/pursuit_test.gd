extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _fresh(game: Node, kind: String) -> void:
	game.start_run()
	game.mode = game.Mode.RUNNING
	game._clear_entities()
	game.next_row_z = -10000
	game.challenges.completed = 3 if kind == "jump" else 4
	game.challenges.progress = 0
	game.audio.muted = true

func _run() -> void:
	root.size = Vector2i(450, 800)
	await process_frame
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://pursuit-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.audio.voices.size() == 8 and game.audio.get_child_count() == 8)
	for player in game.audio.voices: assert(not player.playing and player.stream == null)
	for effect in game.audio.effects.values(): assert(effect.loop_mode == AudioStreamWAV.LOOP_DISABLED)
	for kind in ["jump", "slide"]:
		_fresh(game, kind)
		for i in 50:
			game.action(kind)
			game.runner.tick(0.1, 17, false)
		assert(game.challenges.progress == 0, "Empty gestures advanced a hurdle challenge")
		_fresh(game, kind)
		game.action(kind)
		var obstacle: Node3D = game._add_entity("barrier" if kind == "jump" else "gate", 1, game.Runner.Z - 8)
		for frame in 90: game._tick_run(1.0 / 60)
		assert(game.mode == game.Mode.RUNNING and obstacle.passed and game.challenges.progress == 1, "A valid obstacle clearance was not credited")
		_fresh(game, kind)
		game.action(kind)
		game._add_entity("barrier" if kind == "jump" else "gate", 0, game.Runner.Z - 8)
		for frame in 90: game._tick_run(1.0 / 60)
		assert(game.challenges.progress == 0, "A different-lane obstacle credited the gesture")
		_fresh(game, kind)
		game.action(kind)
		game.runner.position.x = 1.5
		game.runner.height = 1.7 if kind == "jump" else 0.0
		var group: Array[Node3D] = []
		for lane in [1, 2]:
			var wall: Node3D = game._add_entity("barrier" if kind == "jump" else "gate", lane, game.Runner.Z)
			wall.required_action = kind
			game._tick_obstacle(wall)
			group.append(wall)
		assert(game.challenges.progress == 0, "Challenge advanced before the obstacle was passed")
		for wall in group:
			wall.position.z += 2
			game._tick_obstacle(wall)
			game._tick_obstacle(wall)
		assert(game.challenges.progress == 1, "One maneuver earned duplicate credits across a wall")
		_fresh(game, kind)
		game.powers.shield = 5
		var hit: Node3D = game._add_entity("barrier" if kind == "jump" else "gate", 1, game.Runner.Z)
		game._tick_obstacle(hit)
		assert(hit.used and game.challenges.progress == 0, "A shield was credited as a maneuver")
		_fresh(game, kind)
		game.action(kind)
		game.powers.shield = 5
		var wrong: Node3D = game._add_entity("gate" if kind == "jump" else "barrier", 1, game.Runner.Z)
		game.runner.height = 1.7 if kind == "jump" else 0
		game._tick_obstacle(wrong)
		assert(wrong.used and game.challenges.progress == 0, "The wrong maneuver was credited")
	assert(not "hunter" in game, "Removed hunter is still instantiated")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("ACTION PASS: sound effects only, obstacle-only maneuver credit, no duplicates/shield/lane farming; hunter removed")
	quit()
