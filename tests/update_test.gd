extends SceneTree

const Updates = preload("res://startup/content_updater.gd")
class SimulatedNetwork extends Updates:
	var manifest := PackedByteArray()
	var interrupt := false
	var requests := 0
	func fetch(_url: String, _seconds: float, _limit: int, destination: String = "") -> PackedByteArray:
		requests += 1
		if destination.is_empty(): return manifest
		if interrupt:
			var partial := FileAccess.open(destination, FileAccess.WRITE)
			partial.store_string("interrupted")
			partial.close()
			return PackedByteArray()
		DirAccess.copy_absolute("res://build/oasis-game.pck", destination)
		return PackedByteArray([1])
var updater: Node
var cache := "user://update-tests-" + str(Time.get_ticks_usec())

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error("UPDATE TEST FAILED: " + message)
		quit(1)
		assert(condition, message)

func _run() -> void:
	updater = Updates.new()
	root.add_child(updater)
	updater.directory = cache
	updater.base_revision = 0
	check(DirAccess.make_dir_recursive_absolute(cache) == OK, "create isolated cache")
	var raw := FileAccess.get_file_as_bytes("res://build/oasis-update.json")
	var entry: Dictionary = updater.verify_manifest(raw)
	check(not entry.is_empty(), "real release signature verifies")
	check(updater.pack_matches("res://build/oasis-game.pck", entry), "real content size and hash")
	var envelope: Dictionary = JSON.parse_string(raw.get_string_from_utf8())
	var original_signature: String = envelope.signature
	var signature := Marshalls.base64_to_raw(original_signature)
	signature[0] = signature[0] ^ 1
	envelope.signature = Marshalls.raw_to_base64(signature)
	check(updater.verify_manifest(JSON.stringify(envelope).to_utf8_buffer()).is_empty(), "reject forged signature")
	envelope.signature = original_signature
	var payload: Dictionary = JSON.parse_string(Marshalls.base64_to_raw(envelope.payload).get_string_from_utf8())
	payload.revision += 1
	envelope.payload = Marshalls.raw_to_base64(JSON.stringify(payload).to_utf8_buffer())
	check(updater.verify_manifest(JSON.stringify(envelope).to_utf8_buffer()).is_empty(), "reject changed revision")
	check(updater.verify_manifest("{broken".to_utf8_buffer()).is_empty(), "reject malformed manifest")
	check(updater.verify_manifest(PackedByteArray()).is_empty(), "reject empty manifest")
	check(not updater.valid_tag("../../evil") and not updater.valid_tag("v1.0.0?url=x"), "reject unsafe release paths")
	check(not updater.whole_number(2.5, 1, 8) and not updater.whole_number("6", 1, 8), "integer protocol fields")

	var temporary := cache.path_join("download.pck")
	check(DirAccess.copy_absolute("res://build/oasis-game.pck", temporary) == OK, "copy pack")
	check(updater.install_pack(temporary, raw, 0), "install pack atomically")
	check(updater.best_cached().get("revision") == entry.revision, "find verified cache")
	check(updater.mount_cached() == entry.revision, "mount signed update")
	check(Updates.read_revision(cache.path_join("booting")) == entry.revision, "track first boot")
	# Load before corruption tests: the mounted pack must remain intact while resources are read.
	var scene := ResourceLoader.load("res://main.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	check(scene != null, "updated game scene readable")
	var game := scene.instantiate()
	root.add_child(game)
	check(game.startup_ready and game.shop != null and game.runner != null, "updated ostrich/shop menu ready")
	game.audio.shutdown()
	game.queue_free()
	await process_frame
	Updates.confirm_startup(entry.revision, cache)
	updater.recover_interrupted_boot()
	check(not updater.best_cached().is_empty(), "healthy update survives restart")
	check(not FileAccess.file_exists(cache.path_join("booting")), "healthy boot marker cleared")
	if FileAccess.file_exists("res://build/oasis-test-next.json"):
		var network := SimulatedNetwork.new()
		root.add_child(network)
		network.directory = cache
		network.base_revision = 0
		network.manifest = FileAccess.get_file_as_bytes("res://build/oasis-test-next.json")
		var next: Dictionary = updater.verify_manifest(network.manifest)
		check(next.get("revision", 0) > entry.revision, "signed next-version fixture")
		network.interrupt = true
		await network.refresh_cache()
		check(updater.best_cached().get("revision") == entry.revision, "interrupted download preserves last healthy update")
		network.interrupt = false
		await network.refresh_cache()
		check(updater.best_cached().get("revision") == next.revision, "new update installed in alternate slot")
		Updates.write_revision(cache.path_join("booting"), next.revision)
		updater.recover_interrupted_boot()
		check(updater.best_cached().get("revision") == entry.revision, "failed update rolls back to previous downloaded version")
		var before: int = network.requests
		await network.refresh_cache()
		check(network.requests == before + 1, "do not redownload rejected version")
		DirAccess.remove_absolute(cache.path_join("rejected"))
		DirAccess.remove_absolute(updater.manifest_path(1))
		DirAccess.remove_absolute(updater.pack_path(1))
		network.queue_free()
	Updates.write_revision(cache.path_join("healthy"), 0)
	Updates.write_revision(cache.path_join("booting"), entry.revision)
	updater.recover_interrupted_boot()
	check(updater.best_cached().is_empty(), "reject failed first boot and return to bundled game")
	check(Updates.read_revision(cache.path_join("rejected")) == entry.revision, "do not repeatedly fetch broken revision")
	DirAccess.remove_absolute(cache.path_join("rejected"))
	var damaged := FileAccess.open(updater.pack_path(0), FileAccess.WRITE)
	damaged.store_string("truncated download")
	damaged.close()
	check(updater.best_cached().is_empty(), "ignore truncated cache")
	updater.cancelled = true
	var result: PackedByteArray = await updater.fetch("https://example.invalid/", 1, 100)
	check(result.is_empty(), "skip update immediately without network wait")

	for file in DirAccess.get_files_at(cache):
		DirAccess.remove_absolute(cache.path_join(file))
	DirAccess.remove_absolute(cache)
	print("UPDATE TEST PASS: signature, tamper, checksum, atomic cache, first boot rollback, offline/skip, mounted ostrich and shop")
	quit()
