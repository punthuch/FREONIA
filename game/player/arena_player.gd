## Capsule player: WP-2.2 locomotion + WP-2.8 jab via ActionStateMachine (same as dodge).
## Hitbox enabled only while ASM phase == active for jab (driven by action_id/phase_tick).
## WP-2.12: LMB is click_primary (move/target) via ClickToMove; jab stays on atk_a / request_punch.
extends PlayerController

const ACTION_PATH := "res://data/defs/actions/muay_punch_jab.json"

@onready var combat_actor: CombatActor = $CombatActor
@onready var hitbox: HitboxArea = $Hitbox

var _weapon_id: StringName = &"muay"
var _action_id: StringName = &"muay_punch_jab"
var _hitbox_size: Vector3 = Vector3(0.8, 1.0, 1.0)
var _hitbox_offset: Vector3 = Vector3(0.0, 1.0, 0.7)
var _punching: bool = false
## When ASM buffers a punch (late recovery), push combo family on the eventual windup.
var _pending_combo_family: StringName = &""
## Next hit uses combo result_skill when a combo just finished (LEAD WP-3.8 note; SCENE-only).
var _pending_resolve_skill: StringName = &""
var _asm_buffer_ticks: int = 12
## WP-2.14: one muay action per attack family (data/defs/actions, weapon muay). id -> family.
const ACTIONS_DIR := "res://data/defs/actions"
const ATTACK_FAMILIES: Array[StringName] = [&"atk_a", &"atk_b", &"atk_c", &"atk_d"]
var _attack_by_family := {}   # family -> {"id", "size", "offset"}
var _family_by_action := {}   # action id -> family
## C-01: skill and burst actions (family "skill"/"burst") -> {"size", "offset"}. Their hits resolve
## with the skill of the same id (data/defs/skills), started by SkillCaster.
const SKILL_FAMILIES: Array[StringName] = [&"skill", &"burst"]
var _skill_actions := {}
var _guard_was_held: bool = false
## Tests drive guard without Input (null = read the guard action).
var test_guard_held: Variant = null


func _ready() -> void:
	super._ready()
	collision_layer = PhysicsLayers.PLAYER_BODY
	collision_mask = PhysicsLayers.WORLD
	_load_action_def()
	_load_attack_actions()
	_load_buffer_ticks()
	_apply_hitbox_shape()
	hitbox.hit_hurtbox.connect(_on_hit_hurtbox)
	hitbox.set_window_active(false)
	if combat_actor != null and not combat_actor.action_phase_changed.is_connected(_on_attack_phase_changed):
		combat_actor.action_phase_changed.connect(_on_attack_phase_changed)
	if click_move != null:
		click_move.setup(self, _action_id)
		if click_move.has_signal("combo_finished") and not click_move.combo_finished.is_connected(_on_combo_finished):
			click_move.combo_finished.connect(_on_combo_finished)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_update_guard()
	_sync_hitbox_from_asm()


## Hold guard (docs/09): the press opens the perfect-parry window, release drops guard.
func _update_guard() -> void:
	if combat_actor == null:
		return
	var held: bool = bool(test_guard_held) if test_guard_held != null else (InputMap.has_action(&"guard") and Input.is_action_pressed(&"guard"))
	if held and not _guard_was_held:
		combat_actor.begin_guard()
	elif not held and _guard_was_held:
		combat_actor.end_guard()
	_guard_was_held = held


func is_guarding() -> bool:
	return combat_actor != null and combat_actor.is_guarding()


## Public entry for play and headless tests (one press → one ASM jab / one active window).
## LEAD PR #18: do not guard on phase!=idle — let ASM.start buffer/cancel. Notify combo only after start.
func request_punch() -> bool:
	return request_attack(&"atk_a")


