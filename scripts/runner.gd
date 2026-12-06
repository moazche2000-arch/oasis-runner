extends Node3D

const Art = preload("res://scripts/art.gd")
const MOUNT = preload("res://assets/baked/ostrich.scn")
const LANE_WIDTH := 3.0
const Z := 4.0
var lane := 1
var height := 0.0
var velocity_y := 0.0
var slide_left := 0.0
var invulnerable := 0.0
var anim := 0.0
var alive := true
var jump_impulse := 10.8
var slide_duration := 0.88
var bake_mode := false
var model: Node3D
var body: Node3D
var neck: Node3D
var rider: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_wing: Node3D
var right_wing: Node3D
var tail: Node3D
var saucer: Node3D
var bubble: MeshInstance3D
var shadow: MeshInstance3D
var clothing_parts: Array[Node3D] = []
var outfit_id := ""

func _ready() -> void:
	if bake_mode:
		_build_model()
	else:
		var mount := MOUNT.instantiate()
		mount.transform = Transform3D.IDENTITY
		add_child(mount)
		Art.soften_materials(mount)
		_cache_nodes(mount)
	reset()

func _pivot(parent: Node3D, key: String, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = key
	node.position = pos
	parent.add_child(node)
	return node

func _build_model() -> void:
	model = _pivot(self, "Model", Vector3.ZERO)
	body = Art.ellipsoid(model, Vector3(0, 1.42, 0.05), Vector3(1.23, 1.02, 1.60), "323632")
	body.name = "Body"
	Art.ellipsoid(model, Vector3(0, 1.20, -0.17), Vector3(0.96, 0.67, 1.08), "e6dfc8")
	for side in [-1.0, 1.0]:
		var wing := _pivot(model, "WingLeft" if side < 0 else "WingRight", Vector3(side * 0.57, 1.57, 0.12))
		Art.ellipsoid(wing, Vector3(0, -0.10, 0.03), Vector3(0.28, 0.62, 1.10), "f0e8ce")
		for i in 5:
			var feather := Art.ellipsoid(wing, Vector3(side * 0.045, -0.26 - i * 0.018, -0.23 + i * 0.15), Vector3(0.14, 0.47, 0.26), "e7ddbf")
			feather.rotation.x = -0.45 + i * 0.13
	tail = _pivot(model, "Tail", Vector3(0, 1.60, 0.68))
	for i in 7:
		var feather := Art.ellipsoid(tail, Vector3((i - 3) * 0.09, 0.04, 0.12), Vector3(0.17, 0.66, 0.32), "ddd4bb" if i % 2 == 0 else "515148")
		feather.rotation_degrees = Vector3(48, (i - 3) * 13, (i - 3) * -9)
	neck = _pivot(model, "Neck", Vector3(-0.31, 1.70, -0.53))
	Art.tube(neck, PackedVector3Array([Vector3.ZERO, Vector3(0.06, 0.35, -0.03), Vector3(-0.05, 0.85, -0.04), Vector3(0.06, 1.27, -0.10), Vector3(0, 1.62, -0.28)]), 0.105, "d9ad86", 0.75)
	var head := _pivot(neck, "Head", Vector3(0, 1.69, -0.30))
	Art.ellipsoid(head, Vector3.ZERO, Vector3(0.49, 0.45, 0.61), "dfbd98")
	Art.ellipsoid(head, Vector3(0, -0.075, -0.38), Vector3(0.28, 0.12, 0.44), "d79d4a")
	Art.ellipsoid(head, Vector3(0, -0.15, -0.36), Vector3(0.23, 0.065, 0.39), "b47b36")
	for side in [-1.0, 1.0]:
		Art.sphere(head, Vector3(side * 0.225, 0.09, -0.12), 0.145, "fff5db")
		Art.sphere(head, Vector3(side * 0.24, 0.10, -0.235), 0.067, "252c2a")
		Art.sphere(head, Vector3(side * 0.225, 0.12, -0.285), 0.018, "ffffff")
		var brow := Art.ellipsoid(head, Vector3(side * 0.225, 0.24, -0.13), Vector3(0.20, 0.065, 0.12), "535043")
		brow.rotation.z = side * -0.25
	for i in 3:
		var tuft := Art.ellipsoid(head, Vector3((i - 1) * 0.10, 0.29 + i * 0.01, 0.03), Vector3(0.075, 0.25, 0.10), "5a5648")
		tuft.rotation.z = (i - 1) * 0.3
	left_leg = _bird_leg(-1)
	right_leg = _bird_leg(1)
	Art.ellipsoid(model, Vector3(0, 1.91, 0.14), Vector3(0.82, 0.22, 0.76), "986143")
	Art.rounded_box(model, Vector3(0, 2.01, 0.14), Vector3(0.64, 0.12, 0.57), "bd8759", 0.055)
	rider = _pivot(model, "Rider", Vector3(0, 1.98, 0.16))
	Art.ellipsoid(rider, Vector3(0, 0.13, 0), Vector3(0.48, 0.32, 0.46), "365261")
	var jacket := Art.capsule(rider, Vector3(0, 0.47, 0), 0.29, 0.71, "e68f50")
	jacket.scale.z = 0.68
	Art.capsule(rider, Vector3(0, 0.85, 0), 0.09, 0.22, "ce9876")
	Art.ellipsoid(rider, Vector3(0, 1.05, -0.03), Vector3(0.41, 0.47, 0.39), "dca481")
	Art.ellipsoid(rider, Vector3(0, 1.20, 0.02), Vector3(0.45, 0.28, 0.42), "e9d3a7")
	Art.tube(rider, PackedVector3Array([Vector3(-0.20, 1.16, 0.12), Vector3(-0.25, 0.95, 0.27), Vector3(-0.20, 0.70, 0.39)]), 0.065, "e4c99a", 0.8)
	Art.rounded_box(rider, Vector3(0, 1.07, -0.22), Vector3(0.35, 0.12, 0.07), "43646a", 0.035)
	for side in [-1.0, 1.0]:
		var arm := _pivot(rider, "LeftArm" if side < 0 else "RightArm", Vector3(side * 0.30, 0.70, -0.02))
		Art.capsule(arm, Vector3(0, -0.18, -0.09), 0.085, 0.40, "e68f50")
		Art.ellipsoid(arm, Vector3(0, -0.33, -0.19), Vector3(0.13, 0.17, 0.14), "d5a080")
		var thigh := Art.capsule(rider, Vector3(side * 0.34, -0.02, 0.05), 0.11, 0.40, "365261")
		thigh.rotation.z = side * 0.50
		Art.capsule(rider, Vector3(side * 0.42, -0.29, 0.03), 0.08, 0.34, "365261")
		Art.ellipsoid(rider, Vector3(side * 0.43, -0.47, -0.05), Vector3(0.17, 0.18, 0.32), "e5d4ad")
		Art.tube(rider, PackedVector3Array([Vector3(side * 0.30, 0.37, -0.20), Vector3(side * 0.27, 0.25, -0.36), Vector3(side * 0.13, 0.12, -0.57)]), 0.022, "74583a")
	saucer = _pivot(self, "Saucer", Vector3(0, 0.15, 0))
	Art.cylinder(saucer, Vector3.ZERO, 0.80, 0.07, "b4cbc5")
	var rim := Art.ring(saucer, 0.86, 0.055, "e5e8cc")
	rim.rotation.x = 0
	Art.tube(saucer, PackedVector3Array([Vector3(0.75, 0.02, 0), Vector3(1.1, 0.04, 0.10), Vector3(1.38, 0.04, 0.28)]), 0.075, "95764a")
	var ball := SphereMesh.new()
	ball.radius = 1.85
	ball.height = 3.70
	ball.radial_segments = 24
	ball.rings = 12
	bubble = Art.mesh(self, ball, Vector3(0, 1.65, 0), Art.mat("6af7e4", true, 0.13))
	bubble.name = "Bubble"
	shadow = Art.cylinder(self, Vector3(0, 0.10, 0), 0.76, 0.012, "142c39")
	shadow.name = "Shadow"
	shadow.material_override = Art.mat("142c39", false, 0.30)
	_cache_nodes(self)

func _bird_leg(side: int) -> Node3D:
	var leg := _pivot(model, "LeftLeg" if side < 0 else "RightLeg", Vector3(side * 0.31, 1.20, 0.05))
	Art.ellipsoid(leg, Vector3(0, -0.12, 0.04), Vector3(0.30, 0.45, 0.38), "ded6bb")
	Art.capsule(leg, Vector3(0, -0.25, 0), 0.10, 0.54, "d0a578")
	var knee := _pivot(leg, "Knee", Vector3(0, -0.48, 0))
	Art.sphere(knee, Vector3.ZERO, 0.105, "c19465")
	Art.capsule(knee, Vector3(0, -0.28, 0), 0.063, 0.61, "c69762")
	for toe in [-1.0, 1.0]:
		var foot := Art.capsule(knee, Vector3(toe * 0.08, -0.57, -0.17), 0.057, 0.48, "b98451")
		foot.rotation.x = PI / 2
		Art.ellipsoid(knee, Vector3(toe * 0.08, -0.57, -0.40), Vector3(0.08, 0.07, 0.13), "5b5141")
	return leg

func _cache_nodes(base: Node) -> void:
	model = base.get_node("Model")
	body = model.get_node("Body")
	neck = model.get_node("Neck")
	rider = model.get_node("Rider")
	left_leg = model.get_node("LeftLeg")
	right_leg = model.get_node("RightLeg")
	left_arm = rider.get_node("LeftArm")
	right_arm = rider.get_node("RightArm")
	left_wing = model.get_node("WingLeft")
	right_wing = model.get_node("WingRight")
	tail = model.get_node("Tail")
	saucer = base.get_node("Saucer")
	bubble = base.get_node("Bubble")
	shadow = base.get_node("Shadow")

func set_outfit(id: String) -> void:
	if outfit_id == id: return
	for part in clothing_parts:
		part.get_parent().remove_child(part)
		part.queue_free()
	clothing_parts.clear()
	outfit_id = id
	if id.is_empty(): return
	var path := "res://assets/clothes/" + id + ".scn"
	if not ResourceLoader.exists(path):
		outfit_id = ""
		return
	var clothing: Node3D = load(path).instantiate()
	Art.soften_materials(clothing)
	var anchors := {"Torso": model, "Head": neck.get_node("Head"), "Neck": neck,
		"WingLeft": left_wing, "WingRight": right_wing,
		"BootLeft": left_leg.get_node("Knee"), "BootRight": right_leg.get_node("Knee")}
	for part in clothing.get_children():
		part.owner = null
		for mesh in part.get_children(): mesh.owner = null
		clothing.remove_child(part)
		anchors[String(part.name)].add_child(part)
		clothing_parts.append(part)
		part.reset_physics_interpolation()
	clothing.free()

func reset() -> void:
	lane = 1
	rotation.y = 0
	position = Vector3(0, 0, Z)
	height = 0
	velocity_y = 0
	slide_left = 0
	invulnerable = 0
	alive = true
	anim = 0
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	model.scale = Vector3.ONE
	body.scale.y = 1.02
	neck.rotation = Vector3.ZERO
	rider.rotation = Vector3.ZERO
	rider.position.y = 1.98
	left_leg.rotation = Vector3.ZERO
	right_leg.rotation = Vector3.ZERO
	left_leg.get_node("Knee").rotation = Vector3.ZERO
	right_leg.get_node("Knee").rotation = Vector3.ZERO
	left_wing.rotation = Vector3.ZERO
	right_wing.rotation = Vector3.ZERO
	bubble.hide()
	saucer.hide()
	reset_physics_interpolation()

func switch_lane(direction: int) -> bool:
	var next := clampi(lane + direction, 0, 2)
	if next == lane or not alive: return false
	lane = next
	return true

func jump() -> bool:
	if height > 0.03 or not alive: return false
	slide_left = 0
	velocity_y = jump_impulse
	return true

func slide() -> bool:
	if not alive: return false
	if height > 0.03: velocity_y = -15.0
	slide_left = slide_duration
	return true

func tick(delta: float, speed: float, shielded: bool, running: bool = true) -> void:
	if running and alive:
		anim += delta * (9.0 + speed * 0.14)
		velocity_y -= 26.0 * delta
		height = maxf(0, height + velocity_y * delta)
		if height <= 0: velocity_y = maxf(velocity_y, 0)
		slide_left = maxf(0, slide_left - delta)
		invulnerable = maxf(0, invulnerable - delta)
	var goal_x := (lane - 1) * LANE_WIDTH
	var diff := goal_x - position.x
	position.x = move_toward(position.x, goal_x, 18.0 * delta)
	var sliding := slide_left > 0 and height < 0.15
	var blend := minf(1, delta * 16)
	if alive:
		model.position.y = lerpf(model.position.y, height - 0.66 if sliding else height + absf(sin(anim)) * 0.10, blend)
		model.rotation.z = lerpf(model.rotation.z, sin(anim * 1.7) * 0.11 if sliding else -diff * 0.11 + sin(anim) * 0.025, blend)
		body.scale.y = lerpf(body.scale.y, 0.64 if sliding else 1.02, blend)
		neck.rotation.x = lerpf(neck.rotation.x, -1.48 if sliding else sin(anim * 0.45) * 0.07, blend)
		neck.rotation.z = lerpf(neck.rotation.z, sin(anim * 2.1) * 0.23 if sliding else sin(anim * 0.55) * 0.10, blend)
		rider.rotation.x = lerpf(rider.rotation.x, -1.40 if sliding else -0.08, blend)
		rider.position.y = lerpf(rider.position.y, 1.82 if sliding else 1.98, blend)
		rider.rotation.z = sin(anim) * (0.13 if sliding else 0.055)
	left_leg.rotation.z = lerpf(left_leg.rotation.z, -1.36 if sliding else -0.05, blend)
	right_leg.rotation.z = lerpf(right_leg.rotation.z, 1.36 if sliding else 0.05, blend)
	left_leg.rotation.x = sin(anim) * (0.6 if sliding else 1.0) if height < 0.1 else -0.80
	right_leg.rotation.x = -sin(anim) * (0.6 if sliding else 1.0) if height < 0.1 else 0.50
	left_leg.get_node("Knee").rotation.x = 1.0 if sliding else maxf(0, -sin(anim)) * 0.85
	right_leg.get_node("Knee").rotation.x = 1.0 if sliding else maxf(0, sin(anim)) * 0.85
	left_wing.rotation.z = -0.25 - absf(sin(anim * 1.5)) * (1.10 if sliding or height > 0 else 0.18)
	right_wing.rotation.z = -left_wing.rotation.z
	left_arm.rotation.x = -0.30 + sin(anim * 1.5) * (0.55 if sliding else 0.08)
	right_arm.rotation.x = -0.30 - sin(anim * 1.5) * (0.55 if sliding else 0.08)
	tail.rotation.x = 0.18 + sin(anim * 0.7) * 0.13
	saucer.visible = sliding and alive
	saucer.rotation.y += delta * 15 if sliding else 0
	bubble.visible = shielded or invulnerable > 0
	bubble.position.y = height + 1.65
	model.visible = invulnerable <= 0 or int(invulnerable * 14) % 2 == 0
	shadow.scale = Vector3(1, 1, 0.80) * (1.0 - height * 0.10)

func crash() -> void:
	alive = false
	saucer.hide()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(model, "rotation:z", -1.2, 0.4).set_trans(Tween.TRANS_BOUNCE)
	tween.tween_property(model, "position:y", -0.35, 0.4)
	tween.tween_property(neck, "rotation:x", -1.4, 0.4)
