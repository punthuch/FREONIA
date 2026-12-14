extends SceneTree

var suites: Array[String] = []
var failures: int = 0

func discover(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		push_error("Cannot open " + path)
		failures += 1
		return
	for file in directory.get_files():
		if file.match("test_*.gd"):
			suites.append(path.path_join(file))
	for child in directory.get_directories():
		if not directory.is_link(child):
			discover(path.path_join(child))

func _initialize() -> void:
	discover("res://tests")
	suites.sort()
	if suites.is_empty():
		push_error("No tests found")
		quit(1)
		return
	for suite in suites:
		# Each suite owns its SceneTree and may call quit().
		var output: Array = []
		# --fixed-fps 60: every frame is one 60 Hz physics tick, run as fast as the CPU allows,
		# so long soaks (WP-2.9: 18,000 ticks) finish in seconds and timing is deterministic.
		var args := PackedStringArray(["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "--script", suite])
		var status := OS.execute(OS.get_executable_path(), args, output, true)
		var log_text := "".join(output)
		print(suite, " exit ", status, "\n", log_text.strip_edges())
		if status != 0 or log_text.contains("ERROR:"):
			failures += 1
	print("Suites: %d, failures: %d" % [suites.size(), failures])
	quit(1 if failures else 0)
