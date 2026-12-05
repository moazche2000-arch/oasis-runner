extends SceneTree

const Shop = preload("res://scripts/shop.gd")

func _initialize() -> void:
	var shop := Shop.new()
	var wallet := 10000000
	assert(shop.capacity() == 1 and shop.stock_total() == 0)
	assert(shop.price("jump") == 15000 and shop.price("slide") == 12000 and shop.price("magnet") == 18000 and shop.price("fortune") == 24000)
	assert(shop.price("shield") == 250 and shop.price("magnet_pack") == 200 and shop.price("boost") == 300)
	for upgrade in Shop.UPGRADES + [Shop.BAG]:
		var previous_cost := 0
		for cost in upgrade.prices:
			assert(cost >= 10000 and cost > previous_cost, "Permanent prices must be high and rise at every level")
			if previous_cost > 0: assert(cost >= previous_cost * 2)
			previous_cost = cost
			for tool in Shop.TOOLS:
				assert(cost > tool.price, "Every permanent tier must cost more than a round tool")
	var before := shop.data()
	assert(not shop.purchase("jump", 0).ok)
	assert(shop.data() == before, "An unaffordable purchase changed the inventory")
	assert(not shop.purchase("unknown", wallet).ok)
	for item in Shop.UPGRADES:
		for level in item.prices.size():
			var price: int = item.prices[level]
			assert(shop.price(item.id) == price)
			var result := shop.purchase(item.id, wallet)
			assert(result.ok and result.balance == wallet - price)
			wallet = result.balance
			assert(shop.levels[item.id] == level + 1)
		assert(shop.price(item.id) == -1)
		assert(not shop.purchase(item.id, wallet).ok)
	assert(shop.jump_impulse() > 10.8)
	assert(shop.slide_duration() > 0.88)
	assert(shop.power_duration("magnet") == 26)
	assert(shop.coin_value(3) == 2 and shop.coin_value(1) == 2)
	var result := shop.purchase("shield", wallet)
	assert(result.ok)
	wallet = result.balance
	before = shop.data()
	assert(not shop.purchase("magnet_pack", wallet).ok and not shop.purchase("shield", wallet).ok)
	assert(shop.data() == before, "Full bag purchase changed inventory")
	for level in 3:
		result = shop.purchase("bag", wallet)
		assert(result.ok)
		wallet = result.balance
		assert(shop.capacity() == [3, 4, 5][level])
		result = shop.purchase("magnet_pack", wallet)
		assert(result.ok)
		wallet = result.balance
	assert(shop.purchase("boost", wallet).ok)
	assert(shop.stock_total() == 5)
	assert(shop.price("bag") == -1 and not shop.purchase("bag", wallet).ok)
	assert(not shop.purchase("boost", wallet).ok, "Different tool types bypassed the total bag limit")
	var restored := Shop.new()
	restored.load_data(JSON.parse_string(JSON.stringify(shop.data())))
	assert(restored.data() == shop.data(), "Purchased levels or tools were not restored")
	assert(not restored.consume_tool("unknown"))
	assert(restored.consume_tool("magnet") and restored.stock.magnet == 2)
	assert(restored.stock.shield == 1 and restored.stock.boost == 1, "Using one tool consumed other types")
	assert(restored.consume_tool("shield") and not restored.consume_tool("shield"))
	assert(restored.stock_total() == 3)
	var permanent_levels := restored.levels.duplicate()
	restored.lose_round_tools()
	assert(restored.stock_total() == 0 and restored.levels == permanent_levels)
	restored.lose_round_tools()
	assert(restored.stock_total() == 0 and restored.levels == permanent_levels, "Repeated death changed owned upgrades")
	restored.load_data({"levels": {"jump": -4, "slide": 88, "magnet": "invalid"}, "stock": {"boost": 99, "shield": -1}})
	assert(restored.levels.jump == 0 and restored.levels.slide == 5 and restored.levels.magnet == 0)
	assert(restored.stock.boost == 5 and restored.stock.shield == 0)
	var legacy := Shop.new()
	legacy.load_data({"levels": {"jump": 2}, "stock": {"shield": 5, "magnet": 4, "boost": 3}})
	assert(legacy.capacity() == 1 and legacy.stock_total() == 12, "Existing paid stock was lost during migration")
	assert(not legacy.purchase("shield", 100000).ok, "Overflow migration allowed new purchases")
	assert(legacy.levels.jump == 2)
	var old_maxed := Shop.new()
	old_maxed.load_data({"levels": {"jump": 3, "slide": 3, "magnet": 3, "fortune": 3, "bag": 3}})
	assert(old_maxed.levels.jump == 3 and old_maxed.capacity() == 5)
	assert(old_maxed.price("jump") == 250000 and old_maxed.max_level("jump") == 5, "Old upgrades were reset or cannot progress into the new levels")
	var migrated := Shop.new()
	migrated.load_data({})
	assert(migrated.price("jump") == 15000 and migrated.stock.shield == 0)
	print("SHOP TEST PASS: expensive permanent upgrades, shared bag capacity, manual tools, death loss, permanent retention, save migration.")
	quit()
