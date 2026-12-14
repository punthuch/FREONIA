## Scene bridge to core combat contracts. Never computes damage locally.
## Owns CharacterAttributes, ActorResources, ActionStateMachine, PoiseTracker (docs/13).
class_name CombatActor
extends Node

const CharacterAttributesScript = preload("res://core/attributes/character_attributes.gd")
const DerivedStats = preload("res://core/attributes/derived_stats.gd")
const ActorResourcesScript = preload("res://core/resources/actor_resources.gd")
const ActionStateMachineScript = preload("res://core/actions/action_state_machine.gd")
const PoiseTrackerScript = preload("res://core/combat/poise_tracker.gd")
const Rounding = preload("res://core/math/rounding.gd")

const ACTIONS_DIR := "res://data/defs/actions"
const COMBAT_RULES_PATH := "res://data/defs/rules/combat_rules.json"

@export var actor_id: StringName = &"actor"
## WP-2.8.1: per-actor RNG. 0 → hash(actor_id). Seeded once; advances across resolves.
@export var rng_seed: int = 0

var attributes: RefCounted
var resources: RefCounted
var action_machine: RefCounted
var poise: RefCounted
var _defs: DefRegistry
var _systems_ready: bool = false
var _rules: Dictionary = {}
var _current_action_id: StringName = &""
var _rng: RandomNumberGenerator
var _action_hz: float = 60.0
var _hit_stop_sec: float = 0.06
## Guard / perfect parry (docs/09): hold guard = x0.6 for STA per block; a guard press opens a
## parry window (draft 0.15 s) in which parryable hits deal 0. Numbers from combat_rules.
var _guard_held: bool = false
var _parry_until_frame: int = -1
var _parry_window_ticks: int = 9
var _guard_sta_per_block: int = 10
## WP-V.3: when true, hits resolved against this actor take result.damage off its HP. Off by default:
## the training camp only shows numbers. Boss fights and the field turn it on.
@export var takes_damage: bool = false
## Optional (amount: int) -> int applied before HP is taken (a boss clamps HP at a chain threshold).
var damage_filter: Callable
## Optional (ctx: CombatContext) -> void applied to this actor's outgoing hits before they resolve
## (BossDirector.apply_to for phase and enrage damage).
var context_hook: Callable
## True while a boss changes phase: hits land but never reduce poise.
var poise_immune: bool = false

signal combat_resolved(event: CombatEvent)
## Relayed from ActionStateMachine via CombatBus (same signature).
signal action_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName)
signal poise_broken(actor_id: StringName)


func _ready() -> void:
	if attributes == null:
		attributes = CharacterAttributesScript.new()
	_defs = DefRegistry.new()
	if not _defs.load_defs():
		push_error("CombatActor: DefRegistry.load_defs failed")
	ensure_action_systems()


## Sets up ActorResources + ActionStateMachine + PoiseTracker once. Safe after add_child.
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
	_rules = rules
	_action_hz = float(_rules.get("action_hz", 60))
	_hit_stop_sec = float(_rules.get("hit_stop_sec", 0.06))
	_parry_window_ticks = maxi(1, roundi(float(_rules.get("parry_window_sec", 0.15)) * _action_hz))
	_guard_sta_per_block = maxi(0, int(_rules.get("guard_sta_per_block", 10)))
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
	poise = PoiseTrackerScript.new()
	if not poise.configure(actor_id, snapshot_attrs(), rules):
		push_error("CombatActor: PoiseTracker.configure failed")
		return false
	if not poise.broken.is_connected(_on_poise_broken):
		poise.broken.connect(_on_poise_broken)
	if not bus.action_phase_changed.is_connected(_on_bus_action_phase_changed):
		bus.action_phase_changed.connect(_on_bus_action_phase_changed)
	_systems_ready = true
	return true


## Guard press: starts holding guard and opens the perfect-parry window. Refused mid-action.
func begin_guard() -> bool:
	if not ensure_action_systems() or get_action_phase() != &"idle":
		return false
	if not _guard_held:
		_parry_until_frame = Engine.get_physics_frames() + _parry_window_ticks
	_guard_held = true
	return true


func end_guard() -> void:
	_guard_held = false


func is_guarding() -> bool:
	return _guard_held


func in_parry_window() -> bool:
	return Engine.get_physics_frames() <= _parry_until_frame


## Defense state for a hit landing now (CombatContext.defense_state). Guard spends STA per
## block; with too little STA the guard drops and the hit lands unguarded.
func defense_state_for_hit() -> StringName:
	if in_parry_window():
		return &"parry_window"
	if not _guard_held:
		return &"none"
	if _guard_sta_per_block > 0 and (resources == null or not resources.spend(&"sta", _guard_sta_per_block)):
		_guard_held = false
		return &"none"
	return &"guard"


## WP-2.10: announce current HP/MP/STA on CombatBus.resource_changed so a HUD created after
## this actor can show full bars before the first change. Returns false if systems are not ready.
func publish_resources() -> bool:
	if not ensure_action_systems():
		return false
	var bus := find_combat_bus()
	if bus == null:
		return false
	for key in [&"hp", &"mp", &"sta"]:
		bus.resource_changed.emit(actor_id, key, resources.current(key), resources.maximum(key))
	return true


func start_action(action_id: StringName) -> bool:
	if not ensure_action_systems():
		return false
	var started := bool(action_machine.start(action_id))
	if started:
		_guard_held = false   # acting drops guard
	return started


