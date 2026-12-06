extends Control

signal start_requested
signal resume_requested
signal home_requested
signal pause_requested
signal audio_changed
signal fullscreen_requested

const WardrobeUI = preload("res://scripts/wardrobe_ui.gd")
const INK := Color("142632")
const CREAM := Color("f6e9d0")
const MINT := Color("79dfcc")
const ORANGE := Color("f4a16c")
const MUTED := Color("9dafb5")
const TOOL_ICONS := {"shield": preload("res://assets/shield.svg"), "magnet": preload("res://assets/magnet.svg"), "boost": preload("res://assets/boost.svg")}
const TOOL_NAMES := {"shield": "درع", "magnet": "مغناطيس", "boost": "اندفاع"}
var game: Node
var menu: Control
var hud: Control
var overlay: Control
var modal: Panel
var toast_label: Label
var countdown_label: Label
var distance_label: Label
var coins_label: Label
var round_coins_label: Label
var speed_label: Label
var stage_label: Label
var fork_label: Label
var fork_buttons := {}
var power_label: Label
var inventory: Control
var inventory_title: Label
var tool_buttons := {}
var inventory_state: Array = []
var mission_label: Label
var progress: ProgressBar
var best_label: Label
var bank_label: Label
var challenge_preview: Label
var sound_button: Button
var stage_mark: Label
var toast_time := 0.0
var last_overlay := ""
var portrait_hint: Label
var menu_shader: ColorRect
var shop_return := "results"
var shop_tab := "upgrades"
var shop_feedback := ""
var mobile_ui := OS.has_feature("mobile") or "--mobile-preview" in OS.get_cmdline_user_args()
var resume_countdown_visible := false

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		var factor := get_viewport_rect().size / Vector2(screen)
		if safe.size.x > 0 and screen.x > 0:
			offset_left = safe.position.x * factor.x
			offset_right = -(screen.x - safe.end.x) * factor.x
			offset_top = safe.position.y * factor.y
			offset_bottom = -(screen.y - safe.end.y) * factor.y
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme_new := Theme.new()
	theme_new.default_font = load("res://assets/Arabic.ttf")
	theme_new.default_font_size = 19
	theme = theme_new
	_build_menu()
	_build_hud()
	fork_label = _label(hud, "", 22, CREAM)
	fork_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fork_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fork_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fork_label.add_theme_stylebox_override("normal", _style(Color(0.04, 0.13, 0.17, 0.94), 16, MINT))
	fork_label.hide()
	_build_overlay()
	toast_label = _label(self, "", 23, CREAM)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_stylebox_override("normal", _style(Color("1b3844"), 12, Color("648d8c")))
	toast_label.visible = false
	countdown_label = _label(self, "", 100, CREAM, true)
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_label.mouse_filter = MOUSE_FILTER_IGNORE
	portrait_hint = _label(self, "", 18, CREAM)
	portrait_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_hint.visible = false
	resized.connect(_layout)
	_layout()
	show_menu()

func _label(parent: Node, text: String, font_size: int, color: Color = CREAM, latin: bool = false) -> Label:
	var l := Label.new()
	l.text = ar(text)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if latin:
		l.text_direction = Control.TEXT_DIRECTION_LTR
	l.add_theme_font_override("font", preload("res://assets/Arabic.ttf"))
	if font_size >= 40:
		var bold := FontVariation.new()
		bold.base_font = preload("res://assets/Arabic.ttf")
		bold.variation_embolden = 0.4
		l.add_theme_font_override("font", bold)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func ar(value: Variant) -> String:
	var result := str(value)
	for i in 10: result = result.replace(str(i), "٠١٢٣٤٥٦٧٨٩"[i])
	return result

func _style(color: Color, radius: int = 14, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	if border.a > 0:
		s.set_border_width_all(1)
		s.border_color = border
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

func _button(parent: Node, text: String, rect: Rect2, callback: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.layout_direction = Control.LAYOUT_DIRECTION_LTR
	parent.add_child(b)
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 25 if mobile_ui else 21)
	b.add_theme_color_override("font_color", INK if primary else CREAM)
	b.add_theme_color_override("font_hover_color", INK if primary else MINT)
	b.add_theme_color_override("font_pressed_color", INK if primary else MINT)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("disabled", _style(Color("293d48"), 12, Color("40545c")))
	b.add_theme_stylebox_override("normal", _style(ORANGE if primary else Color("203744"), 12, Color.TRANSPARENT if primary else Color("45606b")))
	b.add_theme_stylebox_override("hover", _style(Color("ffc68c") if primary else Color("2d4b57"), 12, MINT))
	b.add_theme_stylebox_override("pressed", _style(Color("da875d") if primary else Color("142b37"), 12, MINT))
	b.pressed.connect(func():
		if game and game.audio: game.audio.play("click")
		callback.call())
	return b

func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)

