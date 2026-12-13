## Scene bridge to core combat contracts. Never computes damage locally.
class_name CombatActor
extends Node

const CharacterAttributesScript = preload("res://core/attributes/character_attributes.gd")

@export var actor_id: StringName = &"actor"

var attributes: RefCounted

signal combat_resolved(event: CombatEvent)


func _ready() -> void:
	if attributes == null:
		attributes = CharacterAttributesScript.new()


func snapshot_attrs() -> Dictionary:
	if attributes != null and attributes.has_method("snapshot"):
		return attributes.snapshot()
	return {}


## Builds CombatContext and calls resolver stub (WP-1.3 real resolver not merged yet).
func resolve_against(defender: CombatActor, weapon_id: StringName = &"muay") -> CombatResult:
	var ctx := CombatContext.new()
	ctx.attacker_id = actor_id
	ctx.defender_id = defender.actor_id
	ctx.attacker_attrs = snapshot_attrs()
	ctx.defender_attrs = defender.snapshot_attrs()
	ctx.weapon_id = weapon_id
	ctx.skill_id = &"basic"
	ctx.quality_hint = &"normal"
	ctx.defense_state = &"none"
	ctx.rng = RandomNumberGenerator.new()
	ctx.rng.seed = 1
	ctx.assisted = false

	var result := _call_resolver(ctx)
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
	# WP-1.3 CombatResolver not merged yet — use contract stub (docs/13 / handoff).
	return CombatResolverStub.resolve(ctx, null)


func find_combat_bus() -> Node:
	var autoload := get_node_or_null("/root/CombatBus")
	if autoload != null:
		return autoload
	var nodes := get_tree().get_nodes_in_group(&"combat_bus")
	if not nodes.is_empty():
		return nodes[0]
	return null
