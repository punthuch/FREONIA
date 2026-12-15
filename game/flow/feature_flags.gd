## WP-V.6: feature flags. Systems outside the M1 showcase stay in the code but are switched off by
## data/defs/flow/feature_flags.json (feature_flags@1). The file names a default profile; a launch
## argument `-- --flags=<profile>` picks another. Unknown flags are off.
##   skill_tree_preview    K panel with the other classes' trees (WP-4.2)
##   class_resource_cycle  F6 switches the player's class resource (WP-4.1 debug)
##   combat_debug_overlay  phase/poise readout shown on start (WP-2.8)
##   flow_skip             F9 skips a showcase step (V.1; judge mode builds on it)
##   test_room             main menu button to the owner's test room (walk, attack, clothes; 2026-12-15)
class_name FeatureFlags
extends RefCounted

const PATH := "res://data/defs/flow/feature_flags.json"

static var _profiles: Dictionary = {}
static var _profile: String = ""
static var _overrides: Dictionary = {}
static var _loaded := false


static func enabled(flag: StringName) -> bool:
	_ensure()
	if _overrides.has(flag):
		return bool(_overrides[flag])
	return bool(_profiles.get(_profile, {}).get(String(flag), false))


static func profile() -> String:
	_ensure()
	return _profile


## Switches to a profile from the file. False (and no change) for an unknown one.
static func set_profile(name: String) -> bool:
	_ensure()
	if not _profiles.has(name):
		return false
	_profile = name
	return true


## Forces one flag on or off until reset() (tests, judge mode).
static func set_override(flag: StringName, on: bool) -> void:
	_overrides[flag] = on


## Drops overrides and reloads the file and launch argument.
static func reset() -> void:
	_overrides.clear()
	_loaded = false
	_ensure()


## Validates a feature_flags@1 row: a default profile that exists, and boolean flags.
static func valid(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "feature_flags@1" or not row.get("profiles") is Dictionary:
		return false
	if not row.profiles.has(row.get("profile", "")):
		return false
	for p in row.profiles.values():
		if not p is Dictionary:
			return false
		for v in p.values():
			if not v is bool:
				return false
	return true


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if not valid(row):
		push_warning("FeatureFlags: %s missing or invalid; every flag is off" % PATH)
		_profiles = {}
		_profile = ""
		return
	_profiles = row.profiles
	_profile = row.profile
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--flags="):
			var want := arg.trim_prefix("--flags=")
			if _profiles.has(want):
				_profile = want
			else:
				push_warning("FeatureFlags: unknown profile '%s', keeping '%s'" % [want, _profile])
