extends SceneTree

func _initialize() -> void:
	var file := FileAccess.open("res://assets/GODOT-LICENSE.txt", FileAccess.WRITE)
	file.store_string("Godot Engine — https://godotengine.org\n\n" + Engine.get_license_text() + "\n\nThird-party notices:\n")
	for component in Engine.get_copyright_info():
		file.store_string("\n" + component.name + "\n")
		for part in component.parts:
			for notice in part.copyright: file.store_string(notice + "\n")
			file.store_string("License: " + part.license + "\n")
	var licenses := Engine.get_license_info()
	for name in licenses:
		file.store_string("\n\n" + name + "\n" + licenses[name])
	file.close()
	print("Bundled Godot and dependency license notices.")
	quit()
