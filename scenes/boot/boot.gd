extends Node


func _ready() -> void:
	var info: Dictionary = Engine.get_version_info()
	var version_str: String = "%d.%d.%d-%s" % [
		int(info.get("major", 0)),
		int(info.get("minor", 0)),
		int(info.get("patch", 0)),
		str(info.get("status", "unknown")),
	]
	print("The Legend of the Unbound — boot")
	print("Godot version: ", version_str)
	print("Engine.get_version_info(): ", info)
