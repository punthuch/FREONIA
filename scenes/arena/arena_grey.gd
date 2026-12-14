## Grey-box hitbox arena: CombatBus → floating damage, hit-stop, debug overlay, ASM anim bridges.
## WP-2.2: InputRouter dodge → PlayerController.request_dodge.
## WP-2.8: jab on ASM, hitbox on active, PoiseTracker via CombatActor, hit-stop visual-only.
## WP-2.3: lock_on + stick cam_rotate → IsoTestCamera.
## WP-2.12: flat navmesh for click-to-move.
## WP-2.9: TrainingDummy + SoldierSpear via EnemyController / EnemyBrain.
extends Node3D

const QuestDirectorScript := preload("res://game/quest/quest_director.gd")
const NpcScript := preload("res://game/npc/npc.gd")
## WP-3.9: where the warrior teacher stands in the arena (corner, clear of the enemies).
const TEACHER_POSITION := Vector3(-6.0, 1.0, -6.0)
const ClassResourceBinderScript := preload("res://game/combat_nodes/class_resource_binder.gd")
## WP-4.1 greybox: which class resource the player carries ("" = none, the warrior's own
## FightingSpirit is not on main yet). F6 cycles through them during a playtest.
## C-01: the warrior carries จิตนักรบ (warrior_spirit), which fills the class burst (T).
@export var player_class_resource: String = "warrior_spirit"
const CLASS_RESOURCE_CYCLE: Array[String] = ["warrior_spirit", "", "hunter_instinct", "sorcerer_mystic", "sage_essence", "artisan_mechanical"]
const SkillTreePanelScript := preload("res://ui/menus/skill_tree_panel.gd")
const PlayerEquipmentScript := preload("res://game/equipment/player_equipment.gd")
const EquipmentPanelScript := preload("res://ui/menus/equipment_panel.gd")
const CombatHudScript := preload("res://ui/hud/combat_hud.gd")
const FLOATING_SCENE := preload("res://ui/hud/floating_damage_number.tscn")
const InputRouterScript := preload("res://game/input/input_router.gd")
const ActionAnimBridgeScript := preload("res://game/combat_nodes/action_anim_bridge.gd")
const HitStopControllerScript := preload("res://game/combat_nodes/hit_stop_controller.gd")
const CombatDebugOverlayScript := preload("res://ui/hud/combat_debug_overlay.gd")
const ArenaNavBakeScript := preload("res://game/world/arena_nav_bake.gd")

@onready var player: CharacterBody3D = $Player
@onready var dummy: Node3D = $TrainingDummy
@onready var soldier: Node3D = get_node_or_null("SoldierSpear")
@onready var camera: Camera3D = $IsoTestCamera

var combat_bus: Node
var input_router: Node = null
var hit_stop: HitStopController = null
var debug_overlay: CanvasLayer = null


func _ready() -> void:
	combat_bus = get_node_or_null("/root/CombatBus")
	if combat_bus == null:
		push_error("ArenaGrey: CombatBus autoload missing")
		return
	if not combat_bus.combat_event.is_connected(_on_combat_event):
		combat_bus.combat_event.connect(_on_combat_event)
	_ensure_floor_no_fade()
	_ensure_teacher()
	_ensure_navigation()
	_ensure_input_router()
	_ensure_anim_bridges_and_hit_stop()
	_ensure_debug_overlay()
	_ensure_hud()
	_ensure_quest_director()
	_ensure_class_resource()
	_ensure_skill_caster()
	_ensure_growth()
	_ensure_wai_khru()
	_ensure_skill_tree_panel()
	_ensure_equipment()
	_ensure_paper_dolls()
	_ensure_juice()
	if player != null:
		player.set("camera_path", NodePath("../IsoTestCamera"))
	call_deferred("_sync_navigation_map")


func _ensure_navigation() -> void:
	ArenaNavBakeScript.ensure_region(self, get_node_or_null("Floor") as Node3D)


## Re-bakes the navmesh, e.g. after adding a `nav_obstacle` body at runtime.
func rebake_navigation() -> void:
	_ensure_navigation()
	await _sync_navigation_map()