## Rebuild ASM/resources/poise after attribute modifiers change (WP-2.9 enemy defs).
func rebuild_action_systems() -> bool:
	var bus := find_combat_bus()
	if bus != null and bus.action_phase_changed.is_connected(_on_bus_action_phase_changed):
		bus.action_phase_changed.disconnect(_on_bus_action_phase_changed)
	if poise != null and poise.broken.is_connected(_on_poise_broken):
		poise.broken.disconnect(_on_poise_broken)
	action_machine = null
	resources = null
	poise = null
	_systems_ready = false
	_current_action_id = &""
	return ensure_action_systems()


func tick_actions(delta: float) -> void:
	if not _systems_ready:
		return
	# STA regen + ASM share the same physics step (WP-2.2 follow-up / WP-2.8).
	if resources != null:
		resources.tick(delta)
	if action_machine != null:
		action_machine.tick(delta)
	if poise != null:
		poise.tick(delta)


func get_action_phase() -> StringName:
	if action_machine == null:
		return &"idle"
	return action_machine.phase()


func get_current_action_id() -> StringName:
	if action_machine != null and action_machine.has_method("action_id"):
		return action_machine.action_id() as StringName
	return _current_action_id


## contract WP-2.8: ASM phase_tick (0 on enter / idle).
func get_phase_tick() -> int:
	if action_machine == null or not action_machine.has_method("phase_tick"):
		return 0
	return int(action_machine.phase_tick())


## contract WP-2.8: ASM phase_length_ticks (0 while idle).
func get_phase_length_ticks() -> int:
	if action_machine == null or not action_machine.has_method("phase_length_ticks"):
		return 0
	return int(action_machine.phase_length_ticks())


func get_action_hz() -> float:
	return _action_hz


func get_hit_stop_sec() -> float:
	return _hit_stop_sec


func get_sta() -> int:
	if resources == null:
		return 0
	return int(resources.current(&"sta"))


func get_poise_current() -> int:
	if poise == null:
		return 0
	return int(poise.current)


func get_poise_maximum() -> int:
	if poise == null:
		return 0
	return int(poise.maximum)


func is_in_break() -> bool:
	if poise == null:
		return false
	return bool(poise.in_break())


## Test helper: drain STA via real resource spend (prefer action costs in play).
func spend_sta_for_test(amount: int) -> bool:
	if resources == null:
		return false
	return bool(resources.spend(&"sta", amount))


func snapshot_attrs() -> Dictionary:
	if attributes != null and attributes.has_method("snapshot"):
		return attributes.snapshot()
	return {}


## Builds CombatContext and calls CombatResolver (WP-1.5b). Sets defender_in_break from PoiseTracker.
## skill_id defaults to basic; SCENE passes combo result_skill for finishing hits (LEAD WP-3.8 note).
## WP-2.8.1: uses per-actor RNG seeded once; event.tick from Engine.get_physics_frames().
func resolve_against(
	defender: CombatActor,
	weapon_id: StringName = &"muay",
	skill_id: StringName = &"basic"
) -> CombatResult:
	if defender != null:
		defender.ensure_action_systems()
	var ctx := CombatContext.new()
	ctx.attacker_id = actor_id
	ctx.defender_id = defender.actor_id
	ctx.attacker_attrs = snapshot_attrs()
	ctx.defender_attrs = defender.snapshot_attrs()
	ctx.defender_armor = _derived_armor(ctx.defender_attrs)
	ctx.weapon_id = weapon_id
	ctx.skill_id = skill_id if skill_id != &"" else &"basic"
	ctx.quality_hint = &"normal"
	ctx.defense_state = defender.defense_state_for_hit()
	ctx.rng = _ensure_rng()
	ctx.assisted = false
	ctx.defender_in_break = defender.is_in_break()
	if context_hook.is_valid():
		context_hook.call(ctx)

	var result := _call_resolver(ctx)
	if result == null:
		push_error("CombatResolver.resolve returned null")
		return null

	if defender.poise != null and not defender.poise_immune:
		defender.poise.apply(result)
	if defender.takes_damage and result.hit and result.damage > 0:
		defender.receive_damage(result.damage)

	var event := CombatEvent.new()
	event.tick = Engine.get_physics_frames()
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


## Takes `amount` HP (after damage_filter) when takes_damage is on. Returns the HP actually taken.
func receive_damage(amount: int) -> int:
	if not takes_damage or resources == null or resources.dead or amount <= 0:
		return 0
	var take := amount
	if damage_filter.is_valid():
		take = clampi(int(damage_filter.call(amount)), 0, amount)
	if take > 0:
		resources.take_damage(take)
	return take


## WP-2.8.1: one RNG per actor, seeded once.
func _ensure_rng() -> RandomNumberGenerator:
	if _rng != null:
		return _rng
	_rng = RandomNumberGenerator.new()
	var seed_value: int = rng_seed
	if seed_value == 0:
		seed_value = int(hash(actor_id))
	_rng.seed = seed_value
	return _rng


## Test seam: reset per-actor RNG to the configured seed (or hash(actor_id) when 0).
func reset_rng_for_test() -> void:
	_rng = null
	_ensure_rng()


func _on_poise_broken(id: StringName) -> void:
	poise_broken.emit(id)
	var bus := find_combat_bus()
	if bus != null and bus.has_signal("poise_broken"):
		bus.poise_broken.emit(id)


func _on_bus_action_phase_changed(id: StringName, action_id: StringName, phase: StringName) -> void:
	if id != actor_id:
		return
	_current_action_id = &"" if phase == &"idle" else action_id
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
