extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(450, 800)
	await process_frame
	var game: Node = load("res://main.tscn").instantiate()
	game.save_path = "user://render-probe-unused.json"
	root.add_child(game)
	game.set_physics_process(false)
	game.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.audio.shutdown()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game._clear_entities()
	game.mode = game.Mode.RUNNING
	game.speed = 44
	game.ui.show_game()
	game.world.set_camera(0, 44, 0)
	for i in 70: game._add_entity("coin", i % 3, -8.0 - i * 2.5)
	for i in 14: game._add_entity(game.Pickup.OBSTACLES[i % 7], i % 3, -22.0 - i * 10)
	var samples: Array[int] = []
	var draws: Array[int] = []
	var triangles: Array[int] = []
	for frame in 360:
		var began := Time.get_ticks_usec()
		game.world.advance(0.4)
		game.runner.tick(1.0 / 60, 44, false)
		game.world.set_camera(1.0 / 60, 44, 0)
		if "hunter" in game: game.hunter.tick(1.0 / 60, 44, game.runner, game.world.camera)
		for entity in game.entities:
			entity.position.z += 0.4
			if entity.position.z > 19:
				entity.position.z -= 200
				entity.reset_physics_interpolation()
			entity.animate(1.0 / 60, frame / 60.0)
		await process_frame
		if frame >= 60:
			samples.append(Time.get_ticks_usec() - began)
			draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			triangles.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	samples.sort()
	draws.sort()
	triangles.sort()
	var label := "current"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-label="): label = arg.get_slice("=", 1)
	var report := {"frame_median_us": samples[150], "frame_p95_us": samples[285], "draws_median": draws[150], "primitives_median": triangles[150], "samples": samples.size(), "scale": root.scaling_3d_scale}
	FileAccess.open("res://build/render-" + label + ".json", FileAccess.WRITE).store_string(JSON.stringify(report))
	root.get_texture().get_image().save_png("res://build/render-" + label + ".png")
	print("RENDER PROBE ", label, ": ", JSON.stringify(report))
	game.queue_free()
	await process_frame
	quit()
