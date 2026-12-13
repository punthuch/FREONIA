## Auto-attack logic (WP-2.13, docs/09). While engaged and the target is alive and in range,
## starts the family-A action each time the FSM is idle and feeds atk_a into the shared
## ComboResolver, so auto hits count toward combos (auto A, A + manual D = A,A,D).
## Stops on target death, out of range, or any other player command. Pure RefCounted:
## the scene supplies time, liveness and range each physics tick.
class_name AutoAttack
extends RefCounted

const FAMILY := &"atk_a"

signal stopped(reason: StringName)

var target_id: StringName = &""
var _fsm: Object
var _combo: ComboResolver
var _action: StringName = &""

## fsm needs start(id) -> bool and phase() -> StringName (ActionStateMachine).
## action_id is the actor's family-A action (e.g. muay_punch_jab).
func setup(fsm: Object, combo: ComboResolver, action_id: StringName) -> bool:
	if _fsm != null or fsm == null or combo == null or action_id == &"": return false
	if not fsm.has_method("start") or not fsm.has_method("phase"): return false
	_fsm = fsm
	_combo = combo
	_action = action_id
	return true

func active() -> bool:
	return target_id != &""

func engage(target: StringName) -> bool:
	if _fsm == null or target == &"": return false
	target_id = target
	return true

## Call once per physics tick. Returns a combo id when an auto hit completes a combo, else &"".
func update(t: float, target_alive: bool, in_range: bool) -> StringName:
	if not active() or not is_finite(t): return &""
	if not target_alive: return _stop(&"target_dead")
	if not in_range: return _stop(&"out_of_range")
	if _fsm.phase() != &"idle" or not _fsm.start(_action): return &""
	return _combo.push(FAMILY, t)

## A manual family press (atk_a..atk_d): ends auto-attack and continues the same combo chain.
## The scene still starts the manual action on the FSM itself.
func command_family(family: StringName, t: float) -> StringName:
	if active(): _stop(&"player_command")
	return _combo.push(family, t) if _combo != null else &""

## Any non-attack player command (move, dodge, other target): ends auto-attack.
func cancel() -> void:
	if active(): _stop(&"player_command")

func _stop(reason: StringName) -> StringName:
	target_id = &""
	stopped.emit(reason)
	return &""