func _build_menu() -> void:
	menu = Control.new()
	menu.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(menu)
	menu_shader = ColorRect.new()
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform bool vertical = false; void fragment(){float a=vertical ? max(1.0-smoothstep(0.21,0.55,UV.y),smoothstep(0.58,0.88,UV.y)) : 1.0-smoothstep(0.22,0.77,UV.x); COLOR=vec4(0.035,0.075,0.105,a*0.96); }"
	var material := ShaderMaterial.new()
	material.shader = shader
	menu_shader.material = material
	menu_shader.mouse_filter = MOUSE_FILTER_IGNORE
	menu.add_child(menu_shader)
	var logo := _label(menu, "و", 31, ORANGE)
	logo.name = "Logo"
	_place(logo, 58, 36, 90, 42)
	var brand := _label(menu, "عدّاء الواحة", 20, CREAM)
	brand.name = "Brand"
	_place(brand, 150, 35, 240, 44)
	var overline := _label(menu, "مغامرة النعامة المجنونة", 18, MINT)
	overline.name = "Overline"
	_place(overline, 64, 188, 460, 28)
	var title1 := _label(menu, "عدّاء", 78, CREAM)
	title1.name = "Title1"
	_place(title1, 54, 215, 490, 134)
	var title2 := _label(menu, "الواحة", 82, ORANGE)
	title2.name = "Title2"
	_place(title2, 54, 327, 510, 134)
	var subtitle := _label(menu, "ركوب غريب. سباق أغرب.", 30, CREAM)
	subtitle.name = "Subtitle"
	_place(subtitle, 62, 482, 475, 58)
	var description := _label(menu, "اهرب فوق المدينة، تجاوز العقبات، واجمع العملات.\nكل متر أسرع. وكل محاولة أبعد.", 20, MUTED)
	description.name = "Description"
	_place(description, 64, 546, 465, 82)
	_button(menu, "ابدأ الركض", Rect2(64, 651, 310, 65), func(): start_requested.emit(), true).name = "Start"
	_button(menu, "طريقة اللعب", Rect2(386, 651, 151, 65), show_help).name = "Help"
	_button(menu, "متجر النعامة", Rect2(64, 790, 473, 50), func(): show_shop("menu")).name = "Shop"
	best_label = _label(menu, "", 17, MUTED)
	_place(best_label, 65, 737, 230, 40)
	bank_label = _label(menu, "", 17, MUTED)
	_place(bank_label, 307, 737, 250, 40)
	challenge_preview = _label(menu, "", 19, MINT)
	challenge_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	challenge_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	challenge_preview.add_theme_stylebox_override("normal", _style(Color(0.05, 0.12, 0.16, 0.88), 12))
	_place(challenge_preview, 64, 550, 473, 76)
	stage_mark = _label(menu, "حي النخيل\nالواحة · ممر الغروب", 19, CREAM)
	stage_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var strip := _label(menu, "اسحب بإصبعك يمينًا ويسارًا لتغيير المسار", 16, MUTED)
	strip.name = "ControlsStrip"
	if mobile_ui:
		strip.text = "اسحب للتنقّل   ·   فوق للقفز   ·   تحت للانزلاق"
		strip.add_theme_font_size_override("font_size", 20)
	sound_button = _button(menu, "الصوت: يعمل", Rect2(0, 0, 156, 44), func(): audio_changed.emit())
	sound_button.add_theme_font_size_override("font_size", 16)
	var fullscreen := _button(menu, "⛶", Rect2(0, 0, 48, 44), func(): fullscreen_requested.emit())
	fullscreen.name = "Fullscreen"
	fullscreen.visible = not mobile_ui

