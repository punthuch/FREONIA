## Grey-box hitbox arena root: wires CombatBus autoload → floating damage numbers.
## WP-2.2: InputRouter dodge → PlayerController.request_dodge.
extends Node3D

const FLOATING_SCENE := preload("res://ui/hud/floating_damage_number.tscn")
const InputRouterScript := preload("res://game/input/input_router.gd")

@onready var player: CharacterBody3D = $Player
@onready var dummy: Node3D = $TrainingDummy

var combat_bus: Node
var input_router: Node = null


func _ready() -> void:
	combat_bus = get_node_or_null("/root/CombatBus")
	if combat_bus == null:
		push_error("ArenaGrey: CombatBus autoload missing")
		return
	if not combat_bus.combat_event.is_connected(_on_combat_event):
		combat_bus.combat_event.connect(_on_combat_event)
	_ensure_input_router()
	if player != null:
		player.set("camera_path", NodePath("../IsoTestCamera"))



func _ensure_input_router() -> void:
	input_router = get_node_or_null("InputRouter")
	if input_router == null:
		input_router = InputRouterScript.new()
		input_router.name = "InputRouter"
		add_child(input_router)
	if input_router.has_signal("combat_request") and not input_router.combat_request.is_connected(_on_combat_request):
		input_router.combat_request.connect(_on_combat_request)


func _on_combat_request(action_id: StringName) -> void:
	if player == null:
		return
	if action_id == &"dodge" and player.has_method("request_dodge"):
		player.call("request_dodge")
	elif action_id == &"atk_a" and player.has_method("request_punch"):
		player.call("request_punch")


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.result == null:
		return
	var spawn_pos := dummy.global_position if dummy != null else global_position
	var floater: Node3D = FLOATING_SCENE.instantiate() as Node3D
	add_child(floater)
	if floater.has_method("setup"):
		floater.call("setup", event.result.damage, spawn_pos)
