## C-06: gives the M1 clothes earned in play (data/defs/rules/item_rewards.json, item_rewards@1) to the
## player's PlayerEquipment: on a defeated enemy (def id; instance ids match by prefix) or a quest flag
## set true. Each item comes once, is worn at once and is announced with a banner. What the player owns
## carries between steps and into the save through PlayerEquipment's checkpoint state.
class_name ItemRewardBinder
extends Node

const PATH := "res://data/defs/rules/item_rewards.json"

var rewards: Array = []
var _eq: PlayerEquipment
var _bus: Node


func _ready() -> void:
	_eq = get_parent().get_node_or_null("PlayerEquipment") as PlayerEquipment
	_bus = get_node_or_null("/root/CombatBus")
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if not valid(row):
		push_error("ItemRewardBinder: invalid %s" % PATH)
		return
	rewards = row.rewards
	if _eq != null:
		_eq.item_granted.connect(_announce)
	if _bus != null:
		_bus.actor_died.connect(_on_actor_died)
		_bus.quest_flag_set.connect(_on_flag)


static func valid(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "item_rewards@1" or not row.get("rewards") is Array:
		return false
	for r in row.rewards:
		if not r is Dictionary or not r.get("on") in ["defeat", "flag"] or not r.get("id") is String or not r.get("item") is String:
			return false
	return true


## Items due for an event: kind "defeat" with an enemy def / instance id, or "flag" with a flag id.
func items_for(kind: String, id: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for r in rewards:
		if r.on == kind and (id == r.id or (kind == "defeat" and id.begins_with(r.id + "_"))):
			out.append(StringName(r.item))
	return out


func _give(kind: String, id: String) -> void:
	if _eq == null or not is_inside_tree():
		return
	for item in items_for(kind, id):
		_eq.grant(item)


func _on_actor_died(actor_id: StringName) -> void:
	var player_actor := get_parent().get_node_or_null("CombatActor")
	if player_actor != null and StringName(player_actor.get("actor_id")) == actor_id:
		return
	var def_id := String(actor_id)
	var scene := get_tree().current_scene
	if scene != null:
		for ca in scene.find_children("CombatActor", "", true, false):
			if StringName(ca.get("actor_id")) == actor_id:
				var host := ca.get_parent()
				if "enemy_id" in host and String(host.get("enemy_id")) != "":
					def_id = String(host.get("enemy_id"))
				break
	_give("defeat", def_id)


func _on_flag(flag: StringName, value: Variant) -> void:
	if value:
		_give("flag", String(flag))


func _announce(item_id: StringName) -> void:
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	var fx := scene.find_child("SkillFx", true, false) if scene != null else null
	if fx != null and fx.has_method("banner"):
		fx.call("banner", tr("HUD_ITEM_GOT") % tr(_eq.label_key(item_id)), Color("#ffe9a8"), 1.6)
		if fx.has_method("play_sound"):
			fx.call("play_sound", "ching", null, -6.0)
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null and flow.has_method("save_now"):
		flow.call("save_now")
