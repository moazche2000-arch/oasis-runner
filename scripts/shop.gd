extends RefCounted
## Purchases use only the wallet earned in play. Permanent levels and stock persist.

const UPGRADES := [
	{"id": "jump", "name": "سيقان زنبركية", "description": "قفزة أعلى للنعامة في كل جولة", "prices": [45, 100, 190], "color": "f1c27a"},
	{"id": "slide", "name": "صحن الزحلقة", "description": "انزلاقة أغرب وأطول تحت العقبات", "prices": [40, 90, 170], "color": "a6dfd0"},
	{"id": "magnet", "name": "ريش مغناطيسي", "description": "ثلاث ثوانٍ إضافية للمغناطيس بكل مستوى", "prices": [55, 115, 210], "color": "eeb6d0"},
	{"id": "fortune", "name": "نعامة محظوظة", "description": "عملات إضافية أثناء جمع العملات", "prices": [80, 160, 280], "color": "e9cf84"},
]
const TOOLS := [
	{"id": "shield", "name": "خوذة البيضة", "description": "ابدأ الجولة بدرع يمتص صدمة واحدة", "price": 25, "color": "a6dfd0"},
	{"id": "magnet_pack", "name": "وجبة عملات", "description": "مغناطيس يعمل من بداية الجولة", "price": 20, "color": "eeb6d0"},
	{"id": "boost", "name": "فلفل صاروخي", "description": "اندفاع سريع وحماية مع بداية الجولة", "price": 30, "color": "f1b17a"},
]
const STOCK_KEYS := {"shield": "shield", "magnet_pack": "magnet", "boost": "boost"}
var levels := {"jump": 0, "slide": 0, "magnet": 0, "fortune": 0}
var stock := {"shield": 0, "magnet": 0, "boost": 0}

func catalog(tab: String) -> Array:
	return TOOLS if tab == "tools" else UPGRADES

func price(id: String) -> int:
	for item in UPGRADES:
		if item.id == id:
			return -1 if levels[id] >= item.prices.size() else int(item.prices[levels[id]])
	for item in TOOLS:
		if item.id == id:
			return -1 if stock[STOCK_KEYS[id]] >= 5 else int(item.price)
	return -1

func purchase(id: String, wallet: int) -> Dictionary:
	var cost := price(id)
	if cost < 0: return {"ok": false, "balance": wallet, "message": "وصلت للحد الأقصى"}
	if wallet < cost: return {"ok": false, "balance": wallet, "message": "اجمع عملات أكثر من اللعب"}
	if levels.has(id): levels[id] += 1
	else: stock[STOCK_KEYS[id]] += 1
	return {"ok": true, "balance": wallet - cost, "message": "تم الشراء! النعامة تقول شكرًا"}

func take_run_tools() -> Dictionary:
	var granted := {"shield": false, "magnet": false, "boost": false}
	for key in stock:
		if stock[key] > 0:
			stock[key] -= 1
			granted[key] = true
	return granted

func jump_impulse() -> float:
	return 10.8 + levels.jump * 0.55

func slide_duration() -> float:
	return 0.88 + levels.slide * 0.18

func power_duration(kind: String) -> float:
	return {"shield": 16.0, "magnet": 11.0 + levels.magnet * 3.0, "boost": 6.0}.get(kind, 0.0)

func coin_value(token_number: int) -> int:
	var every: int = [0, 8, 5, 3][levels.fortune]
	return 2 if every > 0 and token_number % every == 0 else 1

func data() -> Dictionary:
	return {"levels": levels.duplicate(), "stock": stock.duplicate()}

func load_data(raw: Variant) -> void:
	if not raw is Dictionary: return
	var saved_levels: Variant = raw.get("levels", {})
	var saved_stock: Variant = raw.get("stock", {})
	for key in levels: levels[key] = _value(saved_levels, key, 3)
	for key in stock: stock[key] = _value(saved_stock, key, 5)

func _value(raw: Variant, key: String, maximum: int) -> int:
	if not raw is Dictionary: return 0
	var value: Variant = raw.get(key, 0)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT: return 0
	return clampi(int(value), 0, maximum)