func _sync_navigation_map() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var world := get_world_3d()
	if world != null:
		NavigationServer3D.map_force_update(world.get_navigation_map())


func _ensure_floor_no_fade() -> void:
	var floor_body := get_node_or_null("Floor")
	if floor_body != null and not floor_body.is_in_group(&"no_camera_fade"):
		floor_body.add_to_group(&"no_camera_fade")


func _ensure_input_router() -> void:
	input_router = get_node_or_null("InputRouter")
	if input_router == null:
		input_router = InputRouterScript.new()
		input_router.name = "InputRouter"
		add_child(input_router)
	if input_router.has_signal("combat_request") and not input_router.combat_request.is_connected(_on_combat_request):
		input_router.combat_request.connect(_on_combat_request)
	if input_router.has_signal("cam_rotate_vector") and not input_router.cam_rotate_vector.is_connected(_on_cam_rotate_vector):
		input_router.cam_rotate_vector.connect(_on_cam_rotate_vector)


func _ensure_anim_bridges_and_hit_stop() -> void:
	hit_stop = get_node_or_null("HitStop") as HitStopController
	if hit_stop == null:
		hit_stop = HitStopControllerScript.new() as HitStopController
		hit_stop.name = "HitStop"
		add_child(hit_stop)
	for host in [player, dummy, soldier]:
		if host == null:
			continue
		var bridge := host.get_node_or_null("ActionAnimBridge") as ActionAnimBridge
		if bridge == null:
			bridge = ActionAnimBridgeScript.new() as ActionAnimBridge
			bridge.name = "ActionAnimBridge"
			host.add_child(bridge)
		hit_stop.register_bridge(bridge)


## WP-V.11: hit-stop by quality, parry slow motion, shake, squash, sparks and chain shards.
func _ensure_juice() -> void:
	if get_node_or_null("Juice") != null:
		return
	var juice := Juice.new()
	juice.name = "Juice"
	juice.camera = camera
	juice.hit_stop = hit_stop
	add_child(juice)
	if get_node_or_null("SkillFx") == null:
		# C-02: skill, combo and burst presentation + positional hit sounds.
		var fx := SkillFxPlayer.new()
		fx.name = "SkillFx"
		fx.camera = camera
		fx.juice = juice
		add_child(fx)


func _ensure_debug_overlay() -> void:
	debug_overlay = get_node_or_null("CombatDebugOverlay") as CanvasLayer
	if debug_overlay == null:
		debug_overlay = CombatDebugOverlayScript.new() as CanvasLayer
		debug_overlay.name = "CombatDebugOverlay"
		debug_overlay.set("player_path", NodePath("../Player"))
		debug_overlay.set("target_path", NodePath("../TrainingDummy"))
		debug_overlay.set("visible_on_start", FeatureFlags.enabled(&"combat_debug_overlay"))
		add_child(debug_overlay)


func _ensure_teacher() -> void:
	if get_node_or_null("TeacherWarrior") != null:
		return
	var npc := NpcScript.new() as StaticBody3D
	npc.name = "TeacherWarrior"
	npc.set("npc_id", &"npc_teacher_warrior")
	npc.collision_layer = PhysicsLayers.WORLD
	npc.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 2.0, 0.8)
	shape.shape = box
	npc.add_child(shape)
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.9
	mesh.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.45, 0.85)
	mesh.material_override = mat
	npc.add_child(mesh)
	add_child(npc)
	npc.global_position = TEACHER_POSITION


func _ensure_skill_tree_panel() -> void:
	if get_node_or_null("MenuLayer") != null:
		return
	var layer := CanvasLayer.new()
	layer.name = "MenuLayer"
	layer.layer = 30
	add_child(layer)
	var panel := SkillTreePanelScript.new()
	panel.position = Vector2(40, 40)
	layer.add_child(panel)


