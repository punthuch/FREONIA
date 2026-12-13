## Progression read interface for SkillExecutor (WP-2.6). The future progression/class
## systems implement this; tests and scenes may subclass it. Read-only: no side effects.
class_name SkillProgression
extends RefCounted

func class_level() -> int:
	return 0

func mastery_level(_mastery_id: StringName) -> int:
	return 0
