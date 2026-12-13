## Training dummy with enemy hurtbox (docs/13 layer 7) + PoiseTracker via CombatActor.
## WP-2.3: group lock_on_target for isometric camera lock-on.
extends Node3D

@onready var combat_actor: CombatActor = $CombatActor
@onready var hurtbox: Area3D = $Hurtbox


func _ready() -> void:
	combat_actor.actor_id = &"training_dummy"
	add_to_group(&"lock_on_target")
	hurtbox.add_to_group(&"hurtbox")
	hurtbox.monitoring = false
	hurtbox.monitorable = true
	hurtbox.collision_layer = PhysicsLayers.ENEMY_HURTBOX
	hurtbox.collision_mask = 0
	combat_actor.ensure_action_systems()


func _physics_process(delta: float) -> void:
	if combat_actor != null:
		combat_actor.tick_actions(delta)
