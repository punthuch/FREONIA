## Toggleable debug readout: action phase + target poise (WP-2.8 / feel F-D7).
extends CanvasLayer

@export var player_path: NodePath
@export var target_path: NodePath
@export var visible_on_start: bool = true

var _label: Label
var _player: Node
var _target: Node


func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.name = "DebugLabel"
	_label.position = Vector2(12, 12)
	_label.add_theme_font_size_override("font_size", 16)
	add_child(_label)
	visible = visible_on_start
	_player = get_node_or_null(player_path)
	_target = get_node_or_null(target_path)


func _process(_delta: float) -> void:
	if not visible or _label == null:
		return
	var phase := &"idle"
	var action := &""
	if _player != null:
		if _player.has_method("get_phase"):
			phase = _player.call("get_phase") as StringName
		elif _player.get_node_or_null("CombatActor") is CombatActor:
			phase = (_player.get_node("CombatActor") as CombatActor).get_action_phase()
		var actor := _player.get_node_or_null("CombatActor") as CombatActor
		if actor != null:
			action = actor.get_current_action_id()
	var poise_cur := -1
	var poise_max := -1
	var in_break := false
	if _target != null:
		var t_actor := _target.get_node_or_null("CombatActor") as CombatActor
		if t_actor != null:
			poise_cur = t_actor.get_poise_current()
			poise_max = t_actor.get_poise_maximum()
			in_break = t_actor.is_in_break()
	_label.text = "phase=%s action=%s | target poise=%d/%d break=%s" % [
		String(phase),
		String(action),
		poise_cur,
		poise_max,
		str(in_break),
	]


func set_overlay_visible(on: bool) -> void:
	visible = on
