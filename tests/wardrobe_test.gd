extends SceneTree
const Wardrobe = preload("res://scripts/wardrobe.gd")

func _initialize() -> void:
	_run.call_deferred()

func _assert_no_odds(node: Node) -> void:
	if node is Label or node is Button:
		assert(not "%" in node.text and not "٪" in node.text, "Drop odds leaked into the wardrobe UI")
	for child in node.get_children(): _assert_no_odds(child)

func _run() -> void:
	root.size = Vector2i(450, 800)
	var wardrobe := Wardrobe.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1293864
	var tiers := [0, 0, 0]
	var ids := {}
	for item in Wardrobe.CATALOG:
		assert(not ids.has(item.id))
		ids[item.id] = true
		tiers[item.tier] += 1
		assert(ResourceLoader.exists("res://assets/clothes/" + item.id + ".scn"))
		assert(ResourceLoader.exists("res://assets/clothes/icons/" + item.id + ".png"))
	assert(tiers[0] > tiers[1] and tiers[1] > tiers[2] and tiers[2] > 0 and ids.size() >= 30)
	assert(Wardrobe.rarity("missing").is_empty())
	var counts := [0, 0, 0]
	var seen := {}
	for i in 100000:
		var id := Wardrobe.roll(rng)
		counts[Wardrobe.info(id).tier] += 1
		seen[id] = true
	assert(counts[0] >= 80000 and counts[0] <= 85000)
	assert(counts[1] >= 10000 and counts[1] <= 15000)
	assert(counts[2] >= 1000 and counts[2] <= 5000)
	assert(seen.size() == ids.size())
	assert(wardrobe.open_pack(rng).is_empty() and not wardrobe.equip("engineer"))
	wardrobe.owned = ids.duplicate()
	wardrobe.equip("engineer")
	wardrobe.collect_pack()
	var result := wardrobe.open_pack(rng)
	assert(result["duplicate"] and wardrobe.packs == 0 and wardrobe.equipped == "engineer" and wardrobe.owned == ids)
	var restored := Wardrobe.new()
	wardrobe.packs = 3
	restored.load_data(JSON.parse_string(JSON.stringify(wardrobe.data())))
	assert(restored.data() == wardrobe.data())
	restored.load_data({"owned": ["missing", "doctor", 9], "equipped":"engineer", "packs":-5})
	assert(restored.owned == {"doctor":true} and restored.equipped == "" and restored.packs == 0)
	restored.load_data({})
	assert(restored.owned.is_empty() and restored.packs == 0)
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://wardrobe-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.set_physics_process(false)
	game.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.start_run()
	assert(game.next_package_distance >= 2000 and game.next_package_distance <= 3000)
	game.mode = game.Mode.RUNNING
	game.next_fork = 100000000
	game._clear_entities()
	game.next_package_distance = 2000
	game.distance = 1889
	game._tick_package_spawn()
	assert(game.entities.is_empty())
	for i in 100:
		game._clear_entities()
		var checkpoint: float = game.next_package_distance
		game.distance = checkpoint - 110
		for lane in 3: game._add_entity("train", lane, game.Runner.Z - 110)
		game._tick_package_spawn()
		var gifts := 0
		for e in game.entities:
			if e.kind == "package":
				gifts += 1
				assert(is_equal_approx(game.distance + game.Runner.Z - e.position.z, checkpoint))
				for obstacle in game.entities:
					if obstacle.is_obstacle() and obstacle.lane == e.lane: assert(obstacle.used)
		assert(gifts == 1)
		assert(game.next_package_distance - checkpoint >= 2000 and game.next_package_distance - checkpoint <= 3000)
		# Pass and miss the gift: no substitute at the same distance.
		game._clear_entities()
		game.distance = checkpoint + 20
		game._tick_package_spawn()
		assert(game.entities.is_empty())
	game.distance = 500
	game.next_package_distance = 2500
	game.next_row_z = -10000
	game.wardrobe = Wardrobe.new()
	game.runner.position.x = 0
	game.runner.height = 0
	game._add_entity("package", 1, game.Runner.Z - 0.3)
	for i in 2: game._tick_run(1.0 / 60)
	assert(game.wardrobe.packs == 1 and game.run_packages == 1)
	game.open_clothing_pack()
	assert(game.wardrobe.packs == 1, "Pack opened during a run")
	game._end_run()
	assert(game.wardrobe.packs == 1, "Death discarded earned packs")
	game.mode = game.Mode.RESULTS
	game.bank = 1234
	game.wardrobe.owned = ids.duplicate()
	game.open_clothing_pack()
	assert(game.wardrobe.packs == 0 and game.bank == 1234 and game.wardrobe.owned == ids, "Duplicate granted a substitute reward")
	var rider_transform: Transform3D = game.runner.rider.transform
	for item in Wardrobe.CATALOG:
		game.equip_clothing(item.id)
		assert(game.runner.outfit_id == item.id and game.runner.clothing_parts.size() == 7)
		assert(game.runner.rider.transform == rider_transform)
		for part in game.runner.clothing_parts:
			assert(not game.runner.rider.is_ancestor_of(part), "Garment attached to rider")
	game.wardrobe.packs = 4
	game.equip_clothing("engineer")
	game.save_data()
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(isolated))
	assert(save.wardrobe.packs == 4 and save.wardrobe.equipped == "engineer" and save.bank == 1234)
	game.wardrobe = Wardrobe.new()
	game._load_data()
	assert(game.wardrobe.packs == 4 and game.wardrobe.owned.size() == 35 and game.runner.outfit_id == "engineer")
	game.mode = game.Mode.MENU
	game.wardrobe = Wardrobe.new()
	game.ui.show_shop("menu", "clothes")
	var grid: GridContainer = game.ui.modal.get_node("ClothesCollection").get_child(0)
	assert(grid.get_child_count() == 35)
	for card in grid.get_children():
		assert(card.disabled)
		assert(card.get_child(1).text == "لباس مجهول")
		assert(card.get_node_or_null("RarityBadge") == null, "Undiscovered garment revealed its rarity")
	_assert_no_odds(game.ui.modal)
	game.wardrobe.owned = ids.duplicate()
	game.ui.show_shop("menu", "clothes")
	grid = game.ui.modal.get_node("ClothesCollection").get_child(0)
	for item in Wardrobe.CATALOG:
		var badge: Label = grid.get_node("Outfit_" + item.id + "/RarityBadge")
		assert(badge.text == ["شائع", "نادر", "أسطوري"][item.tier])
		assert(badge.get_theme_color("font_color").is_equal_approx(Color(Wardrobe.rarity(item.id).color)))
	for id in ["engineer", "spider", "cosmic"]:
		for duplicate in [false, true]:
			game.ui.show_pack_reveal({"id":id, "name":Wardrobe.info(id).name, "duplicate":duplicate})
			assert(game.ui.modal.get_node("RarityBadge").text == Wardrobe.rarity(id).name)
			_assert_no_odds(game.ui.modal)
		game.ui.WardrobeUI.detail(game.ui, id)
		assert(game.ui.modal.get_node("RarityBadge").text == Wardrobe.rarity(id).name)
	game.wardrobe = Wardrobe.new()
	game.ui.show_shop("menu", "clothes")
	if "--wardrobe-capture" in OS.get_cmdline_user_args():
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/clothes-locked.png")
		game.wardrobe.owned = ids.duplicate()
		game.wardrobe.packs = 3
		game.ui.show_shop("menu", "clothes")
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/clothes-unlocked.png")
		var collection: ScrollContainer = game.ui.modal.get_node("ClothesCollection")
		collection.scroll_vertical = int(collection.get_v_scroll_bar().max_value)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/clothes-rarities.png")
		game.ui.show_pack_reveal({"id":"cosmic", "name":"سلطانة المجرّة", "duplicate":false})
		await create_timer(0.5).timeout
		root.get_texture().get_image().save_png("res://build/clothes-reveal.png")
		game.ui.overlay.hide()
		game.mode = game.Mode.RUNNING
		game.runner.reset()
		game.flash.color.a = 0
		game.world.reset_route()
		game.runner.set_outfit("phoenix")
		game.world.set_camera(0, 25, 0)
		game.ui.show_game()
		game._clear_entities()
		game._add_entity("package", 2, -21)
		game._update_hud()
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/clothes-run.png")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("WARDROBE PASS: 35 garments, weighted 100000 rolls, duplicates without rewards, 100 rare road intervals, save retention, rarity badges on discovered garments/reveals/details only, no displayed odds, ostrich-only equipment")
	quit()
