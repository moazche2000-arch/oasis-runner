extends SceneTree

var loader: Control
var started := 0
var frames := 0

func _initialize() -> void:
	started = Time.get_ticks_msec()
	_begin.call_deferred()

func _begin() -> void:
	loader = load("res://boot.tscn").instantiate()
	root.add_child(loader)
	current_scene = loader
	assert(get_node_count() < 50, "Loader pulled the game into the first frame")

func _process(_delta: float) -> bool:
	frames += 1
	if Time.get_ticks_msec() - started > 30000:
		push_error("Startup did not reach a playable menu")
		quit(1)
		return false
	if is_instance_valid(loader) and frames <= 2:
		assert(loader.game == null, "Game loading blocked the first loader frames")
	if current_scene and current_scene.get("startup_ready") == true and current_scene.get("intro_active") != true:
		var game := current_scene
		assert(game.world.segments.size() == 14)
		assert(get_node_count() < 2000, "Runtime generated the full authoring scene")
		assert(game.audio.get_child_count() == 8, "A background music player was created")
		assert(game.company_intro_played and game.ui.visible, "Company opening did not hand off to the menu")
		for effect in game.audio.effects.values(): assert(not effect.resource_path.is_empty(), "Audio was synthesized during boot")
		assert(frames >= 4, "Loader did not yield frames before loading")
		print("STARTUP TEST PASS: ", frames, " frames, ", Time.get_ticks_msec() - started, " ms, ", get_node_count(), " nodes")
		game.audio.shutdown()
		quit()
	elif Time.get_ticks_msec() - started > 30000:
		push_error("Startup did not reach a playable menu")
		quit(1)
	return false
