## C-04 scene side: the player's PlayerGrowth. Defeated or freed enemies give EXP (exp_rewards@1),
## quest rewards add EXP and mastery, the player's landed hits train mastery. A level-up updates the
## CombatActor's maxima from the new attributes (current values keep their ratio), and is announced
## (banner + sound via SkillFx). Carries between M1 steps and into the save file (SceneFlow checkpoint
## key "growth"). Dev profile: F8 gives 100 EXP (admin cheat).
class_name GrowthBinder
extends Node

signal level_up(level: int)

const EXP_RULES := "res://data/defs/rules/exp_rules.json"
const REWARDS := "res://data/defs/rules/exp_rewards.json"
const COMBAT_RULES := "res://data/defs/rules/combat_rules.json"
const SKILLS_DIR := "res://data/defs/skills"
const DerivedStats = preload("res://core/attributes/derived_stats.gd")

@export var actor_path: NodePath = NodePath("../CombatActor")

var growth: PlayerGrowth
var _actor: CombatActor
var _bus: Node
var _skills := {}
var _counted := {}     # enemy actor ids already rewarded (death and freed may both fire)


func _ready() -> void:
	add_to_group(&"checkpoint")
	_actor = get_node_or_null(actor_path) as CombatActor
	_bus = get_node_or_null("/root/CombatBus")
	if _actor == null or _bus == null or not _actor.ensure_action_systems():
		return
	growth = PlayerGrowth.new()
	if not growth.setup(_actor.attributes, _read(EXP_RULES), _read(REWARDS), _read(COMBAT_RULES)):
		push_error("GrowthBinder: PlayerGrowth.setup failed")
		growth = null
		return
	for file in DirAccess.get_files_at(SKILLS_DIR):
		var row: Variant = _read(SKILLS_DIR.path_join(file))
		if row is Dictionary and row.has("id"):
			_skills[StringName(row.id)] = row
	growth.leveled_up.connect(_on_level_up)
	# Any attribute change (allocation, retrain, a loaded state, equipment modifiers) updates maxima.
	_actor.attributes.changed.connect(_queue_refresh)
	_bus.actor_died.connect(_on_actor_died)
	_bus.combat_event.connect(_on_combat_event)
	if _bus.has_signal("boss_freed"):
		_bus.boss_freed.connect(func(boss: StringName) -> void: _reward(boss))


## Quest rewards ({"exp", "mastery": {id: levels}}) from QuestRunner.completed.
func on_quest_completed(_quest_id: StringName, rewards: Dictionary) -> void:
	if growth == null:
		return
	growth.add_exp(int(rewards.get("exp", 0)))
	var ms: Variant = rewards.get("mastery", {})
	if ms is Dictionary:
		for id in ms:
			var t: MasteryTrack = growth.masteries.get(StringName(id))
			if t != null:
				for _i in int(ms[id]):
					t.add_xp(t.xp_to_next() - t.xp)


func _on_actor_died(actor_id: StringName) -> void:
	if actor_id != _actor.actor_id:
		_reward(actor_id)


func _reward(enemy_actor: StringName) -> void:
	if growth == null or _counted.has(enemy_actor):
		return
	_counted[enemy_actor] = true
	var def_id := enemy_actor
	var host := _find_host(enemy_actor)
	if host != null and "enemy_id" in host and StringName(host.get("enemy_id")) != &"":
		def_id = host.get("enemy_id")
	growth.defeated(def_id)
	# Respawned enemies reuse their id; allow them to count again later.
	get_tree().create_timer(1.0, false).timeout.connect(func() -> void: _counted.erase(enemy_actor))


func _on_combat_event(event: CombatEvent) -> void:
	if growth == null or event == null or event.context == null or event.result == null:
		return
	if event.context.attacker_id != _actor.actor_id:
		return
	growth.record_hit(event.result, _skills.get(event.context.skill_id, {}), event.context.weapon_id)


func _on_level_up(lv: int) -> void:
	refresh_actor()
	var fx := get_tree().current_scene.find_child("SkillFx", true, false) if get_tree().current_scene != null else null
	if fx != null and fx.has_method("banner"):
		fx.call("banner", tr("HUD_LEVEL_UP") % lv, Color("#ffcf5a"), 1.4)
		fx.call("play_sound", "gong", null, -6.0)
	level_up.emit(lv)
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null and flow.has_method("save_now"):
		flow.call("save_now")


var _refresh_queued := false

func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	(func() -> void:
		_refresh_queued = false
		refresh_actor()).call_deferred()


## New attributes -> new maxima (ratio kept, docs/03 rule 6).
func refresh_actor() -> void:
	if _actor == null or _actor.resources == null:
		return
	var d: Dictionary = DerivedStats.calculate(_actor.snapshot_attrs())
	_actor.resources.update_maxima({"max_hp": int(d.max_hp), "max_mp": int(d.max_mp), "max_stamina": int(d.max_stamina)})


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if growth != null and k != null and k.pressed and not k.echo and k.keycode == KEY_F8 \
			and FeatureFlags.enabled(&"combat_debug_overlay"):
		growth.add_exp(100)
		get_viewport().set_input_as_handled()


func _find_host(actor_id: StringName) -> Node:
	var root_node := get_tree().current_scene if get_tree().current_scene != null else get_parent().get_parent()
	for ca in root_node.find_children("CombatActor", "", true, false):
		if StringName(ca.get("actor_id")) == actor_id:
			return ca.get_parent()
	return null


# --- SceneFlow checkpoint ---

func checkpoint_key() -> String:
	return "growth"


func checkpoint_save() -> Dictionary:
	return growth.save_data() if growth != null else {}


func checkpoint_load(state: Dictionary) -> bool:
	if growth == null or state.is_empty():
		return state.is_empty()
	var ok := growth.load_data(state)
	if ok:
		refresh_actor()
	return ok


func _read(path: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return v if v is Dictionary else {}
