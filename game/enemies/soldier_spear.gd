## Spear soldier — mobile EnemyController (enemy@1 soldier_spear).
extends EnemyController


func _ready() -> void:
	enemy_def_path = "res://data/defs/enemies/soldier_spear.json"
	move_speed = 3.2
	super._ready()
