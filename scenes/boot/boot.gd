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
	# WP-V.1: start the showcase flow at the title menu.
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		flow.call_deferred("go_to", &"menu")
