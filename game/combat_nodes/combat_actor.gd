## Scene bridge to core combat contracts. Never computes damage locally.
class_name CombatActor
extends Node

const CharacterAttributesScript = preload("res://core/attributes/character_attributes.gd")
const DerivedStats = preload("res://core/attributes/derived_stats.gd")

@export var actor_id: StringName = &"actor"

var attributes: RefCounted
var _defs: DefRegistry

signal combat_resolved(event: CombatEvent)


func _ready() -> void:
	if attributes == null:
		attributes = CharacterAttributesScript.new()
	_defs = DefRegistry.new()
	if not _defs.load_defs():
		push_error("CombatActor: DefRegistry.load_defs failed")


func snapshot_attrs() -> Dictionary:
	if attributes != null and attributes.has_method("snapshot"):
		return attributes.snapshot()
	return {}


## Builds CombatContext and calls CombatResolver (WP-1.5b).
func resolve_against(defender: CombatActor, weapon_id: StringName = &"muay") -> CombatResult:
	var ctx := CombatContext.new()
	ctx.attacker_id = actor_id
	ctx.defender_id = defender.actor_id
	ctx.attacker_attrs = snapshot_attrs()
	ctx.defender_attrs = defender.snapshot_attrs()
	ctx.defender_armor = _derived_armor(ctx.defender_attrs)
	ctx.weapon_id = weapon_id
	ctx.skill_id = &"basic"
	ctx.quality_hint = &"normal"
	ctx.defense_state = &"none"
	ctx.rng = RandomNumberGenerator.new()
	ctx.rng.seed = 1
	ctx.assisted = false

	var result := _call_resolver(ctx)
	if result == null:
		push_error("CombatResolver.resolve returned null")
		return null

	var event := CombatEvent.new()
	event.tick = Time.get_ticks_msec()
	event.context = ctx
	event.result = result

	print(
		"CombatResult attacker=%s defender=%s hit=%s damage=%d quality=%s parried=%s components=%s"
		% [
			str(ctx.attacker_id),
			str(ctx.defender_id),
			str(result.hit),
			result.damage,
			str(result.quality),
			str(result.parried),
			str(result.components),
		]
	)

	combat_resolved.emit(event)
	var bus := find_combat_bus()
	if bus != null:
		bus.combat_event.emit(event)
	return result


func _call_resolver(ctx: CombatContext) -> CombatResult:
	if _defs == null:
		_defs = DefRegistry.new()
		if not _defs.load_defs():
			return null
	return CombatResolver.resolve(ctx, _defs)


func _derived_armor(attrs: Dictionary) -> int:
	if attrs.is_empty():
		return 0
	var derived: Dictionary = DerivedStats.calculate(attrs)
	return int(derived.get("armor", 0))


func find_combat_bus() -> Node:
	return get_node_or_null("/root/CombatBus")
