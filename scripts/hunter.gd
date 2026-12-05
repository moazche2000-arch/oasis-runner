extends Node3D
## Cosmetic pursuer. Never participates in obstacle collision or camera control.
const Art = preload("res://scripts/art.gd")
const Track = preload("res://scripts/track_visual.gd")
const REAR_Z := 5.5
var bake_mode := false
var figure: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var phase := 0.0
var chase_x := -3.3
var occupied_rect := Rect2()
var protected_rect := Rect2()

func _ready() -> void:
	if bake_mode:
		_build()
		return
	var model := (load("res://assets/baked/hunter.scn") as PackedScene).instantiate()
	add_child(model)
	figure = model.get_node("Figure")
	left_leg = figure.get_node("LeftLeg")
	right_leg = figure.get_node("RightLeg")
	left_arm = figure.get_node("LeftArm")
	right_arm = figure.get_node("RightArm")
	Art.soften_materials(model)
	figure.scale = Vector3.ONE * 0.64
	reset()

func _pivot(parent: Node3D, key: String, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = key
	parent.add_child(pivot)
	pivot.position = pos
	return pivot

func _build() -> void:
	figure = _pivot(self, "Figure", Vector3.ZERO)
	Art.ellipsoid(figure, Vector3(0, 1.02, 0), Vector3(0.54, 0.32, 0.42), "6c7252")
	Art.capsule(figure, Vector3(0, 1.49, 0), 0.30, 0.83, "c0a36d")
	Art.rounded_box(figure, Vector3(0, 1.12, 0), Vector3(0.57, 0.10, 0.46), "69523c", 0.035)
	Art.ellipsoid(figure, Vector3(0, 1.48, 0.26), Vector3(0.45, 0.54, 0.21), "7c6f4b")
	for x in [-0.17, 0.17]:
		Art.rounded_box(figure, Vector3(x, 1.57, -0.27), Vector3(0.17, 0.23, 0.07), "b19563", 0.035)
	Art.capsule(figure, Vector3(0, 1.95, 0), 0.11, 0.26, "c58d65")
	Art.ellipsoid(figure, Vector3(0, 2.14, 0), Vector3(0.45, 0.51, 0.43), "d7a278")
	Art.ellipsoid(figure, Vector3(0, 2.13, -0.24), Vector3(0.12, 0.17, 0.15), "c58d65")
	for x in [-0.13, 0.13]:
		Art.sphere(figure, Vector3(x, 2.24, -0.19), 0.035, "303a32")
	Art.cylinder(figure, Vector3(0, 2.41, 0), 0.43, 0.055, "d7c395")
	Art.ellipsoid(figure, Vector3(0, 2.47, 0), Vector3(0.59, 0.32, 0.55), "c7b17f")
	Art.cylinder(figure, Vector3(0, 2.41, 0), 0.292, 0.10, "807451")
	for side in [-1, 1]:
		var leg := _pivot(figure, "LeftLeg" if side < 0 else "RightLeg", Vector3(side * 0.17, 1.03, 0))
		Art.capsule(leg, Vector3(0, -0.24, 0), 0.13, 0.55, "6c7252")
		Art.capsule(leg, Vector3(0, -0.64, 0), 0.105, 0.49, "838566")
		Art.ellipsoid(leg, Vector3(0, -0.91, -0.07), Vector3(0.25, 0.23, 0.41), "594b37")
		var arm := _pivot(figure, "LeftArm" if side < 0 else "RightArm", Vector3(side * 0.35, 1.76, 0))
		Art.capsule(arm, Vector3(side * 0.04, -0.23, 0), 0.10, 0.49, "c0a36d")
		Art.capsule(arm, Vector3(side * 0.07, -0.51, -0.06), 0.075, 0.32, "c58d65")
		Art.ellipsoid(arm, Vector3(side * 0.07, -0.67, -0.08), Vector3(0.16, 0.19, 0.16), "d7a278")
	var net := _pivot(figure.get_node("LeftArm"), "Net", Vector3(-0.12, -0.52, -0.1))
	Art.tube(net, PackedVector3Array([Vector3.ZERO, Vector3(-0.15, 0.62, -0.02), Vector3(-0.25, 1.12, -0.05)]), 0.035, "8d7149")
	var hoop := Art.ring(net, 0.43, 0.035, "c4c7aa")
	hoop.position = Vector3(-0.25, 1.48, -0.05)
	for index in range(-2, 3):
		var offset := index * 0.13
		var length := sqrt(0.38 * 0.38 - offset * offset)
		Art.tube(net, PackedVector3Array([Vector3(-0.25 + offset, 1.48 - length, -0.04), Vector3(-0.25 + offset, 1.48, 0.08), Vector3(-0.25 + offset, 1.48 + length, -0.04)]), 0.010, "b4bda7")
		Art.tube(net, PackedVector3Array([Vector3(-0.25 - length, 1.48 + offset, -0.04), Vector3(-0.25, 1.48 + offset, 0.08), Vector3(-0.25 + length, 1.48 + offset, -0.04)]), 0.010, "b4bda7")
	var shadow := Art.cylinder(figure, Vector3(0, 0.025, 0), 0.50, 0.008, "342b22")
	shadow.material_override = Art.mat("342b22", false, 0.18)
	shadow.scale.z = 0.7

func reset() -> void:
	phase = 0
	chase_x = -3.3
	position = Vector3(chase_x, 0.09, REAR_Z)
	rotation = Vector3.ZERO
	hide()

func tick(delta: float, speed: float, runner: Node3D, camera: Camera3D) -> void:
	var view := camera.get_viewport().get_visible_rect().size
	var player_screen := camera.unproject_position(runner.position + Vector3(0, 1.6, 0))
	var target_x := 3.3 if player_screen.x < view.x * 0.45 else -3.3
	chase_x = move_toward(chase_x, target_x, delta * 8.0)
	position = Vector3(chase_x + Track.offset_at(REAR_Z), Track.surface_height(REAR_Z), REAR_Z)
	phase += delta * (9.0 + speed * 0.10)
	rotation.y = clampf(-atan2(runner.position.x - chase_x, REAR_Z - 4.0), -0.42, 0.42)
	figure.position.y = absf(sin(phase)) * 0.045
	figure.rotation.z = sin(phase) * 0.025
	left_leg.rotation.x = sin(phase) * 0.56
	right_leg.rotation.x = -sin(phase) * 0.56
	left_arm.rotation.x = -sin(phase) * 0.14
	right_arm.rotation.x = sin(phase) * 0.45
	occupied_rect = _project_box(camera, global_transform * figure.transform, Vector3(-1.25, 0, -0.9), Vector3(0.60, 3.3, 0.9))
	protected_rect = _project_box(camera, runner.global_transform, Vector3(-0.9, 0, -0.95), Vector3(0.9, 3.7 + runner.height, 0.95)).grow(12)
	var play_area := Rect2(Vector2(8, view.y * 0.28), Vector2(view.x - 16, view.y * 0.57))
	visible = play_area.encloses(occupied_rect) and not occupied_rect.intersects(protected_rect) and occupied_rect.get_area() < view.x * view.y * 0.045

func _project_box(camera: Camera3D, pose: Transform3D, low: Vector3, high: Vector3) -> Rect2:
	var result := Rect2(camera.unproject_position(pose * low), Vector2.ZERO)
	for x in [low.x, high.x]:
		for y in [low.y, high.y]:
			for z in [low.z, high.z]: result = result.expand(camera.unproject_position(pose * Vector3(x, y, z)))
	return result
