## Wires CombatActor ActionStateMachine phases → AnimationTree (capsule placeholder).
## Real clips land in WP-A.1; until then synthetic AnimationPlayer library drives states.
class_name ActionAnimBridge
extends Node

const PHASES: Array[StringName] = [&"idle", &"windup", &"active", &"recovery"]

@export var combat_actor_path: NodePath = NodePath("../CombatActor")
@export var mesh_path: NodePath = NodePath("../MeshInstance3D")

var _actor: CombatActor
var _mesh: MeshInstance3D
var _anim_player: AnimationPlayer
var _anim_tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _current_phase: StringName = &"idle"
var _visual_paused: bool = false


func _ready() -> void:
	_bind_actor()
	_ensure_animation_stack()
	_travel(&"idle")


func get_phase_visual() -> StringName:
	return _current_phase


func get_animation_tree() -> AnimationTree:
	return _anim_tree


func get_animation_player() -> AnimationPlayer:
	return _anim_player


## Hit-stop freezes AnimationTree/Player only — caller keeps feeding ASM real delta.
func set_visual_paused(paused: bool) -> void:
	_visual_paused = paused
	var scale := 0.0 if paused else 1.0
	if _anim_player != null:
		_anim_player.speed_scale = scale
	if _anim_tree != null:
		_anim_tree.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT


func is_visual_paused() -> bool:
	return _visual_paused


func _bind_actor() -> void:
	var node := get_node_or_null(combat_actor_path)
	if node is CombatActor:
		_actor = node as CombatActor
	else:
		_actor = get_parent().get_node_or_null("CombatActor") as CombatActor if get_parent() else null
	if _actor != null and not _actor.action_phase_changed.is_connected(_on_phase_changed):
		_actor.action_phase_changed.connect(_on_phase_changed)
	var mesh_node := get_node_or_null(mesh_path)
	if mesh_node is MeshInstance3D:
		_mesh = mesh_node as MeshInstance3D


func _on_phase_changed(actor_id: StringName, _action_id: StringName, phase: StringName) -> void:
	if _actor != null and actor_id != _actor.actor_id:
		return
	_travel(phase)


func _travel(phase: StringName) -> void:
	var target: StringName = phase if phase in PHASES else &"idle"
	_current_phase = target
	if _playback != null:
		_playback.travel(String(target))
	_pulse_mesh(target)


func _pulse_mesh(phase: StringName) -> void:
	if _mesh == null:
		return
	# Lightweight phase cue on the capsule until real anims exist.
	match phase:
		&"windup":
			_mesh.scale = Vector3(1.05, 0.95, 1.05)
		&"active":
			_mesh.scale = Vector3(0.95, 1.1, 0.95)
		&"recovery":
			_mesh.scale = Vector3(1.02, 0.98, 1.02)
		_:
			_mesh.scale = Vector3.ONE


func _ensure_animation_stack() -> void:
	_anim_player = get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		add_child(_anim_player)
	_build_library(_anim_player)

	_anim_tree = get_node_or_null("AnimationTree") as AnimationTree
	if _anim_tree == null:
		_anim_tree = AnimationTree.new()
		_anim_tree.name = "AnimationTree"
		add_child(_anim_tree)

	# State machine as tree root (no BlendTree) — pause via AnimationPlayer.speed_scale.
	var state_machine := _build_state_machine()
	_anim_tree.tree_root = state_machine
	_anim_tree.anim_player = _anim_player.get_path()
	_anim_tree.active = true
	_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback


func _build_library(player: AnimationPlayer) -> void:
	var lib_name := &"wp28"
	if player.has_animation_library(lib_name):
		player.remove_animation_library(lib_name)
	var lib := AnimationLibrary.new()
	for phase in PHASES:
		var anim := Animation.new()
		anim.length = 0.25
		anim.loop_mode = Animation.LOOP_LINEAR if phase == &"idle" else Animation.LOOP_NONE
		# Property track keeps the player "alive" for AnimationTree binding.
		var track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, NodePath(".:speed_scale"))
		anim.track_insert_key(track, 0.0, 1.0)
		anim.track_insert_key(track, 0.25, 1.0)
		lib.add_animation(String(phase), anim)
	player.add_animation_library(lib_name, lib)


func _build_state_machine() -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	for phase in PHASES:
		var node := AnimationNodeAnimation.new()
		node.animation = StringName("wp28/%s" % String(phase))
		sm.add_node(String(phase), node, Vector2(float(PHASES.find(phase)) * 180.0, 0.0))
	if sm.has_method("set_start_node"):
		sm.call("set_start_node", "idle")
	for phase in PHASES:
		for other in PHASES:
			if phase == other:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.0
			sm.add_transition(String(phase), String(other), tr)
	return sm
