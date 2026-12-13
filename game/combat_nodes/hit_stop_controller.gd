## Scene-side hit-stop: freezes AnimationTree/Player visuals only.
## ActionStateMachine must keep receiving real unscaled physics delta (WP-2.8).
class_name HitStopController
extends Node

signal hit_stop_started(duration: float)
signal hit_stop_finished

@export var default_duration: float = 0.06
@export var duration_source_path: NodePath

var _left: float = 0.0
var _bridges: Array[ActionAnimBridge] = []


func _ready() -> void:
	_sync_duration_from_actor()
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null and bus.has_signal("combat_event") and not bus.combat_event.is_connected(_on_combat_event):
		bus.combat_event.connect(_on_combat_event)


func register_bridge(bridge: ActionAnimBridge) -> void:
	if bridge != null and not _bridges.has(bridge):
		_bridges.append(bridge)


func get_remaining() -> float:
	return _left


func is_active() -> bool:
	return _left > 0.0


func get_default_duration() -> float:
	return default_duration


## Manual trigger (tests). Visual pause only.
func trigger(duration: float = -1.0) -> void:
	_sync_duration_from_actor()
	var sec := default_duration if duration < 0.0 else duration
	if sec <= 0.0:
		return
	_left = sec
	_set_paused(true)
	hit_stop_started.emit(sec)


func _physics_process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left = maxf(0.0, _left - delta)
	if _left <= 0.0:
		_set_paused(false)
		hit_stop_finished.emit()


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.result == null or not event.result.hit or event.result.parried:
		return
	trigger(default_duration)


func _set_paused(paused: bool) -> void:
	for bridge in _bridges:
		if bridge != null:
			bridge.set_visual_paused(paused)


## Prefer CombatActor.get_hit_stop_sec() (same source as rules) over a second JSON read.
func _sync_duration_from_actor() -> void:
	var actor: CombatActor = null
	if duration_source_path != NodePath(""):
		actor = get_node_or_null(duration_source_path) as CombatActor
	if actor == null:
		var parent := get_parent()
		if parent != null:
			actor = parent.get_node_or_null("Player/CombatActor") as CombatActor
	if actor == null:
		return
	actor.ensure_action_systems()
	var sec := actor.get_hit_stop_sec()
	if sec > 0.0:
		default_duration = sec
