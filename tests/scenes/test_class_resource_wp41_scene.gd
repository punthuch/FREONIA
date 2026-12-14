## Headless WP-4.1 scene side: the player's class resource gains from real hits, shows on the
## HUD as its own bar, and switching (F6 path) swaps the bar.
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	arena.set("player_class_resource", "hunter_instinct")
	root.add_child(arena)
	await process_frame
	await physics_frame
	for enemy_name in ["TrainingDummy", "SoldierSpear"]:
		arena.get_node(enemy_name).set("test_disable_ai", true)
	var player: Node = arena.get_node("Player")
	var binder: Node = player.get_node_or_null("ClassResource")
	var hud: Node = arena.get_node("CombatHud")
	if binder == null or binder.get("resource") == null:
		_fail("player has no hunter class resource")
		_finish(arena)
		return
	var res: ClassResource = binder.get("resource")
	if res.res_id != &"instinct" or res.current != 0:
		_fail("unexpected start: %s %d" % [res.res_id, res.current])
	if (hud.call("bar_value", &"instinct") as Vector2i) != Vector2i(0, 100):
		_fail("hud instinct bar missing: %s" % hud.call("bar_value", &"instinct"))

	var actor: CombatActor = player.get_node("CombatActor") as CombatActor
	var dummy: CombatActor = arena.get_node("TrainingDummy/CombatActor") as CombatActor
	var r: CombatResult = actor.resolve_against(dummy, &"muay", &"basic")
	await physics_frame
	if r == null or not r.hit:
		_fail("test hit missed")
	elif res.current <= 0:
		_fail("instinct did not gain from a hit")
	if (hud.call("bar_value", &"instinct") as Vector2i).x != res.current:
		_fail("hud bar does not follow instinct")

	# Switch to the sorcerer: the hunter bar hides, a mystic bar appears.
	var next: String = arena.call("cycle_class_resource")
	if next != "sorcerer_mystic":
		_fail("cycle went to '%s'" % next)
	if (hud.call("bar_value", &"mystic") as Vector2i).y != 100:
		_fail("mystic bar missing after switch")
	var hunter_box: Control = (hud.get("_bars")[&"instinct"].bar as Control).get_parent()
	if hunter_box.visible:
		_fail("hunter bar still visible after switch")
	_finish(arena)


func _finish(arena: Node) -> void:
	arena.queue_free()
	await process_frame
	if _failed:
		print("WP-4.1 scene tests FAILED")
		quit(1)
		return
	print("WP-4.1 scene tests passed")
	quit(0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("WP-4.1: " + msg)
	print("FAIL: ", msg)
