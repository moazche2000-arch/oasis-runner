extends Node3D

const Art = preload("res://scripts/art.gd")
var kind := "coin"
var lane := 1
var used := false
var passed := false
var half_length := 0.4
var spin: Node3D
var phase := 0.0
var base_height := 1.15

func setup(type: String, track: int, z: float) -> void:
	kind = type
	lane = track
	position = Vector3((lane - 1) * 3.0, 0, z)
	phase = randf() * TAU
	match kind:
		"coin":
			spin = Node3D.new()
			add_child(spin)
			var coin := Art.cylinder(spin, Vector3.ZERO, 0.29, 0.07, "efbd60")
			coin.rotation.x = PI / 2
			coin.material_override.metallic = 0.45
			coin.material_override.roughness = 0.30
			Art.ring(spin, 0.31, 0.035, "ffdc8a")
			Art.sign_text(spin, "و", Vector3(0, 0.01, 0.055), Color("fff0ae"), 35)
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
func animate(delta: float, time: float) -> void:
	if spin:
		spin.rotation.y += delta * (2.8 if kind == "coin" else 1.2)
		spin.position.y = base_height + sin(time * 3.5 + phase) * 0.12

func is_obstacle() -> bool:
	return kind in ["barrier", "gate", "train"]

func hits(height: float, sliding: bool) -> bool:
	match kind:
		"barrier": return height < 1.30
		"gate": return not sliding or height > 0.20
		"train": return true
	return false
