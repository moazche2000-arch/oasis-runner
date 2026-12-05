extends SceneTree
const Main = preload("res://scripts/main.gd")
const Pickup = preload("res://scripts/pickup.gd")

func _initialize() -> void:
	var game := Main.new()
	var jump_rows := 0
	var slide_rows := 0
	for level in range(1, 6):
		var last_wall := -100
		for index in 2000:
			var row: Dictionary = game.plan_row(index, level)
			var required: String = row.get("required", "")
			if required.is_empty():
				assert(row.safe >= 0 and row.safe <= 2)
				for obstacle in row.obstacles: assert(obstacle.lane != row.safe)
				continue
			assert(index >= 6 and index - last_wall >= 7, "Required-action walls are too close together")
			last_wall = index
			assert(row.safe == -1 and row.obstacles.size() == 3)
			var lanes := {}
			for obstacle in row.obstacles:
				lanes[obstacle.lane] = true
				var sample := Pickup.new()
				sample.kind = obstacle.kind
				assert(sample.hits(0, false), "A full-width wall had a walk-through lane")
				if required == "jump":
					assert(not sample.hits(1.6, false) and sample.hits(0, true))
				else:
					assert(not sample.hits(0, true) and sample.hits(1.6, false))
				sample.free()
			assert(lanes.size() == 3)
			if required == "jump": jump_rows += 1
			else: slide_rows += 1
	for speed in [17.0, 24.0, 36.0, 44.0, 53.0]:
		var previous := INF
		for seconds in [0.0, 30.0, 90.0, 180.0, 360.0, 900.0]:
			var spacing: float = game.row_spacing(speed, 1, seconds)
			assert(spacing <= previous, "Row spacing widened with time at fixed speed")
			assert(spacing >= 28 and spacing / speed >= 0.57 - 0.0001, "No time for a two-lane dodge")
			previous = spacing
		assert(previous < game.row_spacing(speed, 1, 0), "Long runs never tightened the obstacle spacing")
	assert(jump_rows > 500 and slide_rows > 500)
	game.free()
	print("ROUTES PASS: 10000 rows, full-width jump/slide walls, no impossible walls, shorter spacing with recovery time")
	_exercise_walls.call_deferred()

func _exercise_walls() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://route-collision-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.audio.muted = true
	for required in ["jump", "slide"]:
		for x in [-3.0, -1.5, 0.0, 1.5, 3.0]:
			for perform_action in [false, true]:
				game.start_run()
				game.mode = game.Mode.RUNNING
				game._clear_entities()
				game.runner.position.x = x
				if perform_action:
					if required == "jump": game.runner.height = 1.6
					else: game.runner.slide_left = 0.5
				for lane in 3:
					var kind: String = ["barrier", "barrels", "boulder"][lane] if required == "jump" else "canopy"
					var obstacle: Node3D = game._add_entity(kind, lane, game.Runner.Z)
					obstacle.required_action = required
					game._tick_obstacle(obstacle)
					if game.mode != game.Mode.RUNNING: break
				assert((game.mode == game.Mode.RUNNING) == perform_action, "Wall allowed lane-switching through a gap or rejected the correct action")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("WALL COLLISIONS PASS: every lane and lane boundary requires a jump/slide, without shield or boost")
	quit()
