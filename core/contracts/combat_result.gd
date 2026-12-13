## Contract (docs/13). Owner: LEAD. Change only via a "contract:" PR.
class_name CombatResult
extends RefCounted

var hit: bool = false
var damage: int = 0
var barrier_absorbed: int = 0
var quality: StringName = &"normal"
var poise_damage: int = 0
var broke_poise: bool = false
var parried: bool = false
var components: Array[Dictionary] = []
