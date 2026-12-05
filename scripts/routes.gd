extends RefCounted

const ALL := {
	"rich": {"name": "سوق الذهب", "perk": "عملات مضاعفة", "tint": "ffd297", "fog": "d4b28b", "decor": "market"},
	"calm": {"name": "بستان السكينة", "perk": "حواجز أقل", "tint": "bcd7a5", "fog": "b9b89a", "decor": "garden"},
	"magnetic": {"name": "أطلال الجذب", "perk": "جذب العملات تلقائيًا", "tint": "d2b5dc", "fog": "baa3ab", "decor": "market"},
	"guardian": {"name": "بوابة الحارس", "perk": "درع هدية عند الدخول", "tint": "e8c09a", "fog": "c2a58d", "decor": "garden"},
	"rewards": {"name": "قصر الجوائز", "perk": "مكافآت التحديات +٥٠٪", "tint": "e2c3ac", "fog": "c6ad97", "decor": "market"},
	"agile": {"name": "مرتفعات الريش", "perk": "قفز أعلى وانزلاق أطول", "tint": "c4d3bd", "fog": "b7b6a0", "decor": "garden"},
}

static func info(id: String) -> Dictionary:
	return ALL.get(id, {"name": "الواحة", "perk": "", "tint": "ffffff", "fog": "c6b1a0", "decor": ""})