func _build_hud() -> void:
	hud = Control.new()
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(hud)
	var shade := ColorRect.new()
	shade.layout_direction = Control.LAYOUT_DIRECTION_LTR
	shade.color = Color(0.035, 0.07, 0.10, 0.80)
	shade.size = Vector2(1440, 120)
	shade.name = "TopShade"
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(shade)
	var brand := _label(hud, "الواحة", 22, ORANGE)
	brand.name = "Brand"
	_place(brand, 34, 29, 100, 60)
	distance_label = _label(hud, "0", 42, CREAM, true)
	_place(distance_label, 145, 13, 200, 62)
	var dist_title := _label(hud, "المسافة / متر", 14, MUTED)
	dist_title.name = "DistanceTitle"
	_place(dist_title, 149, 73, 200, 34)
	stage_label = _label(hud, "", 19, MINT)
	stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coins_label = _label(hud, "●  0", 30, Color("ffcf7a"), true)
	coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	round_coins_label = _label(hud, "", 16, MUTED)
	round_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button(hud, "Ⅱ", Rect2(0, 0, 58, 52), func(): pause_requested.emit()).name = "Pause"
	var speed_panel := Panel.new()
	speed_panel.name = "SpeedPanel"
	speed_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.12, 0.16, 0.9), 13, Color("456170")))
	speed_panel.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(speed_panel)
	var speed_title := _label(speed_panel, "السرعة  /  كم·س", 13, MUTED)
	_place(speed_title, 18, 9, 190, 27)
	speed_label = _label(speed_panel, "61", 30, CREAM, true)
	_place(speed_label, 18, 33, 160, 40)
	var dash := _label(speed_panel, "▰ ▰ ▰ ▱ ▱", 16, ORANGE, true)
	_place(dash, 92, 42, 130, 28)
	power_label = _label(hud, "", 19, MINT)
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_label.add_theme_stylebox_override("normal", _style(Color(0.05, 0.12, 0.16, 0.78), 12))
	var mission_panel := Panel.new()
	mission_panel.name = "MissionPanel"
	mission_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.12, 0.16, 0.9), 13, Color("456170")))
	mission_panel.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(mission_panel)
	mission_label = _label(mission_panel, "", 17, CREAM)
	_place(mission_label, 18, 8, 250, 40)
	progress = ProgressBar.new()
	progress.mouse_filter = MOUSE_FILTER_IGNORE
	progress.layout_direction = Control.LAYOUT_DIRECTION_LTR
	progress.show_percentage = false
	progress.add_theme_stylebox_override("background", _style(Color("354b54"), 4))
	progress.add_theme_stylebox_override("fill", _style(MINT, 4))
	_place(progress, 18, 57, 238, 5)
	mission_panel.add_child(progress)
	inventory = Control.new()
	inventory.mouse_filter = MOUSE_FILTER_IGNORE
	hud.add_child(inventory)
	inventory_title = _label(inventory, "", 16, CREAM)
	inventory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_title.add_theme_stylebox_override("normal", _style(Color(0.05, 0.12, 0.16, 0.9), 10))
	for kind in TOOL_ICONS:
		var button := _button(inventory, "", Rect2(12, 66, 84, 84), Callable(game, "use_inventory_tool").bind(kind))
		button.name = "Use_" + kind
		button.tooltip_text = "استخدم " + TOOL_NAMES[kind]
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = TOOL_ICONS[kind]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(icon)
		_place(icon, 17, 6, 50, 50)
		var count := _label(button, "", 19, INK)
		count.name = "Count"
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var badge_style := _style(ORANGE, 12)
		badge_style.content_margin_left = 0
		badge_style.content_margin_right = 0
		badge_style.content_margin_top = 0
		badge_style.content_margin_bottom = 0
		count.add_theme_stylebox_override("normal", badge_style)
		_place(count, 59, -4, 28, 27)
		var title := _label(button, TOOL_NAMES[kind], 14, CREAM)
		title.name = "Title"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(title, 2, 58, 80, 23)
		tool_buttons[kind] = button
	_refresh_inventory()

func _refresh_inventory() -> void:
	var state := [size, game.shop.stock.shield, game.shop.stock.magnet, game.shop.stock.boost, game.shop.capacity(), game.mode, game.powers.shield > 0, game.powers.magnet > 0, game.powers.boost > 0]
	if state == inventory_state: return
	inventory_state = state
	var kinds: Array[String] = []
	for kind in tool_buttons:
		var button: Button = tool_buttons[kind]
		var count: int = game.shop.stock[kind]
		button.visible = count > 0
		button.disabled = game.mode != game.Mode.RUNNING or game.powers[kind] > 0
		button.get_node("Count").text = ar(count)
		button.get_node("Title").text = "يعمل الآن" if game.powers[kind] > 0 else TOOL_NAMES[kind]
		if count > 0: kinds.append(kind)
	inventory.visible = not kinds.is_empty()
	inventory_title.text = ar("الحقيبة\n%s من %s" % [game.shop.stock_total(), game.shop.capacity()])
	_place(inventory, size.x - 128, maxf(216, size.y * 0.31), 108, 342)
	_place(inventory_title, 0, 0, 108, 58)
	for i in kinds.size():
		_place(tool_buttons[kinds[i]], 12, 66 + i * 96, 84, 84)

func is_hud_button_at(point: Vector2) -> bool:
	if hud.get_node("Pause").get_global_rect().has_point(point): return true
	for button in tool_buttons.values():
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point): return true
	return false

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.z_index = 10
	add_child(overlay)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.02, 0.05, 0.075, 0.70)
	overlay.add_child(dim)
	modal = Panel.new()
	modal.add_theme_stylebox_override("panel", _style(Color("142b38"), 22, Color("55747a")))
	overlay.add_child(modal)
	overlay.hide()

func _clear_modal(kind: String, height: float = 610) -> void:
	if toast_label:
		toast_time = 0
		toast_label.hide()
	for c in modal.get_children():
		modal.remove_child(c)
		c.queue_free()
	last_overlay = kind
	modal.size = Vector2(590, height)
	overlay.show()
	_layout()

