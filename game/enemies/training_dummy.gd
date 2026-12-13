## Training dummy — immobile EnemyController (enemy@1 training_dummy).
extends EnemyController


func _ready() -> void:
	enemy_def_path = "res://data/defs/enemies/training_dummy.json"
	move_speed = 0.0
	super._ready()
