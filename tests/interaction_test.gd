extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _touch(position: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * position
	event.pressed = pressed
	event.index = index
	Input.parse_input_event(event)

func _drag(from: Vector2, movement: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = root.get_final_transform() * (from + movement)
	event.relative = movement * root.get_final_transform().get_scale()
	event.index = 0
	Input.parse_input_event(event)

func _state(game: Node) -> Array:
	var actors := []
	for e in game.entities: actors.append([e.transform, e.appearance.transform, e.used])
	return [game.distance, game.run_seconds, game.elapsed, game.speed, game.powers.duplicate(), game.next_package_distance,
		game.world.traveled, game.world.camera.transform, game.world.camera.fov, game.runner.transform,
		game.runner.model.transform, game.runner.height, game.runner.slide_left, game.runner.invulnerable,
		game.challenges.data(), actors]

func _run() -> void:
	root.size = Vector2i(450, 800)
	# Enables Godot's native touchscreen scrolling in the desktop test runner.
	Input.emulate_touch_from_mouse = true
	await process_frame
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://interaction-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.set_physics_process(false)
	game.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.audio.muted = true
	for unlocked in [false, true]:
		if unlocked:
			for item in game.Wardrobe.CATALOG: game.wardrobe.owned[item.id] = true
		game.ui.show_shop("menu", "clothes")
		await process_frame
		await process_frame
		var scroll: ScrollContainer = game.ui.modal.get_node("ClothesCollection")
		var grid: GridContainer = scroll.get_child(0)
		var point: Vector2 = grid.get_child(0).get_global_rect().get_center()
		_touch(point, true)
		await process_frame
		_drag(point, Vector2(0, -110))
		await process_frame
		assert(scroll.scroll_vertical > 70, "Swiping over a clothing card did not scroll")
		_touch(point + Vector2(0, -110), false)
		await process_frame
		assert(game.ui.last_overlay == "shop", "Dragging opened a garment instead of scrolling")
		# A second swipe on the gap between columns must also move the collection.
		point = scroll.get_global_rect().position + Vector2(189, 210)
		var before: int = scroll.scroll_vertical
		_touch(point, true)
		await process_frame
		_drag(point, Vector2(0, -90))
		await process_frame
		assert(scroll.scroll_vertical > before + 40, "Swiping between cards did not scroll")
		_touch(point + Vector2(0, -90), false)
		await process_frame
	game.ui.show_shop("menu", "clothes")
	await process_frame
	await process_frame
	var collection: ScrollContainer = game.ui.modal.get_node("ClothesCollection")
	var point: Vector2 = collection.get_child(0).get_child(0).get_global_rect().get_center()
	_touch(point, true)
	await process_frame
	_touch(point, false)
	await process_frame
	assert(game.ui.last_overlay == "clothing", "Tapping an unlocked garment stopped opening its preview")
	game.start_run()
	game.mode = game.Mode.RUNNING
	game._clear_entities()
	game.next_row_z = -10000
	game.speed = 30
	game.run_seconds = 50
	game.distance = 900
	game.world.set_camera(0, 30, 0)
	game.powers.shield = 5
	game.runner.invulnerable = 0.4
	var obstacle: Node3D = game._add_entity("barrier", 1, game.Runner.Z - 10)
	game.pause_run()
	var frozen := _state(game)
	game.resume_run()
	assert(game.mode == game.Mode.RESUMING and game.countdown == 3.0)
	assert(not game.ui.overlay.visible and game.ui.hud.visible and game.ui.resume_countdown_visible)
	assert(game.ui.countdown_label.text == "٣")
	var obstacle_screen: Vector2 = game.world.camera.unproject_position(obstacle.appearance.global_position + Vector3(0, 1, 0))
	assert(not game.ui.countdown_label.get_global_rect().has_point(obstacle_screen), "Resume countdown hides the approaching obstacle")
	game.shop.stock.shield = 1
	game.use_inventory_tool("shield")
	game.action("right")
	game.action("jump")
	assert(game.shop.stock.shield == 1 and game.runner.lane == 1 and game.runner.velocity_y == 0)
	for digit in [2, 1]:
		for i in 60: game._physics_process(1.0 / 60)
		assert(game.mode == game.Mode.RESUMING and game.ui.countdown_label.text == game.ui.ar(digit))
		assert(_state(game) == frozen, "Resume countdown advanced the world or consumed powers")
	if "--interaction-capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/resume-countdown.png")
	for i in 59: game._physics_process(1.0 / 60)
	assert(game.mode == game.Mode.RESUMING and _state(game) == frozen)
	game._physics_process(1.0 / 60)
	assert(game.mode == game.Mode.RUNNING and _state(game) == frozen)
	assert(game.ui.countdown_label.text == "" and not game.ui.resume_countdown_visible)
	game._physics_process(1.0 / 60)
	assert(game.distance > frozen[0] and game.powers.shield < 5)
	# Android Back and interruptions during the countdown always restart a full 3 s.
	game.pause_run()
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(game.mode == game.Mode.RESUMING and game.countdown == 3.0)
	for i in 90: game._physics_process(1.0 / 60)
	var interrupted := _state(game)
	game._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(game.mode == game.Mode.PAUSED)
	for i in 60: game._physics_process(1.0 / 60)
	assert(_state(game) == interrupted)
	game.resume_run()
	assert(game.countdown == 3.0)
	game.resume_run()
	assert(game.countdown == 3.0 and game.mode == game.Mode.RESUMING)
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(game.mode == game.Mode.PAUSED)
	game.resume_run()
	game.go_home()
	assert(not game.ui.resume_countdown_visible and game.ui.countdown_label.text == "")
	game.start_run()
	game.pause_run()
	game.resume_run()
	for i in 180: game._physics_process(1.0 / 60)
	assert(game.mode == game.Mode.RUNNING, "Pausing the initial countdown added a second countdown")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("INTERACTION PASS: touch swipes on locked/unlocked cards and gaps, no accidental previews, tap to preview; visible 3-2-1 resume, frozen world/powers, interrupt-safe restart and Android Back")
	quit()