## WP-2.14: start the muay action of an attack family (atk_a jab, atk_b teep, atk_c elbow,
## atk_d knee). Same ASM rules as the jab: combo is pushed only once the action starts.
func request_attack(family: StringName) -> bool:
	if combat_actor == null and not _bind_combat_actor():
		return false
	if get_dodge_phase() != &"idle" or not _attack_by_family.has(family):
		return false
	var action_id: StringName = _attack_by_family[family].id
	var phase_before: StringName = combat_actor.get_action_phase()
	var started: bool = combat_actor.start_action(action_id)
	if started:
		_pending_combo_family = &""
		_apply_attack_hitbox(action_id)
		_notify_combo_family(family)
		_punching = true
		return true
	# ASM buffers only in late recovery (left <= buffer_ticks). Arm pending only then.
	_pending_combo_family = &""
	if phase_before == &"recovery":
		var left: int = combat_actor.get_phase_length_ticks() - combat_actor.get_phase_tick()
		if left > 0 and left <= _asm_buffer_ticks:
			_pending_combo_family = family
	return false


## C-01: true when action_id is a skill or burst action this player can perform.
func is_skill_action(action_id: StringName) -> bool:
	return _skill_actions.has(action_id)


func get_phase() -> StringName:
	if combat_actor == null:
		return &"idle"
	var aid: StringName = combat_actor.get_current_action_id()
	var phase: StringName = combat_actor.get_action_phase()
	if _punching or _family_by_action.has(aid) or aid == _action_id or _skill_actions.has(aid):
		return phase
	return &"idle"


## ASM phase_tick during jab active (no scene physics counter).
func get_attack_active_ticks() -> int:
	if combat_actor == null:
		return 0
	if combat_actor.get_current_action_id() != _action_id:
		return 0
	if combat_actor.get_action_phase() != &"active":
		return 0
	return combat_actor.get_phase_tick()


func is_hitbox_monitoring() -> bool:
	return hitbox != null and hitbox.monitoring


func _sync_hitbox_from_asm() -> void:
	if combat_actor == null or hitbox == null:
		return
	var aid: StringName = combat_actor.get_current_action_id()
	var phase: StringName = combat_actor.get_action_phase()
	var is_attack := aid == _action_id or _family_by_action.has(aid) or _skill_actions.has(aid)
	var want := is_attack and phase == &"active"
	if hitbox.monitoring != want:
		hitbox.set_window_active(want)
	_punching = is_attack and phase != &"idle"


func _on_attack_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName) -> void:
	if combat_actor != null and actor_id != combat_actor.actor_id:
		return
	if action_id == _dodge_id:
		return
	if action_id == _action_id or _family_by_action.has(action_id) or _skill_actions.has(action_id):
		if phase == &"windup":
			_apply_attack_hitbox(action_id)
		if phase == &"idle":
			# A finisher that whiffs must not tag the next jab (LEAD follow-up on #18).
			_pending_resolve_skill = &""
		if phase == &"windup" and _pending_combo_family != &"":
			_notify_combo_family(_pending_combo_family)
			_pending_combo_family = &""
		_punching = phase != &"idle"
		hitbox.set_window_active(phase == &"active")


func _notify_combo_family(family: StringName) -> void:
	if click_move != null:
		click_move.notify_manual_family(family)


func _on_combo_finished(combo_id: StringName, result_skill: StringName) -> void:
	if result_skill != &"":
		_pending_resolve_skill = result_skill
	# WP-2.10: relay to CombatBus so the HUD (and class resources) hear combos.
	var bus := combat_actor.find_combat_bus() if combat_actor != null else null
	if bus != null:
		bus.combo_triggered.emit(combat_actor.actor_id, combo_id)


func _on_hit_hurtbox(hurtbox: Area3D) -> void:
	var defender := _find_combat_actor(hurtbox)
	if defender == null:
		return
	# Damage only via CombatResolver through CombatActor — never scene-side formulas.
	var current := combat_actor.get_current_action_id()
	if _skill_actions.has(current):
		# C-01: a skill or burst hits every target in its window with its own numbers.
		combat_actor.resolve_against(defender, _weapon_id, current)
		return
	var skill: StringName = _pending_resolve_skill if _pending_resolve_skill != &"" else &"basic"
	_pending_resolve_skill = &""
	combat_actor.resolve_against(defender, _weapon_id, skill)