## WP-A.2b: player inventory linked to the warrior's look, and the I picker (outfit + weapon).
## WP-A.2s/A.2g: every actor is drawn as a 2D paper doll when its art folder (paperdoll_characters.json)
## has a rig; otherwise it keeps its 3D stand-in.
const PAPERDOLL_CHARACTERS := "res://data/defs/visual/paperdoll_characters.json"


## The paper-doll art folder for an actor id ("" when none is listed). soldier_spear_2 -> soldier_spear.
static func paper_doll_art(actor_id: StringName) -> String:
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAPERDOLL_CHARACTERS)) if FileAccess.file_exists(PAPERDOLL_CHARACTERS) else null
	if not table is Dictionary or not table.get("actors") is Dictionary:
		return ""
	var id := String(actor_id)
	if not table.actors.has(id):
		var cut := id.rfind("_")
		if cut > 0 and id.substr(cut + 1).is_valid_int():
			id = id.substr(0, cut)
	return String(table.actors.get(id, ""))


static func paper_doll_weapons() -> String:
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAPERDOLL_CHARACTERS)) if FileAccess.file_exists(PAPERDOLL_CHARACTERS) else null
	return String(table.get("weapons_root", "res://assets/paperdoll/weapons")) if table is Dictionary else "res://assets/paperdoll/weapons"


## Draws one actor (a CharacterBody3D with CombatActor and MeshInstance3D/Visual) as its paper doll.
## True when its art exists and the doll is in place.
func apply_paper_doll(actor_node: Node) -> bool:
	var ca := actor_node.get_node_or_null("CombatActor") if actor_node != null else null
	var visual := actor_node.get_node_or_null("MeshInstance3D/Visual") if actor_node != null else null
	if ca == null or visual == null or not visual.has_method("use_paper_doll"):
		return false
	var art := paper_doll_art(StringName(ca.get("actor_id")))
	return art != "" and visual.call("use_paper_doll", art, paper_doll_weapons())


func _ensure_paper_dolls() -> void:
	for n in get_children():
		if n != player and n is CharacterBody3D:
			apply_paper_doll(n)


func _ensure_equipment() -> void:
	if player == null or player.get_node_or_null("PlayerEquipment") != null:
		return
	apply_paper_doll(player)
	var eq: PlayerEquipment = PlayerEquipmentScript.new()
	eq.name = "PlayerEquipment"
	player.add_child(eq)
	var rewards := ItemRewardBinder.new()     # C-06: clothes earned in play
	rewards.name = "ItemRewards"
	player.add_child(rewards)
	var layer := get_node_or_null("MenuLayer")
	if layer == null:
		return
	var panel: EquipmentPanel = EquipmentPanelScript.new()
	panel.name = "EquipmentPanel"
	panel.equipment = eq
	# WP-V.15: pinned to the right edge so it never runs off a 16:9 screen.
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -16.0
	panel.offset_top = 40.0
	layer.add_child(panel)


func _ensure_class_resource() -> void:
	if player == null or player.get_node_or_null("ClassResource") != null:
		return
	var binder := ClassResourceBinderScript.new()
	binder.name = "ClassResource"
	binder.set("resource_id", player_class_resource)
	player.add_child(binder)


## Debug (greybox playtest): F6 switches the player's class resource so its HUD bar and gains
## can be tried. Returns the new resource id.
func cycle_class_resource() -> String:
	var binder := player.get_node_or_null("ClassResource") if player != null else null
	if binder == null:
		return ""
	var at := CLASS_RESOURCE_CYCLE.find(String(binder.get("resource_id")))
	var next := CLASS_RESOURCE_CYCLE[(at + 1) % CLASS_RESOURCE_CYCLE.size()]
	binder.call("bind", next)
	return next


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F6 \
			and FeatureFlags.enabled(&"class_resource_cycle"):
		cycle_class_resource()
		get_viewport().set_input_as_handled()


## C-01: skill slots 1–4 and the class burst on the player; trials from the teacher quest unlock slots.
func _ensure_skill_caster() -> void:
	if player == null or player.get_node_or_null("SkillCaster") != null:
		return
	var caster := SkillCaster.new()
	caster.name = "SkillCaster"
	player.add_child(caster)
	var director := get_node_or_null("QuestDirector")
	if director != null and director.has_signal("trial_passed"):
		director.connect("trial_passed", caster.on_trial_passed)


