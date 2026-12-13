## Grey-box hitbox arena: CombatBus → floating damage, hit-stop, debug overlay, ASM anim bridges.
## WP-2.2: InputRouter dodge → PlayerController.request_dodge.
## WP-2.8: jab on ASM, hitbox on active, PoiseTracker via CombatActor, hit-stop visual-only.
extends Node3D

const FLOATING_SCENE := preload("res://ui/hud/floating_damage_number.tscn")
const InputRouterScript := preload("res://game/input/input_router.gd")
const ActionAnimBridgeScript := preload("res://game/combat_nodes/action_anim_bridge.gd")
const HitStopControllerScript := preload("res://game/combat_nodes/hit_stop_controller.gd")
const CombatDebugOverlayScript := preload("res://ui/hud/combat_debug_overlay.gd")

@onready var player: CharacterBody3D = $Player
@onready var dummy: Node3D = $TrainingDummy

var combat_bus: Node
var input_router: Node = null
var hit_stop: HitStopController = null
var debug_overlay: CanvasLayer = null


func _ready() -> void:
	combat_bus = get_node_or_null("/root/CombatBus")
	if combat_bus == null:
		push_error("ArenaGrey: CombatBus autoload missing")
		return
	if not combat_bus.combat_event.is_connected(_on_combat_event):
		combat_bus.combat_event.connect(_on_combat_event)
	_ensure_input_router()
	_ensure_anim_bridges_and_hit_stop()
	_ensure_debug_overlay()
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


func _ensure_anim_bridges_and_hit_stop() -> void:
	hit_stop = get_node_or_null("HitStop") as HitStopController
	if hit_stop == null:
		hit_stop = HitStopControllerScript.new() as HitStopController
		hit_stop.name = "HitStop"
		add_child(hit_stop)
	if player != null:
		# Path is resolved from HitStop node (sibling under ArenaGrey).
		hit_stop.set("duration_source_path", NodePath("../Player/CombatActor"))
	for host in [player, dummy]:
		if host == null:
			continue
		var bridge := host.get_node_or_null("ActionAnimBridge") as ActionAnimBridge
		if bridge == null:
			bridge = ActionAnimBridgeScript.new() as ActionAnimBridge
			bridge.name = "ActionAnimBridge"
			host.add_child(bridge)
		hit_stop.register_bridge(bridge)


func _ensure_debug_overlay() -> void:
	debug_overlay = get_node_or_null("CombatDebugOverlay") as CanvasLayer
	if debug_overlay == null:
		debug_overlay = CombatDebugOverlayScript.new() as CanvasLayer
		debug_overlay.name = "CombatDebugOverlay"
		debug_overlay.set("player_path", NodePath("../Player"))
		debug_overlay.set("target_path", NodePath("../TrainingDummy"))
		add_child(debug_overlay)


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
