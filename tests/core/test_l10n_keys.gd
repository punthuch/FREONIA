## WP-V.16: every *_key in data/ (label_key, text_key, announce_key, freed_key, ...) must exist in
## data/content/localization/strings.csv with both Thai and English text, and keys must be unique.
extends SceneTree

const CSV := "res://data/content/localization/strings.csv"

var failures := 0
var keys := {}

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	var file := FileAccess.open(CSV, FileAccess.READ)
	check(file != null, "strings.csv opens")
	var header := file.get_csv_line()
	check(header.size() >= 3 and header[1] == "th" and header[2] == "en", "header keys,th,en")
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == 1 and line[0].is_empty(): continue
		check(line.size() >= 3, "row has th and en: " + str(line))
		if line.size() < 3: continue
		check(not keys.has(line[0]), "duplicate key " + line[0])
		check(not line[1].strip_edges().is_empty() and not line[2].strip_edges().is_empty(), "empty text for " + line[0])
		keys[line[0]] = true
	var used := {}
	_scan("res://data", used)
	check(used.size() > 10, "found keys in data (%d)" % used.size())
	for k in used:
		check(keys.has(k), "missing key %s (used in %s)" % [k, used[k]])
	print("L10n keys: %d in csv, %d used in data, failures: %d" % [keys.size(), used.size(), failures])
	quit(1 if failures else 0)

func _scan(dir: String, used: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
			check(data != null, "parse " + dir.path_join(f))
			_walk(data, dir.path_join(f), used)
	for d in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d), used)

func _walk(v: Variant, where: String, used: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			if str(k).ends_with("_key") and v[k] is String and not v[k].is_empty():
				used[v[k]] = where
			_walk(v[k], where, used)
	elif v is Array:
		for x in v: _walk(x, where, used)
