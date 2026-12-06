extends RefCounted
## Earned cosmetics only. Drop weights are internal and never sent to the UI.
const CATALOG := [
	{"id":"engineer", "name":"مهندسة الموقع", "tier":0, "style":"helmet", "coat":"e7b84e", "trim":"eee3bd"},
	{"id":"police", "name":"شرطة الريش", "tier":0, "style":"cap", "coat":"344e75", "trim":"eac66c"},
	{"id":"doctor", "name":"الدكتورة نعامة", "tier":0, "style":"medical", "coat":"e7ece0", "trim":"cb6964"},
	{"id":"chef", "name":"شيف البيض", "tier":0, "style":"chef", "coat":"eee4cd", "trim":"ad5d53"},
	{"id":"farmer", "name":"مزارعة الواحة", "tier":0, "style":"straw", "coat":"779472", "trim":"e8c985"},
	{"id":"firefighter", "name":"إطفائية الصحراء", "tier":0, "style":"helmet", "coat":"a35744", "trim":"f0c659"},
	{"id":"pilot", "name":"قائدة السحاب", "tier":0, "style":"goggles", "coat":"94704d", "trim":"e8d8b9"},
	{"id":"sailor", "name":"بحّارة الرمال", "tier":0, "style":"sailor", "coat":"668fa6", "trim":"eee9d2"},
	{"id":"detective", "name":"محققة البصمات", "tier":0, "style":"detective", "coat":"a78e6a", "trim":"665548"},
	{"id":"postman", "name":"بريد النعام", "tier":0, "style":"cap", "coat":"5e9baa", "trim":"ecd6a2"},
	{"id":"beekeeper", "name":"حارسة العسل", "tier":0, "style":"beekeeper", "coat":"d4b767", "trim":"e7e4ca"},
	{"id":"diver", "name":"غوّاصة الكثبان", "tier":0, "style":"diver", "coat":"447d88", "trim":"e7b76c"},
	{"id":"mechanic", "name":"ميكانيكية الصحن", "tier":0, "style":"cap", "coat":"647f8c", "trim":"dfa96c"},
	{"id":"graduate", "name":"دكتورة الزحلقة", "tier":0, "style":"graduate", "coat":"514c72", "trim":"d4b46a"},
	{"id":"artist", "name":"رسّامة الفوضى", "tier":0, "style":"beret", "coat":"aa737c", "trim":"dfc49b"},
	{"id":"gardener", "name":"خبيرة النخيل", "tier":0, "style":"flower", "coat":"71947b", "trim":"dba3a0"},
	{"id":"astronomer", "name":"راصدة النجوم", "tier":0, "style":"wizard", "coat":"596b91", "trim":"ecd18a"},
	{"id":"tea", "name":"مديرة الشاي", "tier":0, "style":"teapot", "coat":"91af9a", "trim":"eee1bb"},
	{"id":"cactus", "name":"صبّارة مستعجلة", "tier":0, "style":"cactus", "coat":"6f9b73", "trim":"e0cd92"},
	{"id":"courier", "name":"توصيل بسرعة نعامة", "tier":0, "style":"helmet", "coat":"c78850", "trim":"eee2c1"},
	{"id":"traffic", "name":"مخروط المرور", "tier":0, "style":"cone", "coat":"d29058", "trim":"eee8d5"},
	{"id":"banana", "name":"موزة على عجل", "tier":0, "style":"banana", "coat":"e6c65e", "trim":"866a48"},
	{"id":"watermelon", "name":"بطيخة هاربة", "tier":0, "style":"watermelon", "coat":"7da278", "trim":"d7837b"},
	{"id":"mushroom", "name":"فطر يمشي", "tier":0, "style":"mushroom", "coat":"bd7164", "trim":"eee1be"},
	{"id":"spider", "name":"سبيدرمان النعامة", "tier":1, "style":"spider", "coat":"b95c57", "trim":"4b7197"},
	{"id":"astronaut", "name":"رائدة المريخ", "tier":1, "style":"astronaut", "coat":"dfdfce", "trim":"deaa68"},
	{"id":"knight", "name":"فارسة البيضة", "tier":1, "style":"knight", "coat":"8eaaa9", "trim":"d6b77d"},
	{"id":"robot", "name":"نعامة آلية", "tier":1, "style":"robot", "coat":"859b9d", "trim":"99d5bf"},
	{"id":"ninja", "name":"نينجا الريش", "tier":1, "style":"ninja", "coat":"414e62", "trim":"a57e9a"},
	{"id":"pirate", "name":"قرصانة الواحة", "tier":1, "style":"pirate", "coat":"775b64", "trim":"d5b880"},
	{"id":"pharaoh", "name":"حارسة الأهرام", "tier":1, "style":"pharaoh", "coat":"bb9c57", "trim":"598c9d"},
	{"id":"dragon", "name":"تنين النعام", "tier":1, "style":"dragon", "coat":"668b80", "trim":"d3aa78"},
	{"id":"phoenix", "name":"عنقاء الغروب", "tier":2, "style":"phoenix", "coat":"c87c55", "trim":"f0d18c"},
	{"id":"cosmic", "name":"سلطانة المجرّة", "tier":2, "style":"cosmic", "coat":"646c9d", "trim":"b7dbd1"},
	{"id":"peacock", "name":"ملكة الطواويس", "tier":2, "style":"peacock", "coat":"4d8e87", "trim":"e1c679"},
]
var owned := {}
var equipped := ""
var packs := 0

const RARITIES := [
	{"name": "شائع", "color": "c4cfbd"},
	{"name": "نادر", "color": "83d5d0"},
	{"name": "أسطوري", "color": "edc576"},
]

static func rarity(id: String) -> Dictionary:
	var item := info(id)
	return {} if item.is_empty() else RARITIES[item.tier]

static func info(id: String) -> Dictionary:
	for item in CATALOG:
		if item.id == id: return item
	return {}

static func roll(rng: RandomNumberGenerator) -> String:
	var ticket := rng.randi_range(0, 99)
	var tier := 0 if ticket < 83 else (1 if ticket < 97 else 2)
	var candidates: Array[String] = []
	for item in CATALOG:
		if item.tier == tier: candidates.append(item.id)
	return candidates[rng.randi_range(0, candidates.size() - 1)]

func collect_pack() -> void:
	packs += 1

func open_pack(rng: RandomNumberGenerator) -> Dictionary:
	if packs <= 0: return {}
	var id := roll(rng)
	var duplicate := owned.has(id)
	packs -= 1
	owned[id] = true
	return {"id": id, "name": info(id).name, "duplicate": duplicate}

func equip(id: String) -> bool:
	if id != "" and not owned.has(id): return false
	equipped = id
	return true

func data() -> Dictionary:
	var ids: Array[String] = []
	for item in CATALOG:
		if owned.has(item.id): ids.append(item.id)
	return {"owned": ids, "equipped": equipped, "packs": packs}

func load_data(raw: Variant) -> void:
	owned.clear()
	equipped = ""
	packs = 0
	if not raw is Dictionary: return
	var saved: Variant = raw.get("owned", [])
	if saved is Array:
		for id in saved:
			if id is String and not info(id).is_empty(): owned[id] = true
	var count: Variant = raw.get("packs", 0)
	if typeof(count) in [TYPE_INT, TYPE_FLOAT]: packs = clampi(int(count), 0, 1000000)
	var worn: Variant = raw.get("equipped", "")
	if worn is String and owned.has(worn): equipped = worn
