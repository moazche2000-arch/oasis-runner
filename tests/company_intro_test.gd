extends SceneTree
const Intro = preload("res://scripts/company_intro.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(450, 800)
	await process_frame
	var game: Node = load("res://main.tscn").instantiate()
	var isolated := "user://intro-test-" + str(Time.get_ticks_usec()) + ".json"
	game.save_path = isolated
	root.add_child(game)
	game.set_physics_process(false)
	game.play_company_intro()
	var intro: CanvasLayer = game.get_node("CompanyIntro")
	assert(game.intro_active and intro.player.stream is VideoStreamTheora and intro.player.is_playing())
	assert(not intro.player.loop and intro.player.volume == 0)
	assert(not game.world.visible and not game.runner.visible and not game.ui.visible)
	assert(not game.is_physics_processing())
	game.start_run()
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.physical_keycode = KEY_ENTER
	game._unhandled_input(enter)
	assert(game.mode == game.Mode.MENU, "Opening allowed a hidden run to start")
	var began := Time.get_ticks_msec()
	await create_timer(0.1).timeout
	var before := PackedByteArray()
	if DisplayServer.get_name() != "headless":
		before = intro.player.get_video_texture().get_image().get_data()
	root.size = Vector2i(360, 800)
	await process_frame
	await process_frame
	assert(absf(intro.player.size.x / intro.player.size.y - 9.0 / 16.0) < 0.002)
	assert(intro.screen.get_global_rect().grow(1).encloses(intro.player.get_global_rect()), "Portrait opening cropped the company logo")
	await create_timer(1.55).timeout
	if DisplayServer.get_name() != "headless":
		var after: PackedByteArray = intro.player.get_video_texture().get_image().get_data()
		assert(not before.is_empty() and before != after, "Opening is a static image instead of the user's animation")
		if "--intro-capture" in OS.get_cmdline_user_args(): root.get_texture().get_image().save_png("res://build/company-intro-tall.png")
	var elapsed_before_pause: float = intro.elapsed
	intro._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	intro._process(0.2)
	assert(intro.suspended and intro.player.paused and intro.elapsed == elapsed_before_pause)
	intro._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await create_timer(1.9).timeout
	assert(not game.intro_active and game.company_intro_played and game.ui.visible)
	assert(game.world.visible and game.runner.visible and game.is_physics_processing())
	assert(game.get_node_or_null("CompanyIntro") == null)
	assert(Time.get_ticks_msec() - began >= 2800 and Time.get_ticks_msec() - began < 6000)
	game.start_run()
	assert(game.mode == game.Mode.COUNTDOWN)
	game.go_home()
	game.play_company_intro()
	assert(not game.intro_active, "Company opening repeated after a new round or return home")
	if "--intro-capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("res://build/company-menu-handoff.png")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	# Missing or stalled video must always yield to the game rather than freeze.
	for missing in [true, false]:
		var fallback := Intro.new()
		if missing: fallback.video_path = "res://assets/branding/missing-video.ogv"
		var completed := []
		fallback.completed.connect(func(): completed.append(true))
		root.add_child(fallback)
		if not missing: fallback.player.paused = true
		fallback.elapsed = Intro.MAX_DURATION
		fallback._process(0.01)
		assert(fallback.closing)
		await create_timer(0.25).timeout
		assert(completed == [true] and not is_instance_valid(fallback))
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(isolated + suffix)
	print("INTRO PASS: actual MS animation, portrait fit, input/render freeze, pause/resume, timed menu handoff, once per launch, missing/stalled video fallback")
	quit()
