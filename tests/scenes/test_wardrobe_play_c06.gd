## Headless C-06: clothes in real play. Earned items start outside the bag, come from a defeat or a
## quest flag, are worn at once (paper doll piece), appear in the I picker, carry from camp to field to
## boss and into the save, and Continue restores them. Looks never change stats; gear does. The I panel
## exists in every M1 combat scene.
extends SceneTree

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _player() -> Node:
	return current_scene.get("player") as Node if current_scene != null else null


func _eq() -> PlayerEquipment:
	var p := _player()
	return p.get_node_or_null("PlayerEquipment") as PlayerEquipment if p != null else null


## Untyped on purpose: naming the doll's class here would keep its scripts and shader alive past exit.
func _doll() -> Node:
	var p := _player()
	return p.find_child("Doll", true, false) if p != null else null


## Enemies stand still so the test only sees the rewards it triggers.
func _calm() -> void:
	for n in current_scene.find_children("*", "CharacterBody3D", true, false):
		if "test_disable_ai" in n:
			n.set("test_disable_ai", true)


func _panel() -> EquipmentPanel:
	return current_scene.find_child("EquipmentPanel", true, false) as EquipmentPanel


func _run() -> void:
	var flow := root.get_node("SceneFlow")
	var bus := root.get_node("CombatBus")
	flow.fade_sec = 0.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(flow.save_path))
	await flow.go_to(&"menu")
	await flow.go_to(&"camp")
	_calm()
	await _wait(0.2)
	var eq := _eq()
	if eq == null or _panel() == null:
		_fail("camp has no PlayerEquipment or wardrobe panel")
		_finish()
		return
	for id in [&"hand_wraps_khru", &"muay_shorts_khru", &"mor_hom_shirt", &"pha_khao_ma_shoulder"]:
		if eq.owns(id): _fail("%s owned before it was earned" % id)
	if eq.items_for(&"bottom").has(&"muay_shorts_khru"): _fail("unearned item listed in the picker")
	if not eq.items_for(&"bottom").has(&"warrior_10_bottom"): _fail("starting gear missing from the picker")

	# Defeat the soldier -> Muay shorts, worn and drawn.
	var attrs: RefCounted = _player().get_node("CombatActor").attributes
	var spd_before: int = attrs.effective("SPD")
	bus.actor_died.emit(&"soldier_spear")
	await process_frame
	if eq.equipped(&"bottom") != &"muay_shorts_khru": _fail("shorts not worn (%s)" % eq.equipped(&"bottom"))
	if _doll() != null and _doll().piece(&"bottom") != &"warrior_20": _fail("doll bottom shows %s" % _doll().piece(&"bottom"))
	if attrs.effective("SPD") != spd_before + 1: _fail("gear stats not applied")
	if eq.grant(&"muay_shorts_khru"): _fail("granted twice")
	await process_frame
	if not _panel().offers(&"bottom", &"muay_shorts_khru"): _fail("earned shorts not in the I picker")
	if _panel().offers(&"top", &"mor_hom_shirt"): _fail("unearned shirt in the I picker")

	# Looks never change stats (docs/17 §6).
	var snap: Dictionary = attrs.snapshot()
	if not _panel().choose_fashion(&"bottom", &"warrior_90"): _fail("fashion look refused")
	await process_frame
	if attrs.snapshot() != snap: _fail("a look changed stats")
	if _doll() != null and _doll().piece(&"bottom") != &"warrior_90": _fail("look not drawn")
	_panel().choose_fashion(&"bottom", &"")
	await process_frame

	# The camp's exit flag gives the hand wraps and moves to the field; everything carries.
	bus.quest_flag_set.emit(&"learned_basic_muay", true)
	await flow.step_changed
	_calm()
	await _wait(0.3)
	if flow.current != &"field": _fail("camp did not move on (%s)" % flow.current)
	eq = _eq()
	if eq == null or not eq.owns(&"hand_wraps_khru") or eq.equipped(&"hands") != &"hand_wraps_khru": _fail("hand wraps not carried / worn")
	if eq == null or eq.equipped(&"bottom") != &"muay_shorts_khru": _fail("shorts not carried to the field")
	if _doll() != null and _doll().piece(&"bottom") != &"warrior_20": _fail("field doll lost the shorts")
	if _panel() == null: _fail("no wardrobe panel in the field")

	# A field enemy instance id matches its def by prefix.
	bus.actor_died.emit(&"wild_cock_1")
	await process_frame
	if eq.equipped(&"top") != &"mor_hom_shirt": _fail("shirt not worn")
	if not flow.read_save().carry.player_equipment.inventory.equipped.has("top") \
			or flow.read_save().carry.player_equipment.inventory.equipped.top != "mor_hom_shirt":
		_fail("grant did not refresh the save")
	bus.quest_flag_set.emit(&"cleared_rice_field", true)
	await flow.step_changed
	_calm()
	await _wait(0.3)
	if flow.current != &"boss": _fail("field did not move on")
	eq = _eq()
	if eq == null or eq.equipped(&"cape") != &"pha_khao_ma_shoulder": _fail("pha khao ma not worn in the boss field")
	if _panel() == null: _fail("no wardrobe panel in the boss field")
	if _doll() != null and _doll().piece(&"cape") != &"warrior_30": _fail("doll cape shows %s" % _doll().piece(&"cape"))

	# I toggles the panel.
	var ev := InputEventAction.new()
	ev.action = &"inventory"
	ev.pressed = true
	var was: bool = _panel().visible
	_panel()._unhandled_input(ev)
	if _panel().visible == was: _fail("I did not toggle the wardrobe")

	# Menu, then Continue: the boss checkpoint brings all four back.
	await flow.go_to(&"menu")
	await _wait(0.1)
	if not await flow.continue_game(): _fail("continue refused")
	_calm()
	await _wait(0.3)
	eq = _eq()
	for id in [&"hand_wraps_khru", &"muay_shorts_khru", &"mor_hom_shirt", &"pha_khao_ma_shoulder"]:
		if eq == null or not eq.owns(id): _fail("%s lost after Continue" % id)
	if eq != null and eq.equipped(&"cape") != &"pha_khao_ma_shoulder": _fail("worn cape lost after Continue")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(flow.save_path))
	attrs = null
	eq = null
	ev = null
	await flow.go_to(&"menu")
	await _wait(0.1)
	_finish()


func _finish() -> void:
	quit(1 if _failed else 0)


func _fail(msg: String) -> void:
	_failed = true
	push_error("test_wardrobe_play_c06: " + msg)
