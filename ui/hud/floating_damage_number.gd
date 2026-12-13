## World-space floating damage readout (reads CombatResult.damage only).
extends Node3D

@onready var label: Label3D = $Label3D

var _velocity: Vector3 = Vector3(0.0, 1.6, 0.0)
var _life: float = 0.9


func setup(amount: int, world_pos: Vector3) -> void:
	global_position = world_pos + Vector3(0.0, 1.6, 0.0)
	if label == null:
		label = $Label3D
	label.text = str(amount)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.modulate = Color(1.0, 0.85, 0.2)


func _process(delta: float) -> void:
	global_position += _velocity * delta
	_life -= delta
	if label != null:
		var alpha := clampf(_life / 0.9, 0.0, 1.0)
		label.modulate.a = alpha
	if _life <= 0.0:
		queue_free()
