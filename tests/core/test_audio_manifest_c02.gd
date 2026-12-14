## C-02: every audio file has a manifest row with an allowed license; sfx.json ids point at real files;
## the bus layout has Music, SFX and Voice; every skill_fx row is valid and names known sounds.
extends SceneTree

var _failed := false

func _initialize() -> void:
	var manifest := FileAccess.get_file_as_string("res://assets/audio/AUDIO_MANIFEST.md")
	var rows := {}
	for line in manifest.split("\n"):
		var cells := line.split("|")
		if cells.size() >= 7 and cells[2].strip_edges().begins_with("assets/audio/"):
			rows[cells[2].strip_edges()] = cells[6].strip_edges()
	var files: Array = []
	_walk("res://assets/audio", files)
	if files.is_empty(): _fail("no audio files found")
	for f in files:
		var rel: String = f.trim_prefix("res://")
		if not rows.has(rel): _fail("no manifest row for " + rel)
		elif not rows[rel] in ["CC0", "owner"]: _fail("license not CC0/owner for %s: %s" % [rel, rows[rel]])
	var sfx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/feel/sfx.json"))
	for id in sfx.sounds:
		if not FileAccess.file_exists(sfx.sounds[id]): _fail("sfx %s missing file %s" % [id, sfx.sounds[id]])
	for bus in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bus) < 0: _fail("audio bus missing: " + bus)
	if AudioServer.get_bus_index(String(sfx.bus)) < 0: _fail("sfx.json bus not in layout")
	var count := 0
	for file in DirAccess.get_files_at("res://data/defs/skill_fx"):
		if not file.ends_with(".json"): continue
		var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/defs/skill_fx/" + file))
		var why := SkillFxPlayer.valid_fx(row)
		if why != "": _fail("%s invalid: %s" % [file, why])
		if row.id + ".json" != file: _fail("%s id does not match file" % file)
		for trigger in row.on:
			for cue in row.on[trigger]:
				if cue.type == "sfx" and not sfx.sounds.has(cue.sound): _fail("%s uses unknown sound %s" % [file, cue.sound])
		count += 1
	if count < 13: _fail("expected fx for 4 families, 4 combos, 4 skills and the burst; got %d" % count)
	if SkillFxPlayer.valid_fx({"schema": "skill_fx@1", "id": "x", "tier": "light", "on": {"hit": [{"type": "time_scale", "scale": 0.2, "real_sec": 2.0}]}}) == "":
		_fail("over-long slow motion accepted")
	if _failed:
		print("C-02 audio/fx data tests FAILED")
		quit(1)
	else:
		print("C-02 audio/fx data tests passed")
		quit(0)

func _walk(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in ["wav", "ogg", "mp3"]: out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir): _walk(dir.path_join(d), out)

func _fail(msg: String) -> void:
	_failed = true
	push_error(msg)
	print("FAIL: " + msg)
