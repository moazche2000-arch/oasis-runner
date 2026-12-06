extends SceneTree

const Updates = preload("res://startup/content_updater.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var cache := "user://live-update-test-" + str(Time.get_ticks_usec())
	var updater := Updates.new()
	updater.directory = cache
	updater.base_revision = 0
	root.add_child(updater)
	await updater.refresh_cache()
	var entry: Dictionary = updater.best_cached()
	if entry.is_empty() or updater.mount_cached() != entry.revision:
		push_error("LIVE UPDATE FAILED: no verified GitHub release mounted")
		quit(1)
		return
	var scene := ResourceLoader.load("res://main.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if scene == null:
		quit(1)
		return
	var game := scene.instantiate()
	root.add_child(game)
	if game.get("startup_ready") != true:
		quit(1)
		return
	if game.has_method("play_company_intro"):
		game.play_company_intro()
		var opening: Node = game.get_node_or_null("CompanyIntro")
		if opening == null or opening.player == null:
			push_error("LIVE UPDATE FAILED: company video missing from downloaded content")
			quit(1)
			return
		await create_timer(4.0).timeout
		if game.intro_active or not game.ui.visible:
			push_error("LIVE UPDATE FAILED: company opening did not reach the menu")
			quit(1)
			return
	Updates.confirm_startup(entry.revision, cache)
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(cache):
		DirAccess.remove_absolute(cache.path_join(file))
	DirAccess.remove_absolute(cache)
	print("LIVE UPDATE PASS: downloaded GitHub revision ", entry.revision, ", verified signature/hash, mounted and reached the menu including any company opening")
	quit()
