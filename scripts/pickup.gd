extends Node3D

const TrackVisual = preload("res://scripts/track_visual.gd")
const Art = preload("res://scripts/art.gd")
const OBSTACLES := ["barrier", "gate", "train", "boulder", "barrels", "canopy", "cart"]
const KINDS := ["package", "coin", "shield", "magnet", "boost", "barrier", "gate", "train", "boulder", "barrels", "canopy", "cart"]
static var appearances := {}
var bake_mode := false
var appearance: Node3D
var kind := "coin"
var lane := 1
var used := false
var required_action := ""
var passed := false
var clearance_action := ""
var clearance_serial := 0
var invalid_clearance := false
var half_length := 0.4
var spin: Node3D
var phase := 0.0
var base_height := 1.15

func setup(type: String, track: int, z: float) -> void:
	kind = type
	lane = track
	position = Vector3((lane - 1) * 3.0, 0, z)
	phase = randf() * TAU
	used = false
	required_action = ""
	passed = false
	clearance_action = ""
	clearance_serial = 0
	invalid_clearance = false
	half_length = {"barrier": 0.55, "gate": 0.7, "train": 4.0, "boulder": 0.85, "barrels": 0.6, "canopy": 1.0, "cart": 1.6}.get(kind, 0.4)
	base_height = 1.5 if kind in ["shield", "magnet", "boost"] else (0.75 if kind == "package" else 1.15)
	if not bake_mode:
		if appearance == null:
			if not appearances.has(kind): appearances[kind] = load("res://assets/baked/pickup-" + kind + ".scn")
			appearance = appearances[kind].instantiate()
			add_child(appearance)
			spin = appearance.get_node_or_null("Spin")
			Art.soften_materials(appearance)
			if is_obstacle():
				var contact := Art.cylinder(appearance, Vector3(0, 0.012, 0), 1.12, 0.006, "302b25")
				contact.material_override = Art.mat("302b25", false, 0.15)
				contact.scale.z = maxf(0.7, half_length)
				contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if spin:
			spin.rotation = Vector3.ZERO
			spin.position.y = base_height
		update_perspective()
		show()
		return
	match kind:
		"package":
			spin = Node3D.new()
			add_child(spin)
			Art.rounded_box(spin, Vector3.ZERO, Vector3(0.92, 0.82, 0.92), "897cb3", 0.17)
			Art.rounded_box(spin, Vector3(0, 0.39, 0), Vector3(1.0, 0.16, 1.0), "b3a0cd", 0.075)
			Art.rounded_box(spin, Vector3.ZERO, Vector3(0.16, 0.88, 0.96), "f0ce87", 0.04)
			Art.rounded_box(spin, Vector3.ZERO, Vector3(0.96, 0.88, 0.16), "f0ce87", 0.04)
			for side in [-1, 1]:
				var bow := Art.ellipsoid(spin, Vector3(side * 0.18, 0.58, 0), Vector3(0.43, 0.22, 0.22), "f0ce87")
				bow.rotation.z = side * 0.30
			spin.position.y = base_height
		"coin":
			spin = Node3D.new()
			add_child(spin)
			var coin := Art.cylinder(spin, Vector3.ZERO, 0.29, 0.07, "efbd60")
			coin.rotation.x = PI / 2
			coin.material_override.metallic = 0.45
			coin.material_override.roughness = 0.30
			Art.ring(spin, 0.31, 0.035, "ffdc8a")
			spin.position.y = base_height
		"barrier":
			half_length = 0.55
			for side in [-0.9, 0.9]:
				Art.capsule(self, Vector3(side, 0.63, 0), 0.11, 1.25, "7b6550")
				Art.rounded_box(self, Vector3(side, 0.15, 0), Vector3(0.46, 0.18, 0.9), "76634f", 0.08)
			Art.rounded_box(self, Vector3(0, 0.87, 0), Vector3(2.35, 0.63, 0.35), "dcab67", 0.12)
			for x in [-0.85, -0.28, 0.28, 0.85]:
				var stripe := Art.rounded_box(self, Vector3(x, 0.87, 0.185), Vector3(0.18, 0.52, 0.025), "76563d", 0.01)
				stripe.rotation.z = -0.27
			for side in [-0.9, 0.9]:
				Art.sphere(self, Vector3(side, 0.87, 0.22), 0.055, "b3ab8b")
		"gate":
			half_length = 0.7
			for side in [-1.16, 1.16]:
				Art.capsule(self, Vector3(side, 1.72, 0), 0.16, 3.44, "927659")
				Art.capsule(self, Vector3(side, 0.52, 0), 0.19, 0.8, "bfa17a")
			Art.rounded_box(self, Vector3(0, 2.49, 0), Vector3(2.62, 1.66, 0.78), "bc795b", 0.29)
			Art.arch(self, Vector3(0, 1.71, 0.40), 2.25, 1.45, "c68c68", "e1ba83")
			Art.sign_text(self, "انزلق", Vector3(0, 2.40, 0.46), Color("ffe5ac"), 56)
		"train":
			half_length = 4.0
			Art.rounded_box(self, Vector3(0, 1.66, 0), Vector3(2.5, 2.7, 7.9), "bdc7b5", 0.46)
			Art.rounded_box(self, Vector3(0, 2.90, -0.2), Vector3(2.2, 0.25, 7.1), "dacfaf", 0.12)
			Art.rounded_box(self, Vector3(0, 1.98, 3.96), Vector3(2.08, 0.86, 0.10), "345b60", 0.16)
			Art.rounded_box(self, Vector3(0, 0.78, 3.96), Vector3(2.25, 0.24, 0.10), "6b9686", 0.10)
			for side in [-1.0, 1.0]:
				Art.ellipsoid(self, Vector3(side * 0.83, 1.12, 3.99), Vector3(0.33, 0.21, 0.09), "fff0b9")
				for zpos in [-2.5, -0.5, 1.5]:
					Art.rounded_box(self, Vector3(side * 1.25, 1.95, zpos), Vector3(0.055, 0.88, 1.46), "345b60", 0.026)
				for zpos in [-2.6, 2.4]:
					var wheel := Art.cylinder(self, Vector3(side * 1.10, 0.37, zpos), 0.35, 0.22, "394745")
					wheel.rotation.z = PI / 2
				Art.rounded_box(self, Vector3(side * 1.25, 0.99, 0), Vector3(0.06, 0.24, 7.0), "6b9686", 0.025)
			Art.sign_text(self, "الواحة", Vector3(0, 2.65, 3.95), Color("375a57"), 36)
		"boulder":
			Art.ellipsoid(self, Vector3(0, 0.65, 0), Vector3(2.1, 1.4, 1.8), "a8937e")
			Art.ellipsoid(self, Vector3(-0.6, 0.46, 0.12), Vector3(0.9, 0.8, 1.4), "bdab91")
			Art.ellipsoid(self, Vector3(0.45, 0.75, 0.2), Vector3(0.65, 0.4, 0.8), "c8b69a")
		"barrels":
			for x in [-0.63, 0.63]:
				Art.cylinder(self, Vector3(x, 0.61, 0), 0.52, 1.22, "ad7453")
				for y in [0.17, 1.02]:
					var hoop := Art.ring(self, 0.53, 0.045, "546b68")
					hoop.rotation.x = PI / 2
					hoop.position = Vector3(x, y, 0)
		"canopy":
			for x in [-1.18, 1.18]: Art.capsule(self, Vector3(x, 1.4, 0), 0.09, 2.8, "967958")
			Art.ellipsoid(self, Vector3(0, 2.60, 0), Vector3(2.9, 0.55, 2.2), "b77269")
			for x in [-0.9, -0.45, 0.0, 0.45, 0.9]:
				Art.capsule(self, Vector3(x, 2.3, 0.8), 0.14, 0.6, "e2bf92")
			Art.sign_text(self, "انزلق", Vector3(0, 2.65, 1.02), Color("fff0ce"), 42)
		"cart":
			Art.rounded_box(self, Vector3(0, 1.0, 0), Vector3(2.3, 1.6, 3.0), "ae7955", 0.2)
			Art.rounded_box(self, Vector3(0, 1.84, 0), Vector3(2.4, 0.2, 3.1), "dbbc83", 0.09)
			for x in [-0.65, 0.0, 0.65]:
				Art.ellipsoid(self, Vector3(x, 2.25, 0), Vector3(0.7, 0.9, 1.6), "a9a87a")
			for x in [-1.1, 1.1]:
				for zpos in [-0.95, 0.95]:
					var wheel := Art.cylinder(self, Vector3(x, 0.4, zpos), 0.38, 0.2, "4a5955")
					wheel.rotation.z = PI / 2
		"shield", "magnet", "boost":
			base_height = 1.5
			spin = Node3D.new()
			add_child(spin)
			var color: String = {"shield": "73ddc2", "magnet": "ee9cbb", "boost": "f8cb7e"}[kind]
			Art.ring(spin, 0.72, 0.025, color)
			match kind:
				"shield":
					Art.ellipsoid(spin, Vector3.ZERO, Vector3(0.78, 0.96, 0.22), color)
					Art.ellipsoid(spin, Vector3(0, 0.02, 0.13), Vector3(0.54, 0.67, 0.10), "4e9d8d")
					Art.sign_text(spin, "ح", Vector3(0, 0, 0.20), Color("d5ffe8"), 42)
				"magnet":
					var points := PackedVector3Array([Vector3(-0.35, 0.35, 0), Vector3(-0.35, -0.10, 0)])
					for i in 13:
						var a := PI + i * PI / 12
						points.append(Vector3(cos(a) * 0.35, -0.1 + sin(a) * 0.35, 0))
					points.append(Vector3(0.35, 0.35, 0))
					Art.tube(spin, points, 0.13, color)
					for x in [-0.35, 0.35]:
						Art.capsule(spin, Vector3(x, 0.31, 0), 0.135, 0.22, "ffe9cc")
				"boost":
					Art.ellipsoid(spin, Vector3(0, -0.05, 0), Vector3(0.83, 0.35, 0.38), "f3d19a")
					Art.rounded_box(spin, Vector3(0, -0.20, 0), Vector3(0.87, 0.10, 0.40), "c8944f", 0.04)
					for i in 4:
						var feather := Art.ellipsoid(spin, Vector3(-0.22 + i * 0.12, 0.20 + i * 0.03, 0), Vector3(0.10, 0.48, 0.09), "ffe9bc")
						feather.rotation.z = 0.5 + i * 0.13
			spin.position.y = base_height
func update_perspective() -> void:
	if not appearance: return
	var ahead := 4.0 - position.z
	# Created beyond the horizon at zero size; no hard visibility pop at 90 m.
	var reveal := 1.0 - smoothstep(125.0, 190.0, ahead)
	appearance.scale = Vector3.ONE * maxf(0.001, reveal)
	appearance.position = Vector3(TrackVisual.offset_at(position.z), TrackVisual.surface_height(position.z), 0)
	var yaw := atan(TrackVisual.offset_at(position.z + 0.5) - TrackVisual.offset_at(position.z - 0.5))
	appearance.rotation = Vector3(-atan(TrackVisual.surface_slope(position.z)), yaw, 0)

func animate(delta: float, time: float) -> void:
	update_perspective()
	if spin:
		spin.rotation.y += delta * (2.8 if kind == "coin" else 1.2)
		spin.position.y = base_height + sin(time * 3.5 + phase) * 0.12

func is_obstacle() -> bool:
	return kind in OBSTACLES

func hits(height: float, sliding: bool) -> bool:
	match kind:
		"barrier", "barrels": return height < 1.30
		"boulder": return height < 1.40
		"gate", "canopy": return not sliding or height > 0.20
		"train", "cart": return true
	return false
