## Contract (docs/13). Owner: LEAD. Change only via a "contract:" PR.
class_name CombatContext
extends RefCounted

var attacker_id: StringName = &""
var defender_id: StringName = &""
var attacker_attrs: Dictionary = {}
var defender_attrs: Dictionary = {}
var defender_armor: int = 0
var defender_barrier: int = 0
var weapon_id: StringName = &"muay"
var skill_id: StringName = &"basic"
var mastery: int = 0
var quality_hint: StringName = &"normal"
var defense_state: StringName = &"none"
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var assisted: bool = false
var defender_in_break: bool = false
## Contract (Q-11, LEAD 2026-12-14): attacker-side damage buffs (e.g. wai khru). Multiplies raw damage with the
## other multipliers, before ADR-003 rounding and before barrier. Must be finite and >= 0, else resolve() is null.
var attacker_damage_mult: float = 1.0
## Contract (WP-4.E, LEAD 2026-12-14): the defender's element (docs/03 list) and type resistances
## {damage_type: r}; r is clamped to the rules' range (draft -0.5..0.9). Unknown element or a
## non-numeric r makes resolve() return null.
var defender_element: StringName = &"neutral"
var defender_resist: Dictionary = {}
