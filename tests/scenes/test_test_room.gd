## Headless owner test room (2026-12-15): walk, attack, clothes only. No trainer, no spear soldier, no
## quest director; the dummy takes hits but never attacks; the player takes no damage; the wardrobe panel
## is there; the main menu shows the button while the flag is on.
extends SceneTree

var _failed := false


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL " + what)
		print("FAIL ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/sandbox/test_room.tscn")
	for i in 4:
		await process_frame
	var room := current_scene
	_check(room != null and room.name == "TestRoom", "test room loads")
	var arena := room.get_node("Arena")
	await create_timer(0.2).timeout
	_check(arena.get_node_or_null("SoldierSpear") == null and arena.get_node_or_null("TeacherWarrior") == null, "no soldier or trainer")
	_check(arena.get_node_or_null("QuestDirector") == null, "no quests or dialogue")
	var dummy := arena.get_node_or_null("TrainingDummy")
	_check(dummy != null and room.is_disarmed(dummy), "dummy never attacks")
	var actor := arena.get_node("Player/CombatActor") as CombatActor
	_check(actor != null and not actor.takes_damage, "player takes no damage")
	_check(arena.get_node_or_null("MenuLayer/EquipmentPanel") != null, "wardrobe panel present")
	_check(room.get_node_or_null("HintLayer/Hint") != null, "controls hint shown")
	var hostile := 0
	for n in arena.find_children("*", "CharacterBody3D", true, false):
		var brain: Variant = n.get("brain")
		if brain is RefCounted and bool((brain as RefCounted).get("_attacks")):
			hostile += 1
	_check(hostile == 0, "no actor that can attack")
	# Stand next to the dummy for a while: it must never hit the player.
	var player := arena.get_node("Player") as Node3D
	actor.ensure_action_systems()
	var hp: float = actor.resources.current(&"hp")
	player.global_position = (dummy as Node3D).global_position + Vector3(0, 0, 1.0)
	await create_timer(3.0).timeout
	_check(actor.resources.current(&"hp") == hp, "no damage taken beside the dummy")
	# C-21: B swaps to the tall body sample and back, keeping what is worn.
	var eq := player.get_node("PlayerEquipment") as PlayerEquipment
	eq.equip(&"starter_shirt_plain")
	await process_frame
	var tall_doll := player.get_node("MeshInstance3D/Visual/Model") as PaperDollModel
	_check(room.tall and tall_doll.art_root == TestRoom.TALL_ART and tall_doll.doll.views().size() == 5, "player starts with the tall body, 5 views")
	_check(tall_doll.doll.sprite(&"s", &"top", "chest") != null and tall_doll.doll.sprite(&"s", &"hair", "head") != null, "tall body wears the shirt and hair")
	_check(room.toggle_body() and not room.tall, "B: old body")
	await process_frame
	var old_doll := player.get_node("MeshInstance3D/Visual/Model") as PaperDollModel
	_check(old_doll.art_root == TestRoom.OLD_ART and old_doll.doll.sprite(&"s", &"top", "chest") != null, "old body keeps the shirt")
	_check(room.toggle_body() and room.tall, "B again: tall body")
	change_scene_to_file("res://scenes/flow/main_menu.tscn")
	for i in 3:
		await process_frame
	var b := current_scene.get_node_or_null("TestRoom") if current_scene != null else null
	if b == null and current_scene != null:
		b = current_scene.find_child("TestRoom", true, false)
	_check(b != null and b.visible == FeatureFlags.enabled(&"test_room"), "menu button follows the flag")
	print("Test room tests ", "FAILED" if _failed else "passed")
	quit(1 if _failed else 0)
