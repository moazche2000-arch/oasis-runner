extends SceneTree
const Shop = preload("res://scripts/shop.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(450, 800)
	var legacy := Shop.new()
	legacy.load_data({"levels":{"jump":3}, "stock":{"shield":1}})
	assert(legacy.levels.start_speed == 0 and legacy.start_speed() == 17.0 and legacy.levels.jump == 3)
	for level in 5:
		var price: int = legacy.price("start_speed")
		var purchased := legacy.purchase("start_speed", 2000000)
		assert(purchased.ok and purchased.balance == 2000000 - price)
		assert(is_equal_approx(legacy.start_speed() * 3.6, [85, 100, 115, 130, 145][level]))
	assert(legacy.price("start_speed") == -1)
	legacy.lose_round_tools()
	assert(legacy.levels.start_speed == 5)
	var restored := Shop.new()
	restored.load_data(JSON.parse_string(JSON.stringify(legacy.data())))
	assert(restored.start_speed() == legacy.start_speed())
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://speed-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.set_physics_process(false)
	game.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.audio.muted = true
	for sample in [[17, 2000], [22.9, 2000], [23, 3000], [29, 4000], [35, 5000], [41, 6000], [44, 6000], [53, 6000]]:
		assert(game.package_gap_bounds(sample[0]) == Vector2i(sample[1], sample[1] + 1000))
	for level in 6:
		game.shop.levels.start_speed = level
		game.start_run()
		var initial: float = game.Shop.START_SPEEDS[level]
		assert(is_equal_approx(game.speed, initial) and game.run_seconds == 0 and game.stage == 1)
		var bounds: Vector2i = game.package_gap_bounds(initial)
		assert(game.next_package_distance >= bounds.x and game.next_package_distance <= bounds.y)
		game._clear_entities()
		game.next_row_z = -10000
		game.next_fork = 100000000
		game.mode = game.Mode.RUNNING
		for i in 60: game._tick_run(1.0 / 60)
		assert(game.speed > initial, "Starting speed upgrade decayed back to the old baseline")
		# Temporary boosts do not permanently move the next gift further away.
		var natural: float = game.natural_speed()
		game.powers.boost = 0.03
		game.speed = natural + 9.0
		game.next_package_distance = game.distance + 100
		var checkpoint: float = game.next_package_distance
		game._tick_package_spawn()
		bounds = game.package_gap_bounds(natural)
		assert(game.next_package_distance - checkpoint >= bounds.x - 0.001 and game.next_package_distance - checkpoint <= bounds.y + 0.001, "Wrong interval: level=%s natural=%s gap=%s bounds=%s" % [level, natural, game.next_package_distance - checkpoint, bounds])
		game._clear_entities()
		for i in 120: game._tick_run(1.0 / 60)
		assert(game.speed >= initial and game.speed < initial + 2.0)
		game.run_seconds = 1000
		for i in 240: game._tick_run(1.0 / 60)
		assert(is_equal_approx(game.speed, 44.0), "Upgraded run lost the existing speed cap")
	game.start_run()
	game.mode = game.Mode.RUNNING
	game.next_fork = 100000000
	game._clear_entities()
	game.next_package_distance = 2500
	var last_minimum := 0
	for step in 200:
		game._clear_entities()
		game.run_seconds = step * 2.0
		var bounds: Vector2i = game.package_gap_bounds(game.natural_speed())
		assert(bounds.x >= last_minimum)
		last_minimum = bounds.x
		var checkpoint: float = game.next_package_distance
		game.distance = checkpoint - 110
		game._tick_package_spawn()
		assert(game.entities.size() == 1 and game.entities[0].kind == "package")
		var interval: float = game.next_package_distance - checkpoint
		assert(interval >= bounds.x and interval <= bounds.y)
		game._clear_entities()
		game.distance = checkpoint + 20
		game._tick_package_spawn()
		assert(game.entities.is_empty(), "Missed gift was replaced before the next interval")
	game.mode = game.Mode.MENU
	game.bank = 2000000
	game.shop.levels.start_speed = 2
	game.save_data()
	game.shop = Shop.new()
	game._load_data()
	assert(game.shop.levels.start_speed == 2 and is_equal_approx(game.shop.start_speed() * 3.6, 100.0))
	game.ui.show_shop("menu", "upgrades")
	var scroll: ScrollContainer = game.ui.modal.get_node("PermanentUpgrades")
	var list: VBoxContainer = scroll.get_child(0)
	assert(list.get_child_count() == 5 and list.has_node("Upgrade_start_speed"))
	if "--speed-capture" in OS.get_cmdline_user_args():
		await process_frame
		await process_frame
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/start-speed-upgrade.png")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("SPEED PASS: five saved start-speed tiers, continued acceleration, existing cap, 200 speed-scaled gift intervals, no missed-gift replacements or temporary-boost penalty, scrollable store")
	quit()
