extends SceneTree
const Visual = preload("res://scripts/track_visual.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://journey-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	game.start_run()
	game.mode = game.Mode.RUNNING
	game._clear_entities()
	game.next_row_z = -10000
	game.distance = game.FIRST_FORK - 106
	game._tick_run(0.1)
	assert(game.fork_active and game.world.fork_root.visible)
	game.runner.lane = 2
	game.action("right") # Boundary swipes must still select a branch.
	assert(game.fork_choice == 1 and game.world.fork_target_side == 1)
	game.distance = game.FIRST_FORK - 0.1
	game._tick_run(0.1)
	assert(game.route == "rich" and not game.fork_active and game.fork_number == 1)
	assert(is_equal_approx(game.next_fork, game.FIRST_FORK + game.FORK_INTERVAL))
	game.runner.position.x = 3
	var before: int = game.coins
	var coin: Node3D = game._add_entity("coin", 2, game.Runner.Z)
	game._tick_pickup(coin, 0.016)
	assert(game.coins == before + 2, "Gold branch did not double the coin value")
	game.rng.seed = 1877
	var rich_hazards := 0
	for i in 1000: rich_hazards += game.plan_row(i, 10).obstacles.size()
	var rich_spacing: float = game.row_spacing(44, 10, 180)
	game.distance = game.next_fork - 104
	game._tick_fork()
	game.action("left")
	game.distance = game.next_fork
	game._tick_fork()
	assert(game.route == "calm" and game.fork_number == 2)
	game.rng.seed = 1877
	var calm_hazards := 0
	for i in 1000: calm_hazards += game.plan_row(i, 10).obstacles.size()
	assert(calm_hazards < rich_hazards * 0.7, "Calm branch did not reduce obstacles")
	assert(game.row_spacing(44, 10, 180) > rich_spacing * 1.2)
	assert(game.world.target_tint != Color.WHITE)
	assert(game.world.water_accents[0].visible and not game.world.market_accents[0].visible)
	assert(Visual.height_at(game.Runner.Z) == 0 and Visual.height_at(-100) < -10)
	var sample: Node3D = game._add_entity("barrier", 1, -186)
	assert(sample.appearance.scale.x <= 0.0011)
	var previous := 0.0
	for z in range(-185, -110):
		sample.position.z = z
		sample.update_perspective()
		assert(sample.appearance.scale.x >= previous)
		assert(sample.appearance.scale.x - previous < 0.03, "Distant actor popped in")
		previous = sample.appearance.scale.x
	assert(is_equal_approx(previous, 1.0))
	assert(sample.position.x == 0 and sample.position.y == 0, "Visual curvature changed collision coordinates")
	if "--journey-capture" in OS.get_cmdline_user_args():
		game.start_run()
		game.mode = game.Mode.PAUSED
		game.ui.overlay.hide()
		game._clear_entities()
		for z in [-25, -55, -90, -130, -175]:
			game._add_entity("barrier", 1, z)
		game.world.set_camera(0, 17, 0)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/curved-horizon.png")
		game.fork_active = true
		game._clear_entities()
		game.next_fork = 20
		game.world.begin_fork(-16, 0)
		game.world.advance(0)
		game._update_hud()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/fork-choice.png")
		for side in [1, -1]:
			game.fork_active = false
			game.route = "rich" if side > 0 else "calm"
			game.world.choose_route(side, 0)
			for i in 80: game.world.advance(0.6)
			game.world.set_camera(0, 17, 0)
			game._update_hud()
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png("res://build/route-gold.png" if side > 0 else "res://build/route-lagoon.png")
		print("Portrait render: ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " draw calls, ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " objects")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("JOURNEY PASS: repeatable swipe-selected forks, double coins, fewer hazards, persistent route themes, continuous horizon reveal and flat collision coordinates")
	quit()
