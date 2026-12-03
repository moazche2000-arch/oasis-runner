extends SceneTree

const World = preload("res://scripts/world.gd")
const Sound = preload("res://scripts/audio.gd")

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var started := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute("res://assets/baked")
	var city := World.new()
	# The first bake uses the original procedural builder. Later bakes use
	# the explicit authoring entry point; phones only load the saved scene.
	if "bake_mode" in city: city.bake_mode = true
	root.add_child(city)
	for i in city.segments.size(): city.segments[i].name = "Chunk%02d" % i
	city.camera.name = "Camera"
	city.environment.name = "Environment"
	_prune(city)
	var count := _count(city)
	_own(city, city)
	city.set_script(null)
	city.name = "BakedCity"
	var packed := PackedScene.new()
	assert(packed.pack(city) == OK)
	assert(ResourceSaver.save(packed, "res://assets/baked/city.scn", ResourceSaver.FLAG_COMPRESS) == OK)
	print("CITY BAKED: ", count, " nodes, ", Time.get_ticks_msec() - started, " ms")
	var sound := Sound.new()
	if "bake_mode" in sound: sound.bake_mode = true
	root.add_child(sound)
	for key in sound.effects:
		assert(sound.effects[key].save_to_wav("res://assets/baked/" + key + ".wav") == OK)
	assert(sound.music.stream.save_to_wav("res://assets/baked/music.wav") == OK)
	sound.shutdown()
	print("AUDIO BAKED: startup uses pre-generated WAV files.")
	city.queue_free()
	sound.queue_free()
	await process_frame
	await process_frame
	quit()

func _prune(node: Node) -> void:
	for child in node.get_children():
		_prune(child)
		if child.get_child_count() == 0 and child.get_class() == "Node3D":
			node.remove_child(child)
			child.queue_free()

func _count(node: Node) -> int:
	var count := 1
	for child in node.get_children(): count += _count(child)
	return count

func _own(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		_own(child, owner_root)