func _find_combat_actor(from_node: Node) -> CombatActor:
	var n: Node = from_node
	while n != null:
		var actor := n.get_node_or_null("CombatActor") as CombatActor
		if actor != null:
			return actor
		if n is CombatActor:
			return n as CombatActor
		n = n.get_parent()
	return null


func _load_action_def() -> void:
	if not FileAccess.file_exists(ACTION_PATH):
		push_error("Missing action def: " + ACTION_PATH)
		return
	var text := FileAccess.get_file_as_string(ACTION_PATH)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Invalid action JSON: " + ACTION_PATH)
		return
	var d: Dictionary = data
	_action_id = StringName(str(d.get("id", "muay_punch_jab")))
	_weapon_id = StringName(str(d.get("weapon", "muay")))
	var hit: Variant = d.get("hitbox", {})
	if typeof(hit) == TYPE_DICTIONARY:
		var h: Dictionary = hit
		var size_v: Variant = h.get("size", [0.8, 1.0, 1.0])
		var off_v: Variant = h.get("offset", [0.0, 1.0, 0.7])
		if typeof(size_v) == TYPE_ARRAY and size_v.size() >= 3:
			_hitbox_size = Vector3(float(size_v[0]), float(size_v[1]), float(size_v[2]))
		if typeof(off_v) == TYPE_ARRAY and off_v.size() >= 3:
			_hitbox_offset = Vector3(float(off_v[0]), float(off_v[1]), float(off_v[2]))


func _load_attack_actions() -> void:
	for file in DirAccess.get_files_at(ACTIONS_DIR):
		if not file.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACTIONS_DIR.path_join(file)))
		if typeof(d) != TYPE_DICTIONARY or d.get("weapon") != String(_weapon_id):
			continue
		var family := StringName(str(d.get("family", "")))
		if SKILL_FAMILIES.has(family):
			var shit: Dictionary = d.get("hitbox", {})
			var ssize: Array = shit.get("size", [0.8, 1.0, 1.0])
			var soff: Array = shit.get("offset", [0.0, 1.0, 0.7])
			_skill_actions[StringName(str(d.id))] = {
				"size": Vector3(float(ssize[0]), float(ssize[1]), float(ssize[2])),
				"offset": Vector3(float(soff[0]), float(soff[1]), float(soff[2])),
			}
			continue
		if not ATTACK_FAMILIES.has(family) or _attack_by_family.has(family) and family != &"atk_a":
			continue
		if family == &"atk_a" and StringName(str(d.id)) != _action_id:
			continue
		var hit: Dictionary = d.get("hitbox", {})
		var size_v: Array = hit.get("size", [0.8, 1.0, 1.0])
		var off_v: Array = hit.get("offset", [0.0, 1.0, 0.7])
		_attack_by_family[family] = {
			"id": StringName(str(d.id)),
			"size": Vector3(float(size_v[0]), float(size_v[1]), float(size_v[2])),
			"offset": Vector3(float(off_v[0]), float(off_v[1]), float(off_v[2])),
		}
		_family_by_action[StringName(str(d.id))] = family


func _apply_attack_hitbox(action_id: StringName) -> void:
	if hitbox == null:
		return
	var row: Dictionary
	if _skill_actions.has(action_id):
		row = _skill_actions[action_id]
	else:
		var family: StringName = _family_by_action.get(action_id, &"")
		if family == &"":
			return
		row = _attack_by_family[family]
	hitbox.position = row.offset
	var shape_node := hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null and (shape_node.shape == null or not (shape_node.shape is BoxShape3D) or (shape_node.shape as BoxShape3D).size != row.size):
		var box := BoxShape3D.new()
		box.size = row.size
		shape_node.shape = box


func _load_buffer_ticks() -> void:
	var path := "res://data/defs/rules/combat_rules.json"
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) == TYPE_DICTIONARY:
		_asm_buffer_ticks = int((data as Dictionary).get("buffer_ticks", 12))


func _apply_hitbox_shape() -> void:
	hitbox.position = _hitbox_offset
	var shape_node := hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return
	var box := BoxShape3D.new()
	box.size = _hitbox_size
	shape_node.shape = box
