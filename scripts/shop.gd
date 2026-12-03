extends RefCounted
## Permanent levels persist; all stored round tools are lost on death.

const UPGRADES := [
	{"id": "jump", "name": "سيقان زنبركية", "description": "قفزة أعلى للنعامة في كل جولة", "prices": [1500, 4000, 8000], "color": "f1c27a"},
	{"id": "slide", "name": "صحن الزحلقة", "description": "انزلاقة أغرب وأطول تحت العقبات", "prices": [1200, 3500, 7000], "color": "a6dfd0"},
	{"id": "magnet", "name": "ريش مغناطيسي", "description": "ثلاث ثوانٍ إضافية للمغناطيس بكل مستوى", "prices": [1800, 4500, 9000], "color": "eeb6d0"},
	{"id": "fortune", "name": "نعامة محظوظة", "description": "عملات إضافية أثناء جمع العملات", "prices": [2400, 6000, 12000], "color": "e9cf84"},
]
const TOOLS := [
	{"id": "shield", "name": "خوذة البيضة", "description": "اضغط أيقونتها وقت الحاجة لصدمة واحدة", "price": 250, "color": "a6dfd0"},
	{"id": "magnet_pack", "name": "وجبة عملات", "description": "اضغط أيقونتها لجذب العملات حولك", "price": 200, "color": "eeb6d0"},
	{"id": "boost", "name": "فلفل صاروخي", "description": "اضغط أيقونته للاندفاع مع الحماية", "price": 300, "color": "f1b17a"},
]
const BAG := {"id": "bag", "name": "حقيبة النعامة", "prices": [1000, 2500, 5000]}
const BAG_CAPACITIES := [1, 3, 4, 5]
const STOCK_KEYS := {"shield": "shield", "magnet_pack": "magnet", "boost": "boost"}
var levels := {"jump": 0, "slide": 0, "magnet": 0, "fortune": 0, "bag": 0}
var stock := {"shield": 0, "magnet": 0, "boost": 0}

func catalog(tab: String) -> Array:
	return TOOLS if tab == "tools" else UPGRADES

func price(id: String) -> int:
	if id == "bag":
		return -1 if levels.bag >= BAG.prices.size() else int(BAG.prices[levels.bag])
	for item in UPGRADES:
		if item.id == id:
			return -1 if levels[id] >= item.prices.size() else int(item.prices[levels[id]])
	for item in TOOLS:
		if item.id == id:
			return -1 if stock_total() >= capacity() else int(item.price)
	return -1

func purchase(id: String, wallet: int) -> Dictionary:
	if STOCK_KEYS.has(id) and stock_total() >= capacity():
		return {"ok": false, "balance": wallet, "message": "الحقيبة ممتلئة. استخدم أداة أو طوّر الحقيبة"}
	var cost := price(id)
	if cost < 0: return {"ok": false, "balance": wallet, "message": "وصلت للحد الأقصى"}
	if wallet < cost: return {"ok": false, "balance": wallet, "message": "اجمع عملات أكثر من اللعب"}
	if levels.has(id): levels[id] += 1
	else: stock[STOCK_KEYS[id]] += 1
	return {"ok": true, "balance": wallet - cost, "message": "تم الشراء! النعامة تقول شكرًا"}

func capacity() -> int:
	return BAG_CAPACITIES[levels.bag]

func stock_total() -> int:
	return int(stock.shield + stock.magnet + stock.boost)

func consume_tool(kind: String) -> bool:
	if not stock.has(kind) or stock[kind] <= 0: return false
	stock[kind] -= 1
	return true

func lose_round_tools() -> void:
	for kind in stock: stock[kind] = 0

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
	# Keep tools already purchased in older versions, even above the new bag limit.
	# Further purchases stay blocked until enough tools are used or the bag grows.
	for key in stock: stock[key] = _value(saved_stock, key, 5)

func _value(raw: Variant, key: String, maximum: int) -> int:
	if not raw is Dictionary: return 0
	var value: Variant = raw.get(key, 0)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT: return 0
	return clampi(int(value), 0, maximum)
