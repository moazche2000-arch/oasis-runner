extends RefCounted
const UNKNOWN = preload("res://assets/clothing-unknown.svg")

static func _rarity_badge(ui: Control, parent: Node, id: String, rect: Rect2, font_size: int = 17) -> Label:
	var rarity: Dictionary = ui.game.Wardrobe.rarity(id)
	var color := Color(rarity.color)
	var badge: Label = ui._label(parent, rarity.name, font_size, color)
	badge.name = "RarityBadge"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var style: StyleBoxFlat = ui._style(Color("183340").lerp(color, 0.10), 12, color.darkened(0.38))
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	style.content_margin_left = 6
	style.content_margin_right = 6
	badge.add_theme_stylebox_override("normal", style)
	ui._place(badge, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	return badge

static func _image(ui: Control, parent: Node, id: String, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = UNKNOWN if id.is_empty() else load("res://assets/clothes/icons/" + id + ".png")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	ui._place(image, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	return image

static func shop(ui: Control) -> void:
	var game: Node = ui.game
	ui._place(ui._label(ui.modal, "اكتشفت %s من %s" % [game.wardrobe.owned.size(), game.Wardrobe.CATALOG.size()], 20, ui.MINT), 34, 278, 275, 40)
	var original: Button = ui._button(ui.modal, "الريش الأصلي", Rect2(382, 282, 244, 48), Callable(game, "equip_clothing").bind(""))
	original.add_theme_font_size_override("font_size", 19)
	original.disabled = game.wardrobe.equipped.is_empty()
	var packs: int = game.wardrobe.packs
	ui._place(ui._label(ui.modal, "باكجاتك  %s" % packs, 22, ui.CREAM), 34, 338, 270, 56)
	var open: Button = ui._button(ui.modal, "افتح باكج", Rect2(382, 338, 244, 56), Callable(game, "open_clothing_pack"), packs > 0)
	open.name = "OpenClothingPack"
	open.disabled = packs <= 0
	var scroll := ScrollContainer.new()
	scroll.name = "ClothesCollection"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	ui.modal.add_child(scroll)
	ui._place(scroll, 32, 414, 596, 467)
	var grid := GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for item in game.Wardrobe.CATALOG:
		var unlocked: bool = game.wardrobe.owned.has(item.id)
		var card: Button = ui._button(grid, "", Rect2(0, 0, 184, 240), detail.bind(ui, item.id))
		card.custom_minimum_size = Vector2(184, 240)
		# Let the native ScrollContainer own swipes and cancel taps on drag.
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.disabled = not unlocked
		card.name = "Outfit_" + item.id
		_image(ui, card, item.id if unlocked else "", Rect2(5, 0, 174, 138))
		var title: Label = ui._label(card, item.name if unlocked else "لباس مجهول", 18, ui.CREAM if unlocked else ui.MUTED)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui._place(title, 5, 138, 174, 39)
		if unlocked: _rarity_badge(ui, card, item.id, Rect2(24, 181, 136, 27))
		var worn: bool = unlocked and game.wardrobe.equipped == item.id
		var state: Label = ui._label(card, "ترتديه الآن" if worn else ("عرض اللباس" if unlocked else "مقفل"), 14, ui.MINT if worn else ui.MUTED)
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ui._place(state, 4, 216, 176, 24)
	var hint: Label = ui._label(ui.modal, "اسحب لأعلى أو لأسفل لتصفّح الملابس", 20, ui.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui._place(hint, 34, 891, 592, 53)
	ui._button(ui.modal, "رجوع", Rect2(32, 954, 596, 72), Callable(ui, "close_shop"), true)

static func detail(ui: Control, id: String) -> void:
	if not ui.game.wardrobe.owned.has(id): return
	ui._clear_modal("clothing", 960)
	ui._modal_title("خزانة النعامة", ui.game.Wardrobe.info(id).name, "لباس للنعامة")
	_image(ui, ui.modal, id, Rect2(104, 206, 382, 382))
	_rarity_badge(ui, ui.modal, id, Rect2(164, 595, 262, 41), 22)
	var worn: bool = ui.game.wardrobe.equipped == id
	var equip: Button = ui._button(ui.modal, "ترتديه الآن" if worn else "ارتداء", Rect2(42, 663, 506, 80), Callable(ui.game, "equip_clothing").bind(id), true)
	equip.disabled = worn
	ui._button(ui.modal, "الملابس", Rect2(42, 764, 506, 80), func(): ui.show_shop(ui.shop_return, "clothes"))

static func reveal(ui: Control, result: Dictionary) -> void:
	ui._clear_modal("pack", 960)
	ui._modal_title("باكج الملابس", "لباس مكرر" if result["duplicate"] else "اكتشاف جديد!", result.name)
	_rarity_badge(ui, ui.modal, result.id, Rect2(164, 206, 262, 38), 22)
	var image := _image(ui, ui.modal, result.id, Rect2(122, 247, 346, 346))
	image.pivot_offset = image.size / 2.0
	image.scale = Vector2.ONE * 0.85
	ui.create_tween().tween_property(image, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var message: Label = ui._label(ui.modal, "عندك هذا اللباس مسبقًا." if result["duplicate"] else "انضم اللباس إلى خزانة النعامة!", 23, ui.MINT)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui._place(message, 30, 591, 530, 55)
	var equip: Button = ui._button(ui.modal, "ارتداء", Rect2(42, 663, 244, 80), Callable(ui.game, "equip_clothing").bind(result.id), true)
	equip.disabled = ui.game.wardrobe.equipped == result.id
	var more: int = ui.game.wardrobe.packs
	var next: Button = ui._button(ui.modal, "افتح التالي" if more > 0 else "الملابس", Rect2(304, 663, 244, 80), Callable(ui.game, "open_clothing_pack") if more > 0 else func(): ui.show_shop(ui.shop_return, "clothes"))
	next.name = "NextClothingPack"
	var remaining: Label = ui._label(ui.modal, "الباكجات المتبقية  %s" % more, 20, ui.MUTED)
	remaining.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui._place(remaining, 42, 765, 506, 44)
	ui._button(ui.modal, "رجوع", Rect2(42, 842, 506, 72), Callable(ui, "close_shop"))
