## Grey-box hitbox arena root: wires CombatBus → floating damage numbers.
extends Node3D

const FLOATING_SCENE := preload("res://ui/hud/floating_damage_number.tscn")

@onready var combat_bus: Node = $CombatBus
@onready var player: CharacterBody3D = $Player
@onready var dummy: Node3D = $TrainingDummy


func _ready() -> void:
	combat_bus.add_to_group(&"combat_bus")
	if not combat_bus.combat_event.is_connected(_on_combat_event):
		combat_bus.combat_event.connect(_on_combat_event)


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.result == null:
		return
	var spawn_pos := dummy.global_position if dummy != null else global_position
	var floater: Node3D = FLOATING_SCENE.instantiate() as Node3D
	add_child(floater)
	if floater.has_method("setup"):
		floater.call("setup", event.result.damage, spawn_pos)