## C-04: EXP, levels, attribute points and mastery for the player; quest rewards feed it.
func _ensure_growth() -> void:
	if player == null or player.get_node_or_null("Growth") != null:
		return
	var binder := GrowthBinder.new()
	binder.name = "Growth"
	player.add_child(binder)
	var director := get_node_or_null("QuestDirector")
	var runner: Variant = director.get("quests") if director != null else null
	if runner is QuestRunner and not (runner as QuestRunner).completed.is_connected(binder.on_quest_completed):
		(runner as QuestRunner).completed.connect(binder.on_quest_completed)
	if get_node_or_null("AttributePanel") == null:
		var panel := AttributePanel.new()
		panel.name = "AttributePanel"
		add_child(panel)
		panel.bind(binder)


## C-05: hold V to perform the wai khru (buff before a fight).
func _ensure_wai_khru() -> void:
	if player == null or player.get_node_or_null("WaiKhru") != null:
		return
	var w := WaiKhruPerformer.new()
	w.name = "WaiKhru"
	player.add_child(w)


func _ensure_quest_director() -> void:
	if get_node_or_null("QuestDirector") != null:
		return
	var director := QuestDirectorScript.new()
	director.name = "QuestDirector"
	add_child(director)


func _ensure_hud() -> void:
	var hud := get_node_or_null("CombatHud")
	if hud == null:
		hud = CombatHudScript.new()
		hud.name = "CombatHud"
		add_child(hud)
	var actor := player.get_node_or_null("CombatActor") as CombatActor if player != null else null
	if actor != null:
		actor.publish_resources()


func _on_combat_request(action_id: StringName) -> void:
	if action_id == &"lock_on":
		if camera != null and camera.has_method("toggle_lock_on"):
			camera.call("toggle_lock_on")
		return
	if player == null:
		return
	if action_id == &"dodge" and player.has_method("request_dodge"):
		player.call("request_dodge")
	elif action_id in [&"atk_a", &"atk_b", &"atk_c", &"atk_d"] and player.has_method("request_attack"):
		player.call("request_attack", action_id)
	elif action_id in [&"skill_1", &"skill_2", &"skill_3", &"skill_4", &"class_burst"]:
		var caster := player.get_node_or_null("SkillCaster") as SkillCaster
		if caster == null:
			return
		if action_id == &"class_burst":
			caster.request_burst()
		else:
			caster.request_skill(int(String(action_id).trim_prefix("skill_")))


func _on_cam_rotate_vector(vector: Vector2) -> void:
	if camera == null or not camera.has_method("apply_cam_rotate_vector"):
		return
	camera.call("apply_cam_rotate_vector", vector, get_process_delta_time())


## The 3D node that carries the CombatActor with this id (a spawned enemy, a boss, a boss chain).
func _actor_host(actor_id: StringName) -> Node3D:
	for ca in find_children("CombatActor", "", true, false):
		if StringName(ca.get("actor_id")) == actor_id and ca.get_parent() is Node3D:
			return ca.get_parent() as Node3D
	return null


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.result == null:
		return
	var spawn_pos := global_position
	var defender_id: StringName = &""
	if event.context != null:
		defender_id = event.context.defender_id
	if defender_id == &"training_dummy" and dummy != null:
		spawn_pos = dummy.global_position
	elif defender_id == &"soldier_spear" and soldier != null:
		spawn_pos = soldier.global_position
	elif defender_id == &"player" and player != null:
		spawn_pos = player.global_position
	elif _actor_host(defender_id) != null:
		spawn_pos = _actor_host(defender_id).global_position
	elif dummy != null:
		spawn_pos = dummy.global_position
	var floater: Node3D = FLOATING_SCENE.instantiate() as Node3D
	add_child(floater)
	if floater.has_method("setup"):
		floater.call("setup", event.result.damage, spawn_pos, event.result.quality, event.result.parried)
