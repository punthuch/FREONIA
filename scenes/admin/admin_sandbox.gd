## Admin test room (owner request 2026-12-14): the arena with the real 2D warrior plus an admin panel to try
## the wardrobe, weapons, every attack and combo, each animation clip in 8 directions (slow motion, frame
## step, loop), cheats (god mode, endless stamina and mana, time scale), overlays (hitboxes, combat debug)
## and every test effect. Separate from the normal game: launch this scene directly. Rules stay in core;
## this scene only calls the same nodes the game uses, plus admin-only refills and placeholder effects.
class_name AdminSandbox
extends Node3D

const ARENA := preload("res://scenes/arena/arena_grey.tscn")
const PanelScript := preload("res://ui/admin/admin_panel.gd")
const FAMILIES: Array[StringName] = [&"atk_a", &"atk_b", &"atk_c", &"atk_d"]
const CLIPS: Array[StringName] = [&"idle", &"walk", &"run", &"windup", &"active", &"recovery", &"dodge", &"hit", &"talk", &"fall"]

var arena: Node3D
var player: CharacterBody3D
var dummy: Node3D
var camera: Camera3D
var fx: AdminFx
var hitboxes: HitboxView
var panel: Control
var combos := {}            # combo id -> combo@1 row
var reactions := {}         # reaction id -> reaction@1 row
var statuses: Array[StringName] = []
var god_mode := false
var endless_sta := false
var endless_mp := false
var auto_effects := true
var facing_sector := -1      # -1 = free; 0..7 locks the player's facing relative to the camera
var _spawned := 0


func _ready() -> void:
	arena = ARENA.instantiate() as Node3D
	arena.name = "Arena"
	add_child(arena)
	player = arena.get_node("Player") as CharacterBody3D
	dummy = arena.get_node_or_null("TrainingDummy") as Node3D
	camera = arena.get_node_or_null("IsoTestCamera") as Camera3D
	fx = AdminFx.new()
	fx.name = "AdminFx"
	fx.camera = camera
	fx.hit_stop = arena.get_node_or_null("HitStop")
	add_child(fx)
	hitboxes = HitboxView.new()
	hitboxes.name = "HitboxView"
	add_child(hitboxes)
	combos = _rows("res://data/defs/combos")
	reactions = _rows("res://data/defs/reactions")
	for id in _rows("res://data/defs/statuses"):
		statuses.append(StringName(id))
	statuses.sort()
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null and bus.has_signal("combat_event"):
		bus.combat_event.connect(_on_combat_event)
	var layer := CanvasLayer.new()
	layer.name = "AdminLayer"
	layer.layer = 40
	add_child(layer)
	panel = PanelScript.new()
	panel.name = "AdminPanel"
	panel.set("sandbox", self)
	layer.add_child(panel)
	var wardrobe := arena.get_node_or_null("MenuLayer/EquipmentPanel") as Control
	if wardrobe != null:
		wardrobe.visible = true
		# Admin room: keep the arena centre clear (admin panel left, wardrobe at the right edge).
		wardrobe.position = Vector2(get_viewport().get_visible_rect().size.x - 470, 40)


static func _rows(dir: String) -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f)))
			if row is Dictionary and row.has("id"):
				out[String(row.id)] = row
	return out


func actor(of: Node) -> CombatActor:
	return of.get_node_or_null("CombatActor") as CombatActor if of != null else null


# --- Combat ---------------------------------------------------------------------------------------

func attack(family: StringName) -> bool:
	return player.has_method("request_attack") and player.call("request_attack", family)


func dodge() -> bool:
	return player.has_method("request_dodge") and player.call("request_dodge")


func set_guard(on: bool) -> void:
	player.set("test_guard_held", true if on else null)


## Plays a combo's attack sequence like a player pressing on time: each press is sent once the previous
## attack is recovering (again each frame until that attack winds up, as a buffered press counts only then). Returns
## true when the game reports the combo itself (CombatBus combo_triggered), false on a stall.
func play_combo(combo_id: String) -> bool:
	if not combos.has(combo_id):
		return false
	var seq: Array = combos[combo_id].sequence
	var a := actor(player)
	var windups := [0]
	var triggered := [false]
	var on_phase := func(_id: StringName, _action: StringName, phase: StringName) -> void:
		if phase == &"windup":
			windups[0] += 1
	var bus := get_node_or_null("/root/CombatBus")
	var on_combo := func(_actor: StringName, id: StringName) -> void:
		if String(id) == combo_id:
			triggered[0] = true
	a.action_phase_changed.connect(on_phase)
	if bus != null and bus.has_signal("combo_triggered"):
		bus.combo_triggered.connect(on_combo)
	var ok := true
	for family in seq:
		var before: int = windups[0]
		for _t in 180:
			if windups[0] > before:
				break
			# Press again each frame until it takes (early recovery may refuse a press; a late one buffers).
			if a.get_current_action_id() == &"" or a.get_action_phase() in [&"idle", &"recovery"]:
				attack(StringName(family))
			await get_tree().physics_frame
		if windups[0] == before:
			ok = false
			break
		for _t in 180:
			if a.get_action_phase() == &"recovery":
				break
			await get_tree().physics_frame
	for _t in 30:
		if triggered[0]:
			break
		await get_tree().physics_frame
	a.action_phase_changed.disconnect(on_phase)
	if bus != null and bus.combo_triggered.is_connected(on_combo):
		bus.combo_triggered.disconnect(on_combo)
	return ok and triggered[0]


