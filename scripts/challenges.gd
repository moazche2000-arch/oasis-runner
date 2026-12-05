extends RefCounted
## One persistent challenge at a time; only actions after activation count.
const KINDS := ["coins", "distance", "avoided", "jumps", "slides"]
const BASE_TARGETS := [8, 120, 4, 2, 2]
var completed := 0
var progress := 0.0

func kind() -> String:
	return KINDS[completed % KINDS.size()]

func target() -> int:
	return mini(10000, ceili(BASE_TARGETS[completed % KINDS.size()] * (1.0 + completed * 0.18)))

func reward() -> int:
	return 20 + mini(completed, 10000) * 10

func description() -> String:
	var verbs := {"coins": "اجمع %s عملة", "distance": "اركض %s متر", "avoided": "تجاوز %s عقبات", "jumps": "تجاوز %s حواجز بالقفز", "slides": "تجاوز %s بوابات بالانزلاق"}
	return "التحدي %s: " % (completed + 1) + (verbs[kind()] % target()) + " · المكافأة %s" % reward()

func advance(event: String, amount: float = 1.0) -> int:
	if event != kind() or amount <= 0: return 0
	progress = minf(target(), progress + amount)
	if progress < target(): return 0
	var earned := reward()
	completed += 1
	progress = 0.0
	return earned

func data() -> Dictionary:
	return {"completed": completed, "progress": progress}

func load_data(raw: Variant) -> void:
	if not raw is Dictionary: return
	var count: Variant = raw.get("completed", 0)
	var value: Variant = raw.get("progress", 0)
	completed = clampi(int(count), 0, 10000) if count is float or count is int else 0
	progress = clampf(float(value), 0, target() - 0.001) if value is float or value is int else 0.0
