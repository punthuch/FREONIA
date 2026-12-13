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