func spawn_soldier() -> Node3D:
	var src := arena.get_node_or_null("SoldierSpear") as Node3D
	if src == null:
		return null
	_spawned += 1
	var copy := src.duplicate() as Node3D
	copy.name = "SoldierSpear_%d" % _spawned
	arena.add_child(copy)
	# The controller names its actor after the enemy row on ready; give the copy its own id afterwards.
	var ca := copy.get_node_or_null("CombatActor")
	if ca != null:
		ca.set("actor_id", StringName("soldier_spear_%d" % _spawned))
	if arena.has_method("apply_paper_doll"):
		arena.call("apply_paper_doll", copy)
	copy.global_position = player.global_position + Vector3(2.5 * cos(_spawned), 0, 2.5 * sin(_spawned))
	return copy


## Brings every actor back to full health, stamina and mana.
func revive_all() -> void:
	for n in arena.get_children():
		var a := actor(n)
		if a == null or a.resources == null:
			continue
		if a.resources.dead:
			a.resources.revive(1.0)
		_refill(a, [&"hp", &"sta", &"mp"])


func _refill(a: CombatActor, keys: Array) -> void:
	var r: ActorResources = a.resources
	if r == null or r.dead:
		return
	var changed := false
	var old: Dictionary = r._amounts.duplicate()
	for key in keys:
		if r.current(key) < r.maximum(key):
			r._amounts[key] = r.maximum(key)   # admin-only refill
			changed = true
	if changed:
		r._publish(old, r._maxima)


func _physics_process(_delta: float) -> void:
	var a := actor(player)
	if a != null:
		var keys := []
		if god_mode: keys.append(&"hp")
		if endless_sta: keys.append(&"sta")
		if endless_mp: keys.append(&"mp")
		if not keys.is_empty():
			_refill(a, keys)
	if facing_sector >= 0:
		player.set("test_aim_point", player.global_position + facing_vector(facing_sector) * 5.0)


# --- Animation ------------------------------------------------------------------------------------

func visual() -> ActorVisual:
	return player.get_node_or_null("MeshInstance3D/Visual") as ActorVisual


func preview_clip(clip: StringName, speed: float = 1.0, loop: bool = false) -> bool:
	return visual() != null and visual().preview_play(String(clip), speed, loop)


func preview_step(frames: int) -> float:
	return visual().preview_step(frames) if visual() != null else 0.0


func preview_speed(speed: float) -> void:
	if visual() != null:
		visual().preview_speed(speed)


func end_preview() -> void:
	if visual() != null:
		visual().end_preview()


## Locks the player's facing to one of 8 directions relative to the camera (0 = away, 4 = toward
## the camera, PaperDoll2D sectors); -1 frees it.
func face(sector: int) -> void:
	facing_sector = sector
	if sector < 0:
		player.set("test_aim_point", null)


func facing_vector(sector: int) -> Vector3:
	var cam_yaw := PaperDollModel.yaw_of(camera.global_basis) if camera != null else 0.0
	var yaw := deg_to_rad(cam_yaw + sector * 45.0)
	return Vector3(-sin(yaw), 0, -cos(yaw))


# --- Cheats and overlays --------------------------------------------------------------------------

func set_time_scale(s: float) -> void:
	Engine.time_scale = clampf(s, 0.05, 2.0)


func set_hitboxes(on: bool) -> void:
	hitboxes.enabled = on


func set_debug_overlay(on: bool) -> void:
	var o := arena.get_node_or_null("CombatDebugOverlay")
	if o != null and o.has_method("set_overlay_visible"):
		o.call("set_overlay_visible", on)


func toggle_wardrobe() -> void:
	var w := arena.get_node_or_null("MenuLayer/EquipmentPanel") as Control
	if w != null:
		w.visible = not w.visible


# --- Effects --------------------------------------------------------------------------------------

func target() -> Node3D:
	return dummy if dummy != null else player


func target_point() -> Vector3:
	return target().global_position + Vector3(0, 1.0, 0)


func fx_reaction(id: String) -> void:
	if reactions.has(id):
		fx.reaction(target(), reactions[id])


func fx_status(id: StringName) -> void:
	var row: Dictionary = _rows("res://data/defs/statuses").get(String(id), {})
	fx.status(target(), id, float(row.get("duration_sec", 3.0)))


func _on_combat_event(event: Object) -> void:
	if not auto_effects or event == null:
		return
	var result: Object = event.get("result")
	var ctx: Object = event.get("context")
	if result == null or ctx == null:
		return
	var pos := target_point()
	for n in arena.get_children():
		var a := actor(n)
		if a != null and a.actor_id == ctx.get("defender_id"):
			pos = (n as Node3D).global_position + Vector3(0, 1.0, 0)
	if result.get("parried"):
		fx.parry(pos)
	elif result.get("hit"):
		var element: StringName = &"neutral"
		var comps: Variant = result.get("components")
		if comps is Array and not comps.is_empty() and comps[0] is Dictionary:
			element = StringName(comps[0].get("element", &"neutral"))
		fx.hit(pos, element, result.get("quality") == &"critical")


func _exit_tree() -> void:
	Engine.time_scale = 1.0
