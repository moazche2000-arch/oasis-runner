extends Control
## Keep a rendered, responsive loader on screen before any game resources load.

const MAIN := "res://main.tscn"
const FONT = preload("res://assets/Arabic.ttf")
const LOGO = preload("res://assets/launcher.png")
const Updates = preload("res://startup/content_updater.gd")
var status: Label
var detail: Label
var progress: ProgressBar
var retry: Button
var panel: VBoxContainer
var started := 0
var frames := 0
var stage := 0
var game: Node
var ready_frames := 0
var failed := false
var updater: Node
var mounted_revision := 0
var skip_update: Button

func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	started = Time.get_ticks_msec()
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var surface := Control.new()
	layer.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	surface.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("173b36")
	panel = VBoxContainer.new()
	surface.add_child(panel)
	panel.add_theme_constant_override("separation", 22)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 230)
	panel.add_child(logo)
	_label("عدّاء الواحة", 38, Color("f6e9d0"))
	status = _label("جاري تجهيز الواحة…", 24, Color("e3cdac"))
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 9
	progress.show_percentage = false
	progress.value = 2
	panel.add_child(progress)
	detail = _label("مغامرة النعامة · نسخة التجربة", 18, Color("9ec4b1"))
	skip_update = Button.new()
	skip_update.text = "العب بالنسخة الحالية"
	skip_update.add_theme_font_override("font", FONT)
	skip_update.custom_minimum_size.y = 65
	skip_update.hide()
	skip_update.pressed.connect(func():
		if is_instance_valid(updater): updater.cancelled = true
		skip_update.disabled = true)
	panel.add_child(skip_update)
	retry = Button.new()
	retry.text = "إعادة المحاولة"
	retry.add_theme_font_override("font", FONT)
	retry.custom_minimum_size.y = 70
	retry.hide()
	retry.pressed.connect(func():
		if mounted_revision > 0:
			get_tree().quit()
			return
		if is_instance_valid(game): game.queue_free()
		get_tree().reload_current_scene())
	panel.add_child(retry)
	resized.connect(_layout)
	_layout()
	print("STARTUP: loader visible")

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	panel.add_child(label)
	return label

func _layout() -> void:
	if panel:
		panel.position = Vector2(size.x * 0.10, maxf(60, size.y * 0.5 - 245))
		panel.size = Vector2(size.x * 0.80, 0)

func _process(_delta: float) -> void:
	if failed: return
	frames += 1
	if frames == 3 and "--capture" in OS.get_cmdline_user_args():
		get_viewport().get_texture().get_image().save_png("res://build/loader-preview.png")
	if stage == 0:
		if frames < 4: return
		stage = -1
		_begin_launch()
	elif stage == 1:
		var amount := []
		var state := ResourceLoader.load_threaded_get_status(MAIN, amount)
		if not amount.is_empty(): progress.value = 5 + amount[0] * 75
		if state == ResourceLoader.THREAD_LOAD_FAILED or state == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_fail("تعذّر تحميل اللعبة. جرّب إعادة المحاولة.")
		elif state == ResourceLoader.THREAD_LOAD_LOADED:
			status.text = "جاري فتح الواحة…"
			progress.value = 85
			var scene := ResourceLoader.load_threaded_get(MAIN) as PackedScene
			game = scene.instantiate()
			get_tree().root.add_child(game)
			stage = 2
			print("STARTUP: scene added at ", Time.get_ticks_msec() - started, " ms")
		elif Time.get_ticks_msec() - started > 45000:
			_fail("استغرق التحميل أكثر من المتوقع. أعد المحاولة.")
	elif stage == 2:
		if game.get("startup_ready"):
			ready_frames += 1
			progress.value = 100
			if ready_frames >= 3:
				if mounted_revision > 0:
					Updates.confirm_startup(mounted_revision)
				print("STARTUP: menu ready in ", Time.get_ticks_msec() - started, " ms; frames=", frames)
				get_tree().current_scene = game
				queue_free()
				return
		elif Time.get_ticks_msec() - started > 30000:
			_fail("تعذّر إكمال تشغيل اللعبة. أعد المحاولة.")
	if stage > 0 and Time.get_ticks_msec() - started > 6000:
		detail.text = "التحميل الأول قد يستغرق بعض الوقت"

func _begin_launch() -> void:
	if OS.has_feature("auto_updates") or "--check-updates" in OS.get_cmdline_user_args():
		status.text = "جاري البحث عن تحديث للنعامة…"
		detail.text = "يمكنك اللعب بالنسخة الحالية أثناء انقطاع الإنترنت"
		skip_update.show()
		updater = Updates.new()
		add_child(updater)
		updater.downloading.connect(func(): status.text = "جاري تنزيل مغامرة جديدة…")
		updater.progress.connect(func(received: int, total: int):
			progress.value = 3 + 80.0 * received / maxi(1, total))
		await updater.refresh_cache()
		if not is_inside_tree(): return
		mounted_revision = updater.mount_cached()
		skip_update.hide()
	status.text = "جاري تجهيز الواحة…"
	detail.text = "مغامرة النعامة"
	started = Time.get_ticks_msec()
	var result := ResourceLoader.load_threaded_request(MAIN, "PackedScene", false, ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	if result != OK:
		_fail("تعذّر قراءة ملفات اللعبة.")
		return
	stage = 1
	print("STARTUP: background load requested; content revision=", mounted_revision)

func _fail(message: String) -> void:
	failed = true
	status.text = message
	detail.text = "أغلق التطبيقات الأخرى ثم حاول مرة ثانية"
	if mounted_revision > 0:
		detail.text = "أغلق اللعبة وافتحها مجددًا لاستعادة النسخة السابقة"
		retry.text = "إغلاق اللعبة"
	retry.show()
	push_error("STARTUP FAILED: " + message)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
