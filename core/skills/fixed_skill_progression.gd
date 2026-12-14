## C-01: SkillProgression with fixed values from data (skill_set@1 "progression"), used by the M1
## showcase until C-04 wires the real class level and mastery. Pure, read-only after setup.
class_name FixedSkillProgression
extends SkillProgression

var _class_level := 0
var _mastery := {}

## row: {"class_level": int >= 0, "mastery": {mastery_id: 0..100}}. False (and unchanged) when invalid.
func setup(row: Variant) -> bool:
	if not row is Dictionary: return false
	var level: Variant = row.get("class_level")
	if not _whole(level) or not row.get("mastery", {}) is Dictionary: return false
	var mastery := {}
	for key in row.get("mastery", {}):
		var value: Variant = row.mastery[key]
		if not key is String or not _whole(value) or value > 100: return false
		mastery[StringName(key)] = int(value)
	_class_level = int(level)
	_mastery = mastery
	return true

func class_level() -> int:
	return _class_level

func mastery_level(mastery_id: StringName) -> int:
	return _mastery.get(mastery_id, 0)

static func _whole(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(v) and v >= 0 and floor(v) == v
