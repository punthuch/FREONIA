## WP-A.2b SCENE: the arena picker equips gear pieces and weapons independently through the Inventory
## and drives the model's EquipmentVisuals (a stand-in here with the agreed API until Codex's lands).
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed := false


class FakeVisuals extends Node:
	var calls: Array = []
	var pieces := {}
	var weapon: StringName = &""
	func set_piece(slot: StringName, id: StringName) -> bool:
		calls.append([&"piece", slot, id])
		pieces[slot] = id
		return true
	func get_piece(slot: StringName) -> StringName:
		return pieces.get(slot, &"")
	func get_weapon() -> StringName:
		return weapon
	func set_weapon(id: StringName) -> bool:
		calls.append([&"weapon", id])
		weapon = id
		return true


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena := ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	var model := arena.get_node("Player/MeshInstance3D/Visual/Model")
	# The real EquipmentVisuals (Codex, WP-A.2b) when present, else a stand-in with the same API.
	var fake: Node = model.get_node_or_null("EquipmentVisuals")
	if fake == null:
		fake = FakeVisuals.new()
		fake.name = "EquipmentVisuals"
		model.add_child(fake)
	await process_frame
	await physics_frame

	var eq := arena.get_node_or_null("Player/PlayerEquipment") as PlayerEquipment
	var panel := arena.get_node_or_null("MenuLayer/EquipmentPanel") as EquipmentPanel
	_check(eq != null and panel != null, "equipment and picker in the arena")
	if eq == null or panel == null:
		_finish(arena)
		return
	var attrs: RefCounted = arena.get_node("Player/CombatActor").get("attributes")

	# Defaults: the warrior_10 set and basic wraps.
	for slot in PlayerEquipment.GEAR_SLOTS:
		_check(eq.equipped(slot) == StringName("warrior_10_%s" % slot), "default " + String(slot))
	_check(eq.equipped(&"hands") == &"hand_wraps_basic", "default weapon")
	_check(eq.equipped(&"hair") == &"warrior_10", "default hair look")
	if fake != null:
		_check(fake.get_piece(&"top") == &"warrior_10" and fake.get_weapon() == &"hand_wraps_basic", "visuals got defaults")
	_check(eq.set_ids().size() == 10 and eq.items_for(&"top").size() == 10 and eq.items_for(&"hands").size() == 5, "choices")

	# Mix and match: a tier-50 top with a tier-90 cape and a sword.
	var end_before: int = attrs.effective("END")
	_check(panel.choose(&"top", &"warrior_50_top"), "pick top 50")
	_check(panel.choose(&"cape", &"warrior_90_cape"), "pick cape 90")
	_check(panel.choose(&"hands", &"sword_single"), "pick sword")
	_check(eq.equipped(&"top") == &"warrior_50_top" and eq.equipped(&"cape") == &"warrior_90_cape", "mixed tiers worn")
	_check(eq.equipped(&"feet") == &"warrior_10_feet", "other pieces stay")
	_check(attrs.effective("END") == end_before + 2, "top 50 stats through Inventory")
	if model is PaperDollModel:
		_check(panel.choose(&"cape", &"warrior_100_cape"), "choose an illustrated cape")
		_check(fake.get_piece(&"top") == &"warrior_50" and fake.get_piece(&"cape") == &"warrior_100", "mixed drawn pieces")
		_check(fake.get_weapon() == &"sword_single" and fake.get_piece(&"bottom") == &"warrior_10", "independent sword")
		for view in model.doll.views():
			for pair in [["top","chest"],["bottom","hips"],["cape","cape_2"],["weapon","hand_r"]]:
				var layer: Sprite2D = model.doll.sprite(view, pair[0], pair[1])
				_check(layer != null and layer.visible and layer.texture != null, "visible " + str(pair) + str(view))
		_check(fake.set_dye(&"top", &"primary", Color.CYAN), "dye illustrated outfit")
		var chest: Sprite2D = model.doll.sprite(&"s", &"top", "chest")
		_check(chest.material.get_shader_parameter("has_mask") and chest.material.get_shader_parameter("primary") == Color.CYAN, "active dye mask")
	elif fake != null:
		_check(fake.get_piece(&"top") == &"warrior_50" and fake.get_piece(&"cape") == &"warrior_90", "visuals per piece")
		_check(fake.get_weapon() == &"sword_single" and fake.get_piece(eq.visual_slot(&"shins")) == &"warrior_10", "weapon independent of gear")
	_check(panel.pickers[&"top"].get_item_text(panel.pickers[&"top"].selected) == tr("ITEM_WARRIOR_50_TOP"), "picker shows the choice")

	# None empties a gear slot; cosmetics are looks only.
	_check(panel.choose(&"cape", &""), "remove cape")
	_check(eq.equipped(&"cape") == &"", "cape empty")
	if fake != null:
		_check(fake.get_piece(&"cape") == &"", "visuals cape empty")
	_check(panel.choose(&"effect", &"warrior_100") and eq.equipped(&"effect") == &"warrior_100", "effect look")
	_check(panel.choose(&"yant", &"warrior_60_yant") and eq.equipped(&"yant") == &"warrior_60_yant", "yant slot")
	_check(panel.choose(&"face_2", &"warrior_30_face_2") and eq.equipped(&"face_1") == &"warrior_10_face_1", "two face pieces")
	_check(not eq.set_cosmetic(&"effect", &"bogus") and not eq.equip(&"bogus"), "unknown ids refused")

	# Whole set keeps the weapon.
	_check(panel.wear_set_index(9), "wear set 100")
	_check(eq.equipped(&"top") == &"warrior_100_top" and eq.equipped(&"cape") == &"warrior_100_cape", "set 100 worn")
	_check(eq.equipped(&"hands") == &"sword_single", "set keeps weapon")

	# The weapon row has None: the sword comes off through I (visuals get set_weapon(&"")).
	_check(panel.choose(&"hands", &"") and eq.equipped(&"hands") == &"", "remove the weapon")
	if fake != null:
		_check(fake.get_weapon() == &"", "visuals told the hand is empty")
	_check(panel.choose(&"hands", &"hand_wraps_basic") and eq.equipped(&"hands") == &"hand_wraps_basic", "wraps back on")

	# I toggles the panel.
	var ev := InputEventAction.new()
	ev.action = &"inventory"
	ev.pressed = true
	var was := panel.visible
	panel._unhandled_input(ev)
	_check(panel.visible != was, "I toggles the picker")
	_finish(arena)


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	print("WP-A.2b equip picker tests " + ("FAILED" if _failed else "passed"))
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		print("FAIL ", what)