func _modal_title(eyebrow: String, title: String, arabic: String) -> void:
	var e := _label(modal, eyebrow, 16, MINT)
	_place(e, 42, 26, 510, 30)
	var t := _label(modal, title, 40, CREAM)
	_place(t, 37, 63, 515, 74)
	var a := _label(modal, arabic, 22, MUTED)
	a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(a, 42, 141, 505, 63)

func show_menu() -> void:
	clear_countdown()
	last_overlay = ""
	menu.show()
	hud.hide()
	overlay.hide()
	countdown_label.text = ""
	toast_label.hide()
	if game:
		best_label.text = ar("أفضل مسافة   %s م" % game.best_distance)
		bank_label.text = ar("عملاتك   %s  ●" % game.bank)
		challenge_preview.text = ar(game.challenges.description())
		refresh_audio()

func show_game() -> void:
	clear_countdown()
	last_overlay = ""
	menu.hide()
	hud.show()
	overlay.hide()

func show_pause() -> void:
	clear_countdown()
	_clear_modal("pause", 620 if mobile_ui else 545)
	_modal_title("خذ نفسًا", "استراحة", "الواحة تنتظرك.")
	_button(modal, "كمّل الركض", Rect2(42, 218, 506, 80 if mobile_ui else 63), func(): resume_requested.emit(), true)
	_button(modal, "المؤثرات الصوتية", Rect2(42, 316 if mobile_ui else 295, 506, 80 if mobile_ui else 58), show_settings)
	_button(modal, "القائمة الرئيسية", Rect2(42, 414 if mobile_ui else 368, 506, 80 if mobile_ui else 58), func(): home_requested.emit())
	var hint := _label(modal, "اضغط متابعة وقت ما تكون جاهز", 15, MUTED)
	if mobile_ui: hint.text = "خذ وقتك، واضغط متابعة وقت ما تكون جاهز"
	_place(hint, 42, 533 if mobile_ui else 460, 510, 42)

func clear_countdown() -> void:
	resume_countdown_visible = false
	countdown_label.text = ""
	countdown_label.add_theme_font_size_override("font_size", 100)
	countdown_label.add_theme_color_override("font_color", CREAM)
	countdown_label.remove_theme_color_override("font_outline_color")
	countdown_label.remove_theme_constant_override("outline_size")
	_layout()

func show_resume_countdown() -> void:
	show_game()
	resume_countdown_visible = true
	countdown_label.text = ar(3)
	countdown_label.add_theme_font_size_override("font_size", 72)
	countdown_label.add_theme_color_override("font_color", ORANGE)
	countdown_label.add_theme_color_override("font_outline_color", INK)
	countdown_label.add_theme_constant_override("outline_size", 7)
	toast_label.hide()
	fork_label.hide()
	_layout()

