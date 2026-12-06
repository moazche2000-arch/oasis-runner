extends CanvasLayer
## Runs in the downloaded game, so the existing Android launcher receives it too.
signal completed
signal revealing_menu
const POSTER = preload("res://assets/branding/company-poster.png")
const DURATION := 3.0
const MAX_DURATION := 3.3
var video_path := "res://assets/branding/company-intro.ogv"
var screen: Control
var aspect: AspectRatioContainer
var player: VideoStreamPlayer
var elapsed := 0.0
var suspended := false
var closing := false

func _ready() -> void:
	layer = 200
	screen = Control.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	screen.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color.WHITE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect = AspectRatioContainer.new()
	aspect.ratio = 9.0 / 16.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(aspect)
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var poster := TextureRect.new()
	poster.name = "CompanyPoster"
	poster.texture = POSTER
	poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect.add_child(poster)
	if ResourceLoader.exists(video_path):
		var stream := load(video_path) as VideoStream
		if stream:
			player = VideoStreamPlayer.new()
			player.name = "CompanyVideo"
			player.expand = true
			player.loop = false
			player.volume = 0.0
			player.mouse_filter = Control.MOUSE_FILTER_IGNORE
			player.stream = stream
			aspect.add_child(player)
			player.finished.connect(_video_finished)
			player.play()
	print("COMPANY INTRO: MS opening started")

func _process(delta: float) -> void:
	if suspended or closing: return
	elapsed += delta
	if player == null and elapsed >= DURATION:
		finish()
	elif elapsed >= MAX_DURATION:
		# A decoder failure must never leave the player stuck on a splash screen.
		finish()

func _video_finished() -> void:
	if elapsed >= DURATION - 0.2: finish()

func finish() -> void:
	if closing: return
	closing = true
	if player: player.stop()
	# Keep the company's last frame during the short transition into the menu.
	if player: player.hide()
	revealing_menu.emit()
	var tween := create_tween()
	tween.tween_property(screen, "modulate:a", 0.0, 0.18)
	tween.tween_callback(func():
		completed.emit()
		queue_free())

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		suspended = true
		if player: player.paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		suspended = false
		if player: player.paused = false
