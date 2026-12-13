## Training dummy with enemy hurtbox (docs/13 layer 7).
extends Node3D

@onready var combat_actor: CombatActor = $CombatActor
@onready var hurtbox: Area3D = $Hurtbox


func _ready() -> void:
	combat_actor.actor_id = &"training_dummy"
	hurtbox.add_to_group(&"hurtbox")
	hurtbox.monitoring = false
	hurtbox.monitorable = true
	hurtbox.collision_layer = PhysicsLayers.ENEMY_HURTBOX
	hurtbox.collision_mask = 0
