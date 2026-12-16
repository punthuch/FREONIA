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

	# C-18: a new character starts bare (loincloth), wearing only the basic wraps; the plain clothes are in the bag.
	for slot in PlayerEquipment.GEAR_SLOTS:
		_check(eq.equipped(slot) == &"", "starts bare " + String(slot))
	_check(eq.owns(&"starter_shirt_plain") and eq.owns(&"starter_trousers_plain") and eq.owns(&"sandals_plain"), "plain clothes and sandals in the bag")
	_check(eq.equip(&"sandals_plain") and eq.equipped(&"feet") == &"sandals_plain", "put on the sandals")
	if fake != null:
		_check(fake.get_piece(&"feet") == &"sandals_plain", "sandals shown")
	if model is PaperDollModel:
		_check((model as PaperDollModel).doll.sprite(&"s", &"feet", "foot_l") != null, "sandal drawn on the foot")
	_check(not eq.set_ids().has(&"starter_plain"), "starter clothes are not a set")
	_check(eq.equip(&"starter_shirt_plain") and eq.equipped(&"top") == &"starter_shirt_plain", "put on the plain shirt")
	if fake != null:
		_check(fake.get_piece(&"top") == &"starter_plain", "plain shirt shown")
	# The rest of this test starts from the warrior_10 set and basic wraps.
	eq.wear_set(&"warrior_10")
	for slot in PlayerEquipment.GEAR_SLOTS:
		if slot != &"feet":
			_check(eq.equipped(slot) == StringName("warrior_10_%s" % slot), "default " + String(slot))
	_check(eq.equipped(&"hands") == &"hand_wraps_basic", "default weapon")
	_check(eq.equipped(&"hair") == &"warrior_10", "default hair look")
	if fake != null:
		_check(fake.get_piece(&"top") == &"warrior_10" and fake.get_weapon() == &"hand_wraps_basic", "visuals got defaults")
	_check(eq.set_ids().size() == 10 and eq.items_for(&"top").size() == 11 and eq.items_for(&"hands").size() == 5, "choices")

	# Mix and match: a tier-50 top with a tier-90 cape and a sword.
	var end_before: int = attrs.effective("END")
	_check(panel.choose(&"top", &"warrior_50_top"), "pick top 50")
	_check(panel.choose(&"cape", &"warrior_90_cape"), "pick cape 90")
	_check(panel.choose(&"hands", &"sword_single"), "pick sword")
	_check(eq.equipped(&"top") == &"warrior_50_top" and eq.equipped(&"cape") == &"warrior_90_cape", "mixed tiers worn")
	_check(eq.equipped(&"bottom") == &"warrior_10_bottom", "other pieces stay")
	_check(attrs.effective("END") == end_before, "two END from gear offset the lost set bonus")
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
		_check(fake.get_weapon() == &"sword_single" and fake.get_piece(eq.visual_slot(&"bottom")) == &"warrior_10", "weapon independent of gear")
	_check(panel.pickers[&"top"].get_item_text(panel.pickers[&"top"].selected) == tr("ITEM_WARRIOR_50_TOP"), "picker shows the choice")
	_check(not panel.pickers.has(&"hair"), "hair is not a gear row (Appearance tab)")

	# None empties a gear slot; cosmetics are looks only.
	_check(panel.choose(&"cape", &""), "remove cape")
	_check(eq.equipped(&"cape") == &"", "cape empty")
	if fake != null:
		_check(fake.get_piece(&"cape") == &"", "visuals cape empty")
	_check(not panel.choose(&"effect", &"warrior_100"), "effect retired")
	_check(not panel.choose(&"yant", &"warrior_60_yant"), "retired slot")
	_check(not panel.choose(&"face_2", &"warrior_30_face_2"), "retired slot")
	_check(not eq.set_cosmetic(&"effect", &"bogus") and not eq.equip(&"bogus"), "unknown ids refused")

	# Whole set keeps the weapon.
	_check(panel.wear_set_index(9), "wear set 100")
	_check(panel.set_picker.selected == 9, "set picker follows the worn set")
	_check(eq.equipped(&"top") == &"warrior_100_top" and eq.equipped(&"cape") == &"warrior_100_cape", "set 100 worn")
	_check(eq.equipped(&"hands") == &"sword_single", "set keeps weapon")

	# The weapon row has None: the sword comes off through I (visuals get set_weapon(&"")).
	_check(panel.choose(&"hands", &"") and eq.equipped(&"hands") == &"", "remove the weapon")
	if fake != null:
		_check(fake.get_weapon() == &"", "visuals told the hand is empty")
	_check(panel.choose(&"hands", &"hand_wraps_basic") and eq.equipped(&"hands") == &"hand_wraps_basic", "wraps back on")
	# WP-A.2c tabs: gear for the new slots, off-hand, set bonus, looks, appearance, outfits.
	_check(panel.tabs.get_tab_count() == 4, "four tabs")
	_check(panel.pickers.size() == 7 and panel.pickers.has(&"feet") and panel.pickers.has(&"head") and panel.pickers.has(&"offhand"), "new slot rows")
	_check(eq.inventory.set_bonus().threshold == 4 and panel.set_bonus_label.text.find(str(eq.inventory.set_bonus().pieces)) >= 0, "set bonus shown for the full tier-100 set")
	_check(panel.choose(&"offhand", &"shield_round") and eq.equipped(&"offhand") == &"shield_round", "off-hand shield")
	_check(panel.choose(&"hands", &"ngao") and eq.equipped(&"offhand") == &"", "two-handed ngao drops the shield")
	_check(not panel.choose(&"offhand", &"khen") and eq.equipped(&"offhand") == &"", "no off-hand with the ngao")
	_check(panel.choose(&"hands", &"sword_single"), "back to the sword")
	var end_now: int = attrs.effective("END")
	_check(panel.choose_fashion(&"top", &"warrior_10") and eq.wardrobe.fashion(&"top") == &"warrior_10", "fashion top")
	_check(attrs.effective("END") == end_now and eq.equipped(&"top") == &"warrior_100_top", "fashion leaves stats and gear")
	if fake != null:
		_check(fake.get_piece(&"top") == &"warrior_10", "visuals show the fashion look")
	_check(panel.set_hidden(&"cape", true) and panel.hide_boxes[&"cape"].button_pressed, "hide cape")
	if fake != null:
		_check(fake.get_piece(&"cape") == &"", "hidden cape not shown")
	panel.set_dye_channel(&"accent")
	_check(panel.choose_dye(&"top", &"jade") and eq.wardrobe.dye(&"top", &"accent") == &"jade", "dye accent")
	_check(panel.choose_appearance(&"sak_yant", &"sak_yant_back") and eq.wardrobe.appearance(&"sak_yant") == &"sak_yant_back", "sak yant")
	_check(panel.save_outfit(0) and panel.outfit_labels[0].text == tr("UI_OUTFIT_NAME") % 1, "save outfit 1")
	_check(panel.wear_set_index(0) and panel.choose_fashion(&"top", &"") and panel.set_hidden(&"cape", false), "change everything")
	_check(panel.wear_outfit(0) and eq.equipped(&"top") == &"warrior_100_top" and eq.wardrobe.is_hidden(&"cape"), "wear outfit 1")
	_check(eq.wardrobe.fashion(&"top") == &"warrior_10" and panel.fashion_pickers[&"top"].selected == 1, "outfit restores looks and the picker")
	_check(panel.clear_outfit(0) and panel.outfit_labels[0].text == tr("UI_OUTFIT_EMPTY") % 1, "clear outfit")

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
