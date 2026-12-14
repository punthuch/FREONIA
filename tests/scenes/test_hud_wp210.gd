## Headless WP-2.10: HUD reads CombatBus — bars, locked slots, combo trail/name, damage number styles.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")
const FLOATING_SCENE := preload("res://ui/hud/floating_damage_number.tscn")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	await process_frame
	await physics_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)

	var hud := arena.get_node_or_null("CombatHud")
	if hud == null:
		_fail("CombatHud missing from arena")
		quit(1)
		return
	var bus: Node = root.get_node("CombatBus")
	var player: Node = arena.get_node("Player")
	var actor: CombatActor = player.get_node("CombatActor") as CombatActor

	# Bars start full from publish_resources().
	var hp: Vector2i = hud.call("bar_value", &"hp")
	if hp.y <= 0 or hp.x != hp.y or hp.y != actor.resources.maximum(&"hp"):
		_fail("hp bar not full on start: %s" % hp)
	var sta: Vector2i = hud.call("bar_value", &"sta")
	if sta.y <= 0 or sta.y != actor.resources.maximum(&"sta"):
		_fail("sta bar not set on start: %s" % sta)

	# Damage moves the bar; other actors are ignored.
	actor.resources.take_damage(7)
	await process_frame
	hp = hud.call("bar_value", &"hp")
	if hp.x != actor.resources.current(&"hp"):
		_fail("hp bar did not follow damage: %s vs %d" % [hp, actor.resources.current(&"hp")])
	bus.resource_changed.emit(&"training_dummy", &"hp", 1, 999)
	if (hud.call("bar_value", &"hp") as Vector2i).y == 999:
		_fail("hud showed another actor's hp")

	# Slots: 4 from loadout@1, slot 1 open by default, unlock arrives on the bus.
	if int(hud.call("slot_count")) != 4:
		_fail("expected 4 slots, got %d" % int(hud.call("slot_count")))
	if not bool(hud.call("is_slot_unlocked", 1)) or bool(hud.call("is_slot_unlocked", 2)):
		_fail("slot lock state wrong on start")
	bus.loadout_slot_unlocked.emit(2)
	if not bool(hud.call("is_slot_unlocked", 2)):
		_fail("slot 2 did not unlock from bus")

	# Combo trail: a real jab windup adds "atk_a".
	player.call("request_punch")
	for _i in 4:
		await physics_frame
	var trail: Array = hud.call("trail")
	if trail.is_empty() or trail[-1] != &"atk_a":
		_fail("combo trail missing jab: %s" % [trail])

	# Combo name: combo_triggered for the player shows the localized label.
	TranslationServer.set_locale("en")
	bus.combo_triggered.emit(&"player", &"muay_monkey_sky")
	if String(hud.call("combo_text")) != "Monkey Sky":
		_fail("combo name not shown: '%s'" % hud.call("combo_text"))

	# Damage numbers: quality changes size/colour; parried and miss show words.
	var normal := _floater(arena, 10, &"normal", false)
	var crit := _floater(arena, 15, &"critical", false)
	var miss := _floater(arena, 0, &"miss", false)
	var parry := _floater(arena, 0, &"normal", true)
	if crit.font_size <= normal.font_size or crit.modulate == normal.modulate:
		_fail("critical number not styled apart from normal")
	if not crit.text.ends_with("!"):
		_fail("critical number missing suffix: %s" % crit.text)
	if miss.text != "Miss" or parry.text != "Parried":
		_fail("miss/parry text wrong: '%s' '%s'" % [miss.text, parry.text])

	# Whiffed finisher must not tag the next hit.
	player.call("_on_combo_finished", &"muay_monkey_sky", &"warrior_monkey_sky")
	if String(player.get("_pending_resolve_skill")) != "warrior_monkey_sky":
		_fail("combo did not arm result skill")
	for _i in 120:
		await physics_frame
	if String(player.get("_pending_resolve_skill")) != "":
		_fail("result skill survived a whiffed action")

	arena.queue_free()
	await process_frame
	if _failed:
		print("WP-2.10 HUD tests FAILED")
		quit(1)
		return
	print("WP-2.10 HUD tests passed")
	quit(0)


func _floater(arena: Node, amount: int, quality: StringName, parried: bool) -> Label3D:
	var f: Node3D = FLOATING_SCENE.instantiate() as Node3D
	arena.add_child(f)
	f.call("setup", amount, Vector3.ZERO, quality, parried)
	return f.get_node("Label3D") as Label3D


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-2.10: " + msg)
	print("FAIL: ", msg)
