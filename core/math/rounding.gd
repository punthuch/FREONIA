extends RefCounted

## ADR-003. Godot roundi resolves half steps away from zero.
static func round_away(value: float) -> int:
	return roundi(value)
