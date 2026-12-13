## Headless: one punch press → exactly one CombatBus.combat_event (WP-1.5 / WP-1.5b).
extends SceneTree

const ARENA_SCENE := preload("res://scenes/arena/arena_grey.tscn")

var _events: Array[CombatEvent] = []
var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _async_main()


func _async_main() -> void:
	var arena: Node3D = ARENA_SCENE.instantiate() as Node3D
	root.add_child(arena)
	# Let _ready chains run.
	await process_frame
	await physics_frame

	var bus: Node = root.get_node("CombatBus")
	var player: CharacterBody3D = arena.get_node("Player") as CharacterBody3D
	if bus == null or player == null or not player.has_method("request_punch"):
		_fail("Arena missing CombatBus or Player.request_punch")
		_finish()
		return

	bus.combat_event.connect(_on_combat_event)

	# --- Press 1: many physics frames through windup+active must still yield 1 event ---
	_events.clear()
	var started: bool = player.call("request_punch")
	if not started:
		_fail("request_punch returned false on idle player")
		_finish()
		return

	# windup 0.10 + active 0.08 + margin; fixed 60 Hz budget
	for _i in 30:
		await physics_frame

	if _events.size() != 1:
		_fail("expected exactly 1 combat_event after one press, got %d" % _events.size())
		_finish()
		return

	var first: CombatEvent = _events[0]
	if first.result == null or not first.result.hit:
		_fail("combat_event missing hit result")
		_finish()
		return

	# Floating damage number must show CombatResolver result (not a scene-side formula).
	await process_frame
	var floater: Node = _find_floating_damage(arena)
	if floater == null:
		_fail("expected floating damage number after hit")
		_finish()
		return
	var label: Label3D = floater.get_node_or_null("Label3D") as Label3D
	var defs := DefRegistry.new()
	if not defs.load_defs():
		_fail("DefRegistry.load_defs failed")
		_finish()
		return
	var resolved: CombatResult = CombatResolver.resolve(first.context, defs)
	if resolved == null:
		_fail("CombatResolver.resolve returned null for event context")
		_finish()
		return
	if label == null or label.text != str(resolved.damage):
		_fail(
			"damage number '%s' != resolver result %d"
			% [label.text if label != null else "<missing>", resolved.damage]
		)
		_finish()
		return

	# --- Still in recovery / ensure second press only after idle ---
	for _j in 30:
		await physics_frame

	_events.clear()
	started = player.call("request_punch")
	if not started:
		_fail("request_punch failed after recovery")
		_finish()
		return

	for _k in 30:
		await physics_frame

	if _events.size() != 1:
		_fail("expected exactly 1 combat_event on second press, got %d" % _events.size())
		_finish()
		return

	print("Single-hit scene tests passed")
	_finish()


func _on_combat_event(event: CombatEvent) -> void:
	_events.append(event)


func _find_floating_damage(arena: Node) -> Node:
	for child in arena.get_children():
		if child.has_method("setup") and child.get_node_or_null("Label3D") is Label3D:
			return child
	return null


func _fail(message: String) -> void:
	_failed = true
	push_error("test_single_hit: " + message)
	print("Single-hit scene tests FAILED: ", message)


func _finish() -> void:
	quit(1 if _failed else 0)
