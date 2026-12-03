extends SceneTree

const Shop = preload("res://scripts/shop.gd")

func _initialize() -> void:
	var shop := Shop.new()
	var wallet := 10000
	var before := shop.data()
	assert(not shop.purchase("jump", 0).ok)
	assert(shop.data() == before, "An unaffordable purchase changed the inventory")
	assert(not shop.purchase("unknown", wallet).ok)
	for item in Shop.UPGRADES:
		for level in 3:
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
	assert(shop.power_duration("magnet") == 20)
	assert(shop.coin_value(3) == 2 and shop.coin_value(1) == 1)
	for item in Shop.TOOLS:
		for quantity in 5:
			var result := shop.purchase(item.id, wallet)
			assert(result.ok and result.balance == wallet - item.price)
			wallet = result.balance
		assert(not shop.purchase(item.id, wallet).ok)
	var restored := Shop.new()
	restored.load_data(JSON.parse_string(JSON.stringify(shop.data())))
	assert(restored.data() == shop.data(), "Purchased levels or tools were not restored")
	for run in 5:
		var granted := restored.take_run_tools()
		assert(granted.shield and granted.magnet and granted.boost)
		assert(restored.stock.shield == 4 - run)
	assert(restored.take_run_tools() == {"shield": false, "magnet": false, "boost": false})
	restored.load_data({"levels": {"jump": -4, "slide": 88, "magnet": "invalid"}, "stock": {"boost": 99, "shield": -1}})
	assert(restored.levels.jump == 0 and restored.levels.slide == 3 and restored.levels.magnet == 0)
	assert(restored.stock.boost == 5 and restored.stock.shield == 0)
	var migrated := Shop.new()
	migrated.load_data({})
	assert(migrated.price("jump") == 45 and migrated.stock.shield == 0)
	print("SHOP TEST PASS: prices, insufficient funds, caps, permanent effects, tool consumption, save round-trip and migration.")
	quit()
