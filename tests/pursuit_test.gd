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
	_fresh(game, "jump")
	game.world.set_camera(0, 44, 0)
	var visible_frames := 0
	for lane in 3:
		game.runner.position.x = (lane - 1) * 3.0
		game.runner.lane = lane
		for frame in 120:
			game.hunter.tick(1.0 / 60, 44, game.runner, game.world.camera)
			if game.hunter.visible:
				visible_frames += 1
				assert(game.hunter.position.z > game.Runner.Z)
				assert(not game.hunter.occupied_rect.intersects(game.hunter.protected_rect), "Hunter covered the ostrich")
				for panel in ["Pause", "SpeedPanel", "MissionPanel"]:
					assert(not game.hunter.occupied_rect.intersects(game.ui.hud.get_node(panel).get_global_rect()), "Hunter covered a HUD control")
	assert(visible_frames > 180, "Hunter is hidden too often to function as a pursuer")
	for window_size in [Vector2i(360, 800), Vector2i(480, 800)]:
		root.size = window_size
		await process_frame
		game.runner.position.x = 0
		for side in [-1, 1]:
			game.world.reset_route()
			game.world.set_camera(0, 44, 0)
			game.world.begin_fork(-20, {"left": "calm", "right": "rich"})
			game.world.choose_route(side, "rich" if side > 0 else "calm")
			var showing := 0
			for frame in 240:
				game.world.advance(44.0 / 60)
				game.world.set_camera(1.0 / 60, 44, 0)
				game.hunter.tick(1.0 / 60, 44, game.runner, game.world.camera)
				if game.hunter.visible:
					showing += 1
					assert(not game.hunter.occupied_rect.intersects(game.hunter.protected_rect))
					for panel in ["Pause", "SpeedPanel", "MissionPanel"]:
						assert(not game.hunter.occupied_rect.intersects(game.ui.hud.get_node(panel).get_global_rect()))
			assert(showing > 180, "Hunter disappeared through a fork or tall portrait layout")
	root.size = Vector2i(450, 800)
	await process_frame
	var frozen: Transform3D = game.hunter.transform
	var frozen_phase: float = game.hunter.phase
	game.pause_run()
	for i in 120: game._physics_process(1.0 / 60)
	assert(game.hunter.transform == frozen and game.hunter.phase == frozen_phase)
	game.resume_run()
	game.fork_active = true
	game._present_fork_choice()
	for i in 120: game._physics_process(1.0 / 60)
	assert(game.hunter.transform == frozen and game.hunter.phase == frozen_phase)
	if "--pursuit-capture" in OS.get_cmdline_user_args():
		_fresh(game, "jump")
		game.runner.position.x = 0
		game.world.set_camera(0, 22, 0)
		for frame in 180: game.hunter.tick(1.0 / 60, 22, game.runner, game.world.camera)
		for row in [["barrier", 0, -18], ["canopy", 2, -32], ["train", 0, -65]]:
			game._add_entity(row[0], row[1], row[2])
		game._update_hud()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/hunter-run.png")
		game.pause_run()
		game.ui.show_settings()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/effects-settings.png")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("PURSUIT PASS: sound effects only, obstacle-only maneuver credit, no duplicates/shield/lane farming, visible rear hunter without player/HUD occlusion, pause/fork freeze")
	quit()