func show_fork_choice() -> void:
	_clear_modal("fork", 850)
	modal.size.x = 660
	_layout()
	fork_label.hide()
	fork_buttons.clear()
	_modal_title("الجولة متوقفة", "مفترق الطرق", "اختَر أحد الطريقين لتكمل المغامرة.")
	var details := {
		"rich": "ضاعف قيمة كل عملة تجمعها، مع خطوط عملات أطول.",
		"calm": "عقبات ومجموعات مغلقة أقل، ومسافات أوسع بين الحواجز.",
		"magnetic": "تنجذب العملات القريبة إليك تلقائيًا دون استخدام أداة.",
		"guardian": "درع يحمي من صدمة واحدة عند الدخول، وينتهي بانتهاء مدته.",
		"rewards": "احصل على عملات أكثر عند إكمال كل تحدٍّ في هذا الطريق.",
		"agile": "قفزات أعلى وانزلاقات أطول طوال هذا الطريق.",
	}
	for i in 2:
		var key := "right" if i == 0 else "left"
		var side := 1 if i == 0 else -1
		var id: String = game.fork_options[key]
		var info: Dictionary = game.Routes.info(id)
		var button := _button(modal, "", Rect2(32, 218 + i * 255, 596, 235), Callable(game, "_choose_route").bind(side))
		button.name = "ForkRight" if side > 0 else "ForkLeft"
		button.add_theme_stylebox_override("normal", _style(Color("203b47"), 16, Color(info.tint)))
		fork_buttons[key] = button
		_place(_label(button, "الطريق الأيمن" if side > 0 else "الطريق الأيسر", 18, MUTED), 20, 12, 550, 32)
		_place(_label(button, info.name, 29, Color(info.tint)), 20, 46, 550, 46)
		_place(_label(button, info.perk, 23, CREAM), 20, 95, 550, 38)
		var description := _label(button, details[id], 19, MUTED)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_place(description, 20, 139, 550, 55)
		_place(_label(button, "اسلك هذا الطريق", 20, MINT), 20, 197, 550, 32)
	var hint := _label(modal, "الوقت والأدوات متوقفة حتى تختار طريقك", 20, MINT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(hint, 32, 758, 596, 55)

func show_settings() -> void:
	_clear_modal("settings", 430 if mobile_ui else 480)
	_modal_title("على مزاجك", "إعدادات الصوت", "المؤثرات الصوتية فقط")
	var effects_check := CheckButton.new()
	modal.add_child(effects_check)
	effects_check.text = "المؤثرات الصوتية"
	effects_check.add_theme_font_size_override("font_size", 26)
	effects_check.button_pressed = game.audio.effects_enabled and not game.audio.muted
	_place(effects_check, 48, 215, 495, 60)
	effects_check.toggled.connect(func(value):
		game.audio.effects_enabled = value
		game.audio.muted = not value
		game.audio.apply()
		refresh_audio()
		game.save_data())
	if not mobile_ui:
		_button(modal, "ملء الشاشة   ⛶", Rect2(42, 315, 506, 57), func(): fullscreen_requested.emit())
	_button(modal, "رجوع", Rect2(42, 326 if mobile_ui else 389, 506, 80 if mobile_ui else 57), show_pause, true)

func show_help() -> void:
	_clear_modal("help", 780 if mobile_ui else 690)
	_modal_title("جولتك الأولى", "طريقة اللعب", "المس الشاشة، واسحب إصبعك للاتجاه المطلوب.")
	var rows := [
		["يمينًا ويسارًا", "تغيير المسار"],
		["اسحب للأعلى", "النعامة تنط فوق الحاجز"],
		["اسحب للأسفل", "زحلقة الصحن المجنونة"],
		["أدوات تساعدك", "درع · مغناطيس · اندفاع"],
	]
	for i in rows.size():
		var k := _label(modal, rows[i][0], 23 if mobile_ui else 18, MINT)
		_place(k, 43, 212 + i * 67, 215, 38)
		var desc := _label(modal, rows[i][1], 23 if mobile_ui else 17, CREAM)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(desc, 245, 210 + i * 67, 300, 43)
	var hint := _label(modal, "اسحب للتنقّل، فوق للقفز وتحت للانزلاق.\nقد تُسد المسارات الثلاثة؛ اقفز أو انزلق.
عند المفترق: اقرأ المزايا، ثم اسحب لاختيار طريقك.", 16, MUTED)
	if mobile_ui:
		hint.add_theme_font_size_override("font_size", 21)
	_place(hint, 43, 487, 506, 100)
	if mobile_ui:
		var version := _label(modal, "عند الموت تفقد أدوات الحقيبة حتى لو لم تستخدمها", 16, ORANGE)
		_place(version, 43, 592, 506, 35)
	_button(modal, "جاهز، يلا!", Rect2(42, 655 if mobile_ui else 593, 506, 80 if mobile_ui else 61), func():
		overlay.hide()
		start_requested.emit(), true)
	_button(modal, "×", Rect2(488 if mobile_ui else 510, 24, 60 if mobile_ui else 42, 60 if mobile_ui else 42), func(): overlay.hide())

func show_results(distance: int, coins: int, near_misses: int, new_best: bool) -> void:
	_clear_modal("results", 960 if game.wardrobe.packs > 0 else 860)
	_modal_title("أفضل مسافة لك" if new_best else "النعامة تحتاج استراحة", "رقم مجنون!" if new_best else "النعامة طاحت!", "عملاتك وصلت. طوّر النعامة قبل الجولة الجاية.")
	var score := _label(modal, "%s" % distance, 80, ORANGE, true)
	_place(score, 42, 204, 360, 104)
	var unit := _label(modal, "متر", 24, MUTED)
	_place(unit, 422, 252, 120, 52)
	var stats := _label(modal, "●  %s عملة       /       %s عقبة تجاوزتها" % [coins, near_misses], 19, CREAM)
	if mobile_ui: stats.add_theme_font_size_override("font_size", 23)
	_place(stats, 43, 329, 506, 49)
	var best := _label(modal, "أفضل مسافة   %s م       ·       رصيد العملات   %s" % [game.best_distance, game.bank], 17, MUTED)
	best.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(best, 43, 388, 506, 45)
	var pack_offset := 98 if game.wardrobe.packs > 0 else 0
	if game.wardrobe.packs > 0:
		_button(modal, ar("افتح باكجات الملابس  ·  %s" % game.wardrobe.packs), Rect2(42, 463, 506, 80), func():
			shop_return = "results"
			game.open_clothing_pack(), true).name = "ResultsClothingPacks"
	_button(modal, "محاولة جديدة", Rect2(42, 470 + pack_offset, 506, 80 if mobile_ui else 64), func(): start_requested.emit(), true)
	_button(modal, "متجر النعامة", Rect2(42, 568 + pack_offset, 506, 80), func(): show_shop("results"))
	_button(modal, "القائمة الرئيسية", Rect2(42, 666 + pack_offset, 506, 72), func(): home_requested.emit())
	var hint := _label(modal, "فقدت أدوات الجولة؛ تطويراتك الدائمة محفوظة", 18, ORANGE)
	_place(hint, 43, 771 + pack_offset, 506, 35)

func show_shop(return_to: String = "results", tab: String = "upgrades") -> void:
	shop_return = return_to
	shop_tab = tab
	_clear_modal("shop", 1050)
	modal.size.x = 660
	_layout()
	_modal_title("اكتشافات الطريق" if tab == "clothes" else "مشتريات بعملات اللعب", "حظيرة النعامة", "")
	var balance := _label(modal, "ملابس للنعامة" if tab == "clothes" else ar("رصيدك  %s عملة" % game.bank), 25, ORANGE)
	_place(balance, 42, 152, 576, 50)
	var permanent := _button(modal, "تطويرات دائمة", Rect2(32, 213, 190, 58), func(): show_shop(shop_return, "upgrades"), tab == "upgrades")
	permanent.add_theme_font_size_override("font_size", 20)
	var tools := _button(modal, "أدوات الجولة", Rect2(236, 213, 190, 58), func(): show_shop(shop_return, "tools"), tab == "tools")
	tools.add_theme_font_size_override("font_size", 20)
	var clothes := _button(modal, "الملابس", Rect2(440, 213, 188, 58), func(): show_shop(shop_return, "clothes"), tab == "clothes")
	clothes.name = "ClothesTab"
	clothes.add_theme_font_size_override("font_size", 20)
	if tab == "clothes":
		WardrobeUI.shop(self)
		return
	var items: Array = game.shop.catalog(tab)
	var card_parent: Node = modal
	if tab == "upgrades":
		var scroll := ScrollContainer.new()
		scroll.name = "PermanentUpgrades"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.scroll_deadzone = 12
		modal.add_child(scroll)
		_place(scroll, 32, 287, 596, 588)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 12)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		card_parent = list
	for i in items.size():
		var item: Dictionary = items[i]
		var card := Panel.new()
		card.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", _style(Color("203b47"), 13, Color("47636b")))
		card.name = "Upgrade_" + item.id
		card_parent.add_child(card)
		if tab == "upgrades": card.custom_minimum_size = Vector2(576, 137)
		else: _place(card, 32, 287 + i * 149, 596, 137)
		var title := _label(card, item.name, 25, Color(item.color))
		_place(title, 18, 5, 385, 48)
		var description := _label(card, item.description, 18, CREAM)
		if item.id == "start_speed":
			var current := roundi(game.shop.start_speed() * 3.6)
			var next := roundi(game.shop.next_start_speed() * 3.6)
			description.text = ar("البداية %s، التالية %s كم/س" % [current, next] if current != next else "سرعة البداية %s كم/س · مكتمل" % current)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_place(description, 18, 52, 390, 41)
		var state: String
		if tab == "upgrades":
			state = "المستوى %s من %s · كل ترقية أغلى" % [game.shop.levels[item.id], game.shop.max_level(item.id)]
		else:
			state = "معك %s · مخزون الحقيبة %s من %s" % [game.shop.stock[game.shop.STOCK_KEYS[item.id]], game.shop.stock_total(), game.shop.capacity()]
		var level := _label(card, ar(state), 16, MUTED)
		_place(level, 18, 99, 385, 32)
		var price: int = game.shop.price(item.id)
		var text := ar("%s عملة" % price) if price >= 0 else ("مكتمل" if tab == "upgrades" else "ممتلئ")
		if tab == "upgrades" and price >= 0:
			text = ("شراء" if game.shop.levels[item.id] == 0 else "ترقية") + "\n" + text
		var buy := _button(card, text, Rect2(421, 36, 155, 65), Callable(game, "buy_shop_item").bind(item.id), price >= 0 and game.bank >= price)
		buy.add_theme_font_size_override("font_size", 18 if tab == "upgrades" else 22)
		buy.disabled = price < 0 or game.bank < price
	if tab == "tools":
		var bag := Panel.new()
		bag.mouse_filter = MOUSE_FILTER_IGNORE
		bag.add_theme_stylebox_override("panel", _style(Color("31434a"), 13, ORANGE))
		modal.add_child(bag)
		_place(bag, 32, 734, 596, 137)
		_place(_label(bag, "حقيبة النعامة", 25, ORANGE), 18, 5, 385, 48)
		var capacity: int = game.shop.capacity()
		var bag_level: int = game.shop.levels.bag
		var next_capacity: int = game.shop.BAG_CAPACITIES[mini(3, bag_level + 1)]
		var description := "تتّسع لخمس أدوات · اكتمل التطوير" if bag_level == 3 else "وسّع التخزين من %s إلى %s أدوات" % [capacity, next_capacity]
		_place(_label(bag, description, 18, CREAM), 18, 52, 390, 41)
		_place(_label(bag, "المستوى %s من ٣ · المخزون %s من %s" % [bag_level, game.shop.stock_total(), capacity], 16, MUTED), 18, 99, 385, 32)
		var cost: int = game.shop.price("bag")
		var buy := _button(bag, ar("%s عملة" % cost) if cost >= 0 else "مكتملة", Rect2(421, 36, 155, 65), Callable(game, "buy_shop_item").bind("bag"), cost >= 0 and game.bank >= cost)
		buy.add_theme_font_size_override("font_size", 22)
		buy.disabled = cost < 0 or game.bank < cost
	var message := shop_feedback if not shop_feedback.is_empty() else ("اشترِ أداة ثم اضغط أيقونتها أثناء الركض" if tab == "tools" else "التطوير يبقى مع النعامة في كل الجولات")
	var feedback := _label(modal, message, 20, MINT)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(feedback, 34, 876 if tab == "tools" else 888, 592, 29 if tab == "tools" else 50)
	if tab == "tools":
		var warning := _label(modal, "تنبيه: عند الموت تفقد كل أدوات الحقيبة، حتى لو لم تستخدمها", 18, ORANGE)
		warning.name = "ToolsDeathWarning"
		warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_place(warning, 34, 908, 592, 40)
	_button(modal, "رجوع", Rect2(32, 954, 596, 72), close_shop, true)

func show_pack_reveal(result: Dictionary) -> void:
	WardrobeUI.reveal(self, result)

func close_shop() -> void:
	shop_feedback = ""
	if shop_return == "menu": show_menu()
	else: show_results(int(game.distance), game.coins, game.avoided, game.new_record)

func refresh_audio() -> void:
	sound_button.text = "المؤثرات: صامتة" if game.audio.muted or not game.audio.effects_enabled else "المؤثرات: تعمل"

func update_hud(distance: float, coins: int, speed: float, stage: int, powers: Dictionary, mission: String, fraction: float) -> void:
	_refresh_inventory()
	distance_label.text = ar(int(distance))
	coins_label.text = ar("●  %s" % game.wallet_total())
	round_coins_label.text = ar("الجولة: %s" % coins)
	speed_label.text = ar(int(speed * 3.6))
	var names := ["البداية", "إيقاع المدينة", "خط سريع", "فوق الحدود", "بلا حدود"]
	var area: String = game.Routes.info(game.route).name if game.route != "normal" else names[mini(stage - 1, 4)]
	stage_label.text = ar("المرحلة %s  ·  %s" % [stage, area])
	fork_label.text = ar(game.fork_status())
	fork_label.visible = game.fork_active
	if game.fork_active: toast_label.hide()
	var active: Array[String] = []
	for k in ["shield", "magnet", "boost"]:
		if powers[k] > 0:
			active.append("%s  %sث" % [{"shield": "+ درع", "magnet": "∩ مغناطيس", "boost": "ϟ اندفاع"}[k], ceili(powers[k])])
	power_label.text = ar("     ·     ".join(active))
	power_label.visible = not active.is_empty()
	mission_label.text = ar("◇ " + mission)
	progress.value = fraction * 100

func toast(value: String, duration: float = 2.5) -> void:
	toast_time = duration
	toast_label.text = ar(value)
	toast_label.show()

func _process(delta: float) -> void:
	if toast_time > 0:
		toast_time -= delta
		toast_label.modulate.a = minf(1, toast_time * 3)
		if toast_time <= 0: toast_label.hide()
	if game and hud.visible and not mobile_ui:
		queue_redraw()

func _draw() -> void:
	if mobile_ui or not game or not hud or not hud.visible or game.mode != game.Mode.RUNNING: return
	var intensity: float = clampf((game.speed - 24) / 22.0, 0, 0.6)
	if intensity <= 0: return
	var center := size * Vector2(0.5, 0.43)
	var rays := 6 if mobile_ui else 20
	for i in rays:
		var a := i * TAU / rays + 0.09
		var direction := Vector2(cos(a), sin(a))
		var t: float = fmod(game.elapsed * 0.8 + i * 0.137, 1.0)
		var from := center + direction * size.length() * (0.32 + t * 0.23)
		var to := from + direction * (22 + t * 65)
		draw_line(from, to, Color(0.87, 0.98, 0.89, intensity * t * 0.4), 1.6, true)

func _layout() -> void:
	if not menu: return
	menu.size = size
	menu_shader.size = size
	var strip := menu.get_node("ControlsStrip") as Control
	_place(strip, 64, size.y - 61, 760, 36)
	_place(stage_mark, size.x - 390, size.y - 112, 335, 70)
	_place(sound_button, size.x - 280, 35, 170, 44)
	_place(menu.get_node("Fullscreen"), size.x - 98, 35, 48, 44)
	if hud:
		_refresh_inventory()
		hud.size = size
		hud.get_node("TopShade").size.x = size.x
		_place(stage_label, size.x / 2 - 190, 33, 380, 52)
		_place(coins_label, size.x - 315, 27, 180, 57)
		_place(round_coins_label, size.x - 315, 80, 180, 28)
		_place(hud.get_node("Pause"), size.x - 93, 30, 58, 52)
		_place(hud.get_node("SpeedPanel"), 34, size.y - 117, 230, 83)
		_place(hud.get_node("MissionPanel"), size.x - 308, size.y - 117, 274, 83)
		_place(power_label, size.x / 2 - 260, size.y - 106, 520, 57)
	if overlay:
		overlay.size = size
		overlay.get_node("Dim").size = size
		modal.position = (size - modal.size) / 2
	if toast_label:
		_place(toast_label, size.x / 2 - 320, 145, 640, 62)
	if countdown_label:
		_place(countdown_label, size.x / 2 - 200, size.y * 0.36, 400, 170)
	if portrait_hint:
		portrait_hint.visible = false
	var portrait := size.x < size.y
	menu_shader.material.set_shader_parameter("vertical", portrait)
	if portrait: _layout_portrait()
	if resume_countdown_visible: _place(countdown_label, size.x / 2 - 90, 202, 180, 116)
	if fork_label: _place(fork_label, 28 if portrait else size.x / 2 - 320, 215 if portrait else 180, size.x - 56 if portrait else 640, 142)

func _layout_portrait() -> void:
	var width := size.x
	var height := size.y
	_place(menu.get_node("Logo"), 32, 28, 85, 48)
	_place(menu.get_node("Brand"), 126, 29, 230, 48)
	_place(sound_button, width - 212, 30, 180, 50)
	menu.get_node("Fullscreen").hide()
	for key in ["Overline", "Title1", "Title2", "Subtitle", "Description"]:
		menu.get_node(key).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(menu.get_node("Overline"), 25, 126, width - 50, 28)
	_place(menu.get_node("Title1"), 20, 134, width - 40, 150)
	_place(menu.get_node("Title2"), 20, 255, width - 40, 155)
	_place(menu.get_node("Subtitle"), 30, 414, width - 60, 58)
	var description := menu.get_node("Description") as Label
	description.text = "نعامة، صحن زحلقة، وقرارات مشكوك فيها."
	description.add_theme_font_size_override("font_size", 22)
	_place(description, 32, 479, width - 64, 48)
	_place(challenge_preview, 32, minf(560, height - 406), width - 64, 76)
	_place(menu.get_node("Start"), 32, height - 298, width - 64, 88)
	menu.get_node("Start").add_theme_font_size_override("font_size", 28)
	_place(menu.get_node("Help"), 32, height - 195, (width - 80) / 2, 72)
	_place(menu.get_node("Shop"), width / 2 + 8, height - 195, (width - 80) / 2, 72)
	menu.get_node("Help").add_theme_font_size_override("font_size", 24)
	_place(best_label, 35, height - 104, width / 2 - 40, 42)
	_place(bank_label, width / 2 + 8, height - 104, width / 2 - 40, 42)
	stage_mark.hide()
	var strip := menu.get_node("ControlsStrip") as Label
	strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.text = "اسحب للتنقّل   ·   فوق للقفز   ·   تحت للانزلاق"
	strip.add_theme_font_size_override("font_size", 18)
	_place(strip, 20, height - 53, width - 40, 35)
	if hud:
		hud.get_node("Brand").hide()
		hud.get_node("TopShade").size = Vector2(width, 135)
		_place(distance_label, 28, 16, 230, 63)
		_place(hud.get_node("DistanceTitle"), 32, 80, 230, 35)
		hud.get_node("DistanceTitle").add_theme_font_size_override("font_size", 18)
		_place(coins_label, width - 323, 29, 180, 65)
		_place(round_coins_label, width - 323, 91, 180, 28)
		_place(hud.get_node("Pause"), width - 110, 28, 80, 80)
		_place(stage_label, width / 2 - 180, 151, 360, 48)
		stage_label.add_theme_stylebox_override("normal", _style(Color(0.05, 0.12, 0.16, 0.83), 13))
		_place(hud.get_node("SpeedPanel"), 28, height - 147, 224, 94)
		_place(hud.get_node("MissionPanel"), 276, height - 147, width - 304, 94)
		_place(mission_label, 18, 10, width - 340, 45)
		mission_label.add_theme_font_size_override("font_size", 17)
		mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_place(progress, 18, 67, width - 340, 7)
		_place(power_label, 28, height - 226, width - 56, 64)
		power_label.add_theme_font_size_override("font_size", 18)
	if toast_label:
		toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		toast_label.add_theme_font_size_override("font_size", 22)
		_place(toast_label, 28, 220, width - 56, 96)
	if countdown_label:
		_place(countdown_label, width / 2 - 160, height * 0.38, 320, 170)
