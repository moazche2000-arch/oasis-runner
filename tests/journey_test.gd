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
	game.distance = 1000
	game._tick_fork()
	assert(not game.fork_active, "An early fork appeared before a long opening run")
	game.distance = game.FIRST_FORK - 106
	game._tick_run(0.1)
	assert(game.fork_active and game.world.fork_root.visible)
	game.fork_options = {"left": "calm", "right": "rich"}
	game.runner.lane = 2
	game.action("right")
	assert(game.fork_choice == 0 and game.world.fork_target_side == -1, "Swiping chose a route before the decision screen")
	game.distance = game.FIRST_FORK - 0.1
	game._tick_run(0.1)
	assert(game.mode == game.Mode.FORK_CHOICE and game.route == "normal")
	assert(is_equal_approx(game.distance, game.FIRST_FORK), "Overshot the fork")
	assert(game.ui.overlay.visible and game.ui.last_overlay == "fork" and game.ui.fork_buttons.size() == 2)
	game.powers.shield = 7.0
	var frozen := [game.distance, game.run_seconds, game.elapsed, game.speed, game.powers.duplicate(), game.world.traveled, game.runner.position, game.runner.height, game.challenges.data(), game.world.camera.transform]
	for frame in 600:
		game._physics_process(1.0 / 60)
		game._tick_run(1.0 / 60)
	assert(frozen == [game.distance, game.run_seconds, game.elapsed, game.speed, game.powers.duplicate(), game.world.traveled, game.runner.position, game.runner.height, game.challenges.data(), game.world.camera.transform], "Waiting at the fork advanced gameplay or consumed tools")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.resume_run()
	game.go_home()
	game._choose_route(0)
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.physical_keycode = KEY_ESCAPE
	game._unhandled_input(escape)
	assert(game.mode == game.Mode.FORK_CHOICE and game.ui.overlay.visible, "Choice was bypassed without selecting a road")
	game.ui.fork_buttons.right.pressed.emit()
	assert(game.mode == game.Mode.RUNNING and game.route == "rich" and not game.fork_active and not game.ui.overlay.visible)
	var committed: float = game.next_fork
	game.ui.fork_buttons.left.pressed.emit()
	assert(game.next_fork == committed and game.route == "rich", "Double-click chose two roads")
	assert(game.next_fork - game.FIRST_FORK >= 2600 and game.next_fork - game.FIRST_FORK <= 3800)
	game.runner.position.x = 3
	var before: int = game.coins
	var coin: Node3D = game._add_entity("coin", 2, game.Runner.Z)
	game._tick_pickup(coin, 0.016)
	assert(game.coins == before + 2)
	game.rng.seed = 1877
	var rich_hazards := 0
	for i in 1000: rich_hazards += game.plan_row(i, 10).obstacles.size()
	var rich_spacing: float = game.row_spacing(44, 10, 180)
	_choose(game, "calm")
	game.rng.seed = 1877
	var calm_hazards := 0
	for i in 1000: calm_hazards += game.plan_row(i, 10).obstacles.size()
	assert(calm_hazards < rich_hazards * 0.7 and game.row_spacing(44, 10, 180) > rich_spacing * 1.2)
	_choose(game, "magnetic")
	game.runner.reset()
	game._clear_entities()
	var attracted: Node3D = game._add_entity("coin", 0, game.Runner.Z - 12)
	for i in 45: game._tick_pickup(attracted, 1.0 / 60)
	assert(attracted.position.x > -0.1 and game.powers.magnet == 0, "Magnetic route failed without a tool")
	game.powers.shield = 0
	_choose(game, "guardian")
	assert(game.powers.shield > 0)
	_choose(game, "agile")
	assert(game.runner.jump_impulse > game.shop.jump_impulse() and game.runner.slide_duration > game.shop.slide_duration())
	_choose(game, "rewards")
	assert(is_equal_approx(game.runner.jump_impulse, game.shop.jump_impulse()), "Previous route upgrades leaked")
	game.challenges.completed = 0
	game.challenges.progress = 7
	var balance: int = game.bank
	game._challenge_event("coins")
	assert(game.bank - balance == 30, "Challenge route did not add its 50 percent reward")
	var seen := {}
	game.route_rng.seed = 1772
	for i in 1000:
		var options: Dictionary = game.roll_fork_options()
		assert(options.left != options.right and options.left != game.route and options.right != game.route)
		seen[options.left] = true
		seen[options.right] = true
		game.route = options.left
	assert(seen.size() == 6, "Fork benefits did not vary")
	var sample: Node3D = game._add_entity("train", 1, -186)
	assert(sample.appearance.scale.x <= 0.0011)
	var previous := 0.0
	for z in range(-185, -110):
		sample.position.z = z
		sample.update_perspective()
		assert(sample.appearance.scale.x >= previous and sample.appearance.scale.x - previous < 0.03)
		previous = sample.appearance.scale.x
	assert(is_equal_approx(previous, 1.0))
	# Front/rear wheel planes must follow the same tiled road, on both branches.
	var contacts := 0
	for phase in [0.0, 4.0, 9.0, 17.0]:
		Visual.traveled = phase
		for side in [-1, 1]:
			for fork_z in [-100.0, -20.0, 4.0, 24.0, 80.0, 150.0]:
				Visual.set_fork(fork_z, side, 1.0)
				for z in [-100.0, -70.0, -40.0, -5.0, 4.0]:
					sample.position.z = z
					sample.update_perspective()
					assert(sample.position.x == 0 and sample.position.y == 0)
					assert(absf(sample.appearance.rotation.z) < 0.001)
					for wheel_z in [-3.6, 3.6]:
						var wheel: Vector3 = sample.appearance.transform * Vector3(0, 0, wheel_z)
						var clearance := wheel.y - Visual.surface_height(z + wheel.z)
						assert(clearance > -0.10 and clearance < 0.13, "Vehicle sinks/floats above the road: %s" % clearance)
						contacts += 1
	Visual.traveled = game.world.traveled
	for side in [-1, 1]:
		game.world.reset_route()
		game.world.set_camera(0, 44, 0)
		game.world.begin_fork(-20, {"left": "calm", "right": "rich"})
		game.world.choose_route(side, "rich" if side > 0 else "calm")
		for frame in 240:
			var old_basis: Basis = game.world.camera.basis
			game.world.advance(44.0 / 60)
			game.world.set_camera(1.0 / 60, 44, 0)
			assert(absf(game.world.camera.basis.x.y) < 0.0001, "Camera horizon rolled")
			assert(old_basis.get_rotation_quaternion().angle_to(game.world.camera.basis.get_rotation_quaternion()) < 0.035, "Camera snapped during a fork")
	if "--journey-capture" in OS.get_cmdline_user_args():
		game.start_run()
		game.mode = game.Mode.PAUSED
		game.ui.overlay.hide()
		game._clear_entities()
		for z in [-8, -28, -65, -105]: game._add_entity("train", 0 if z == -8 else 2, z)
		game.world.advance(0)
		game.world.set_camera(0, 17, 0)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/vehicles-grounded.png")
		game._clear_entities()
		game.fork_active = true
		game.fork_options = {"left": "magnetic", "right": "agile"}
		game.next_fork = 20
		game.world.begin_fork(-16, game.fork_options)
		game.world.advance(0)
		game.mode = game.Mode.RUNNING
		game._present_fork_choice()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/fork-choice.png")
		game.ui.overlay.hide()
		game.mode = game.Mode.PAUSED
		for id in ["rich", "calm"]:
			game.fork_active = false
			game.route = id
			game.world.choose_route(1 if id == "rich" else -1, id)
			for i in 100: game.world.advance(0.6)
			game.world.set_camera(0, 17, 0)
			game._update_hud()
			await process_frame
			await process_frame
			root.get_texture().get_image().save_png("res://build/route-" + id + ".png")
		game.bank = 2000000
		for item in game.Shop.UPGRADES: game.shop.levels[item.id] = 4
		game.ui.show_shop("results", "upgrades")
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/permanent-levels.png")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("JOURNEY PASS: mandatory paused choices, no timer/input bypass, six verified benefits, ", contacts, " vehicle contact samples, level/smooth camera and continuous reveal")
	quit()

func _choose(game: Node, id: String) -> void:
	game.fork_active = true
	game.mode = game.Mode.FORK_CHOICE
	game.fork_options.left = id
	game.ui.show_fork_choice()
	game.ui.fork_buttons.left.pressed.emit()
	assert(game.mode == game.Mode.RUNNING and game.route == id)
