extends SceneTree
const Wardrobe = preload("res://scripts/wardrobe.gd")
const CostumeArt = preload("res://tools/costume_art.gd")
const Runner = preload("res://scripts/runner.gd")
const Pickup = preload("res://scripts/pickup.gd")

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	if "--icons-only" in OS.get_cmdline_user_args():
		await _icons()
		quit()
		return
	DirAccess.make_dir_recursive_absolute("res://assets/clothes/icons")
	for item in Wardrobe.CATALOG:
		var clothing := CostumeArt.make(item)
		_own(clothing, clothing)
		var packed := PackedScene.new()
		assert(packed.pack(clothing) == OK)
		assert(ResourceSaver.save(packed, "res://assets/clothes/" + item.id + ".scn", ResourceSaver.FLAG_COMPRESS) == OK)
		clothing.free()
	var package := Pickup.new()
	package.bake_mode = true
	root.add_child(package)
	package.setup("package", 1, 0)
	package.spin.name = "Spin"
	_own(package, package)
	package.set_script(null)
	var gift := PackedScene.new()
	assert(gift.pack(package) == OK)
	assert(ResourceSaver.save(gift, "res://assets/baked/pickup-package.scn", ResourceSaver.FLAG_COMPRESS) == OK)
	package.queue_free()
	print("CLOTHES BAKED: ", Wardrobe.CATALOG.size(), " outfits, 7 batches each; one reusable road gift")
	if "--wardrobe-icons" in OS.get_cmdline_user_args(): await _icons()
	await process_frame
	quit()

func _icons() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var mount := Runner.new()
	mount.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(mount)
	mount.position = Vector3.ZERO
	mount.rider.hide()
	mount.shadow.hide()
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(camera)
	camera.current = true
	camera.position = Vector3(-5.3, 3.3, -6.3)
	camera.look_at(Vector3(0, 1.85, 0), Vector3.UP)
	camera.fov = 34
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, -35, 0)
	light.light_energy = 0.68
	view.add_child(light)
	var ambient := WorldEnvironment.new()
	ambient.environment = Environment.new()
	ambient.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.environment.ambient_light_color = Color("e8e2d0")
	ambient.environment.ambient_light_energy = 0.83
	view.add_child(ambient)
	for item in Wardrobe.CATALOG:
		mount.set_outfit(item.id)
		await process_frame
		await RenderingServer.frame_post_draw
		var icon := view.get_texture().get_image()
		assert(not icon.is_empty())
		assert(icon.save_png("res://assets/clothes/icons/" + item.id + ".png") == OK)
	view.queue_free()
	print("CLOTHES ICONS: rendered actual ostrich garments, not rider outfits")

func _own(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		if child is MeshInstance3D and child.mesh is PrimitiveMesh:
			var mesh := ArrayMesh.new()
			for surface in child.mesh.get_surface_count(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, child.mesh.surface_get_arrays(surface))
			child.mesh = mesh
		_own(child, owner_root)
