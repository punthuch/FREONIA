## Scene bridge to core combat contracts. Never computes damage locally.
## Owns CharacterAttributes, ActorResources, and ActionStateMachine (docs/13).
class_name CombatActor
extends Node

const CharacterAttributesScript = preload("res://core/attributes/character_attributes.gd")
const DerivedStats = preload("res://core/attributes/derived_stats.gd")
const ActorResourcesScript = preload("res://core/resources/actor_resources.gd")
const ActionStateMachineScript = preload("res://core/actions/action_state_machine.gd")
const Rounding = preload("res://core/math/rounding.gd")

const ACTIONS_DIR := "res://data/defs/actions"
const COMBAT_RULES_PATH := "res://data/defs/rules/combat_rules.json"

@export var actor_id: StringName = &"actor"

var attributes: RefCounted
var resources: RefCounted
var action_machine: RefCounted
var _defs: DefRegistry
var _systems_ready: bool = false

signal combat_resolved(event: CombatEvent)
## Relayed from ActionStateMachine via CombatBus (same signature).
signal action_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName)


func _ready() -> void:
	if attributes == null:
		attributes = CharacterAttributesScript.new()
	_defs = DefRegistry.new()
	if not _defs.load_defs():
		push_error("CombatActor: DefRegistry.load_defs failed")
	ensure_action_systems()


## Sets up ActorResources + ActionStateMachine once. Safe to call from tests after add_child.
func ensure_action_systems() -> bool:
	if _systems_ready:
		return true
	if attributes == null:
		attributes = CharacterAttributesScript.new()
	var bus := find_combat_bus()
	if bus == null:
		push_error("CombatActor: CombatBus missing for action systems")
		return false
	var rules: Variant = JSON.parse_string(FileAccess.get_file_as_string(COMBAT_RULES_PATH))
	if typeof(rules) != TYPE_DICTIONARY:
		push_error("CombatActor: invalid combat_rules.json")
		return false
	var derived: Dictionary = DerivedStats.calculate(snapshot_attrs())
	resources = ActorResourcesScript.new()
	if not resources.setup(
		actor_id,
		{
			"max_hp": int(derived.get("max_hp", 0)),
			"max_mp": int(derived.get("max_mp", 0)),
			"max_stamina": int(derived.get("max_stamina", 0)),
		},
		rules,
		bus
	):
		push_error("CombatActor: ActorResources.setup failed")
		return false
	var rows: Array = _load_action_rows()
	if rows.is_empty():
		push_error("CombatActor: no action@2 defs loaded")
		return false
	action_machine = ActionStateMachineScript.new()
	if not action_machine.setup(actor_id, resources, bus, rules, rows):
		push_error("CombatActor: ActionStateMachine.setup failed")
		return false
	if not bus.action_phase_changed.is_connected(_on_bus_action_phase_changed):
		bus.action_phase_changed.connect(_on_bus_action_phase_changed)
	_systems_ready = true
	return true


func start_action(action_id: StringName) -> bool:
	if not ensure_action_systems():
		return false
	return bool(action_machine.start(action_id))


func tick_actions(delta: float) -> void:
	if not _systems_ready or action_machine == null:
		return
	action_machine.tick(delta)


func get_action_phase() -> StringName:
	if action_machine == null:
		return &"idle"
	return action_machine.phase()


func get_sta() -> int:
	if resources == null:
		return 0
	return int(resources.current(&"sta"))


func spend_sta_for_test(amount: int) -> bool:
	if resources == null:
		return false
	return bool(resources.spend(&"sta", amount))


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


func _on_bus_action_phase_changed(id: StringName, action_id: StringName, phase: StringName) -> void:
	if id != actor_id:
		return
	action_phase_changed.emit(id, action_id, phase)


func _load_action_rows() -> Array:
	var rows: Array = []
	if not DirAccess.dir_exists_absolute(ACTIONS_DIR):
		return rows
	for file in DirAccess.get_files_at(ACTIONS_DIR):
		if not file.ends_with(".json"):
			continue
		var path := ACTIONS_DIR.path_join(file)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) == TYPE_DICTIONARY and data.get("schema") == "action@2":
			rows.append(data)
	return rows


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
