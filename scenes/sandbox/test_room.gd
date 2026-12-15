## Owner test room (2026-12-15): walk, attack and change clothes only. The arena without the trainer, the
## spear soldier, quests or dialogue; one training dummy that takes hits but never strikes back; the player
## takes no damage. Reached from the main menu button "ห้องทดลอง" while the `test_room` flag is on
## (data/defs/flow/feature_flags.json), or by running this scene directly. Rules stay in the arena's nodes.
class_name TestRoom
extends Node3D

const ARENA := preload("res://scenes/arena/arena_grey.tscn")
const REMOVED := ["SoldierSpear", "TeacherWarrior"]

var arena: Node3D
var player: CharacterBody3D
var dummy: Node3D
var hint: Label


func _ready() -> void:
	arena = ARENA.instantiate() as Node3D
	arena.name = "Arena"
	add_child(arena)
	for n in REMOVED:
		var node := arena.get_node_or_null(n)
		if node != null:
			arena.remove_child(node)
			node.queue_free()
	arena.set("soldier", null)
	player = arena.get_node("Player") as CharacterBody3D
	var actor := player.get_node_or_null("CombatActor") as CombatActor
	if actor != null:
		actor.takes_damage = false
	dummy = arena.get_node_or_null("TrainingDummy") as Node3D
	disarm(dummy)
	# No quests or dialogue here: drop the director and its tracker.
	var director := arena.get_node_or_null("QuestDirector")
	if director != null:
		var tracker: Variant = director.get("tracker")
		if tracker is Node and is_instance_valid(tracker):
			(tracker as Node).queue_free()
		director.queue_free()
	_add_hint()


## A dummy that still takes hits and shows damage numbers, but never attacks.
static func disarm(enemy: Node) -> void:
	if enemy == null:
		return
	var brain: Variant = enemy.get("brain")
	if brain is RefCounted:
		(brain as RefCounted).set("_attacks", false)


func is_disarmed(enemy: Node) -> bool:
	var brain: Variant = enemy.get("brain") if enemy != null else null
	return brain is RefCounted and not bool((brain as RefCounted).get("_attacks"))


func _add_hint() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HintLayer"
	layer.layer = 30
	add_child(layer)
	hint = Label.new()
	hint.name = "Hint"
	hint.text = tr("TEST_ROOM_HINT")
	hint.position = Vector2(16, 12)
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint.add_theme_constant_override("outline_size", 6)
	layer.add_child(hint)


## Esc goes back to the title menu, unless a menu panel is open (Esc closes that first).
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	var wardrobe := arena.get_node_or_null("MenuLayer/EquipmentPanel") as Control
	if wardrobe != null and wardrobe.visible:
		return
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null and flow.has_method("go_to"):
		get_viewport().set_input_as_handled()
		flow.go_to(&"menu")
