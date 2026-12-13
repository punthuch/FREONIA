## Character level + EXP (WP-3.1, SYS_PROGRESSION). Level-ups feed CharacterAttributes.set_level,
## which grants attribute points per docs/02. Class levels use LevelTrack with the "class" curve (WP-3.2).
class_name CharacterProgression
extends RefCounted

signal leveled_up(level: int)

const AttributeRules = preload("res://core/attributes/attribute_rules.gd")

var track := LevelTrack.new()
var _attrs: RefCounted   # core/attributes/character_attributes.gd (no class_name)

## Starts from the attributes' current level with 0 EXP (or from load_data).
func setup(attrs: RefCounted, rules: Dictionary) -> bool:
	if _attrs != null or attrs == null or not attrs.has_method("set_level") or rules.get("schema") != "exp_rules@1": return false
	if not track.configure(rules.get("character", {}), attrs.level(), 0): return false
	if track.max_level != AttributeRules.MAX_LEVEL: return false
	_attrs = attrs
	track.leveled_up.connect(_on_track_level)
	return true

func _on_track_level(lv: int) -> void:
	leveled_up.emit(lv)

func level() -> int:
	return track.level

## Returns levels gained; attributes move to the new level once at the end.
func add_exp(amount: int) -> int:
	if _attrs == null: return 0
	var gained := track.add_exp(amount)
	if gained > 0: _attrs.set_level(track.level)
	return gained

## SaveGame v2 block "progression": {"level", "exp"}.
func save_data() -> Dictionary:
	return track.save_data()

## Atomic. Level must match the attributes' saved level (SaveGame loads attributes first).
func load_data(data: Dictionary) -> bool:
	if _attrs == null: return false
	for key in ["level", "exp"]:
		var value: Variant = data.get(key)
		if not WeaponDef.numeric(value) or floor(value) != value: return false
	if int(data.level) != _attrs.level(): return false
	var next := LevelTrack.new()
	var curve := {"max_level": track.max_level, "base": track._base, "exponent": track._exponent}
	if not next.configure(curve, int(data.level), int(data.exp)): return false
	track.level = next.level
	track.points = next.points
	return true
