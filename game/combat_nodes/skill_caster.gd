## C-01 scene side: the player's skill slots 1–4 and class burst (T). Reads the skill set from
## data/defs/loadout/<set>.json (skill_set@1), unlocks slots with core Loadout (rank from quest
## flags, trials from the teacher quest), pays and times skills with core SkillExecutor, pays the
## burst from the class resource (ClassResourceBinder sibling), starts the matching action@2 on the
## CombatActor and announces each phase on CombatBus.skill_started. Never computes damage: hits
## resolve through CombatActor.resolve_against with the skill id (ArenaPlayer).
## Carries rank, passed trials and the class resource value between M1 steps (SceneFlow checkpoint).
class_name SkillCaster
extends Node

const SET_DIR := "res://data/defs/loadout"
const PROGRESSION_RULES := "res://data/defs/rules/progression_rules.json"

@export var skill_set_id: String = "warrior_m1_skills"
@export var actor_path: NodePath = NodePath("../CombatActor")
@export var binder_path: NodePath = NodePath("../ClassResource")

var loadout: Loadout
var executor: SkillExecutor
var progression: FixedSkillProgression
var rank: String = ""
var passed_trials: Array[String] = []

var _set := {}
var _ranks: Array = []
var _actor: CombatActor
var _bus: Node
var _defs: DefRegistry
var _executor_resources: Object = null
var _skill_ids := {}      # every slot skill + the burst skill -> true
var _burst_skill: StringName = &""
var _burst_cost := 0
var _ready_ok := false


func _ready() -> void:
	add_to_group(&"checkpoint")
	_ready_ok = setup()


## Loads data and builds Loadout + SkillExecutor. False (and inert) when anything is missing.
func setup() -> bool:
	if _ready_ok:
		return true
	_actor = get_node_or_null(actor_path) as CombatActor
	_bus = get_node_or_null("/root/CombatBus")
	if _actor == null or _bus == null or not _actor.ensure_action_systems():
		return false
	var row: Variant = _read(SET_DIR.path_join(skill_set_id + ".json"))
	if not row is Dictionary or row.get("schema") != "skill_set@1" or not row.get("slots") is Dictionary:
		push_error("SkillCaster: invalid skill set %s" % skill_set_id)
		return false
	_set = row
	progression = FixedSkillProgression.new()
	if not progression.setup(row.get("progression", {})):
		push_error("SkillCaster: invalid progression in %s" % skill_set_id)
		return false
	_defs = DefRegistry.new()
	if not _defs.load_defs():
		push_error("SkillCaster: DefRegistry.load_defs failed: %s" % _defs.load_error)
		return false
	var rules: Variant = _read(PROGRESSION_RULES)
	_ranks = Loadout.rank_ids(rules) if rules is Dictionary else []
	var loadout_row: Variant = _read(SET_DIR.path_join(str(row.get("loadout", "")) + ".json"))
	loadout = Loadout.new()
	if not loadout_row is Dictionary or not loadout.configure(loadout_row, _ranks, _bus):
		push_error("SkillCaster: loadout %s did not configure" % row.get("loadout"))
		return false
	for key in row.slots:
		_skill_ids[StringName(row.slots[key])] = true
	var res_row: Variant = _read("res://data/defs/class_resources".path_join(str(row.get("class_resource", "")) + ".json"))
	if res_row is Dictionary and res_row.get("burst") is Dictionary:
		_burst_skill = StringName(str(res_row.burst.get("skill", "")))
		_burst_cost = int(res_row.burst.get("cost", 0))
		if _burst_skill != &"":
			_skill_ids[_burst_skill] = true
	if not _ensure_executor():
		return false
	if not _actor.action_phase_changed.is_connected(_on_phase):
		_actor.action_phase_changed.connect(_on_phase)
	if not _bus.quest_flag_set.is_connected(_on_quest_flag):
		_bus.quest_flag_set.connect(_on_quest_flag)
	set_rank(str(row.get("rank_initial", "")))
	_equip_unlocked()
	return true


func _physics_process(delta: float) -> void:
	if executor != null:
		executor.tick(delta)


## Skill id placed in a slot by the skill set (shown even while the slot is locked).
func skill_in_slot(index: int) -> StringName:
	return StringName(str(_set.get("slots", {}).get(str(index), "")))


func class_resource_id() -> String:
	return str(_set.get("class_resource", ""))


func burst_skill() -> StringName:
	return _burst_skill


## Uses the skill in slot 1..4. Returns &"ok" or why not: not_ready, locked, empty, busy,
## and SkillExecutor reasons (class_level, mastery, cooldown, cost, unknown_skill).
func request_skill(index: int) -> StringName:
	if not _ready_ok or not _ensure_executor():
		return &"not_ready"
	if not loadout.is_unlocked(index):
		return &"locked"
	var skill := loadout.skill_at(index)
	if skill == &"":
		return &"empty"
	if _actor.get_action_phase() != &"idle":
		return &"busy"
	var reason := executor.check(skill)
	if reason != &"ok":
		return reason
	# Cost and cooldown first (atomic in core), then the action; the action itself costs nothing.
	if executor.use(skill).is_empty():
		return &"cost"
	if not _actor.start_action(skill):
		return &"busy"
	return &"ok"


## Class burst (T): needs the class resource full enough for the burst cost. &"ok" or a reason:
## not_ready, no_burst, busy, cost.
func request_burst() -> StringName:
	if not _ready_ok:
		return &"not_ready"
	var res := _class_resource()
	if _burst_skill == &"" or res == null:
		return &"no_burst"
	if _actor.get_action_phase() != &"idle":
		return &"busy"
	if res.current < _burst_cost:
		return &"cost"
	if not res.spend(_burst_cost):
		return &"cost"
	if not _actor.start_action(_burst_skill):
		return &"busy"
	return &"ok"


func cooldown_sec(skill: StringName) -> float:
	if executor == null:
		return 0.0
	var hz := float(_defs.combat_rules.get("action_hz", 60))
	return float(executor.cooldown_ticks(skill)) / maxf(1.0, hz)


## Only raises the rank (ranks never go down), then re-checks the slots.
func set_rank(next: String) -> void:
	if next == "" or not next in _ranks:
		return
	if rank == "" or _ranks.find(next) > _ranks.find(rank):
		rank = next
	_refresh()


func on_trial_passed(trial_id: StringName) -> void:
	var id := String(trial_id)
	if not id in passed_trials:
		passed_trials.append(id)
	_refresh()


func _refresh() -> void:
	if loadout == null:
		return
	loadout.refresh(rank, passed_trials)
	_equip_unlocked()


func _equip_unlocked() -> void:
	var known: Array = []
	for key in _set.get("slots", {}):
		known.append(String(_set.slots[key]))
	for index in loadout.slot_indices():
		if loadout.is_unlocked(index) and loadout.skill_at(index) == &"":
			var skill := skill_in_slot(index)
			if skill != &"":
				loadout.equip(index, skill, known)


func _on_quest_flag(flag: StringName, value: Variant) -> void:
	var ranks: Dictionary = _set.get("rank_flags", {})
	if bool(value) and ranks.has(String(flag)):
		set_rank(str(ranks[String(flag)]))


func _on_phase(actor_id: StringName, action_id: StringName, phase: StringName) -> void:
	if actor_id != _actor.actor_id or not _skill_ids.has(action_id) or phase == &"idle":
		return
	_bus.skill_started.emit(actor_id, action_id, phase)


## The CombatActor rebuilds ActorResources when attributes change; follow it.
func _ensure_executor() -> bool:
	if _actor.resources == null:
		return false
	if executor != null and _executor_resources == _actor.resources:
		return true
	var next := SkillExecutor.new()
	if not next.setup(_defs, _actor.resources, progression):
		push_error("SkillCaster: SkillExecutor.setup failed")
		return false
	executor = next
	_executor_resources = _actor.resources
	return true


func _class_resource() -> ClassResource:
	var binder := get_node_or_null(binder_path)
	if binder == null:
		return null
	var res: Variant = binder.get("resource")
	return res as ClassResource if res is ClassResource and String(binder.get("resource_id")) == class_resource_id() else null


# --- SceneFlow checkpoint (carried between M1 steps) ---

func checkpoint_key() -> String:
	return "skills"


func checkpoint_save() -> Dictionary:
	var res := _class_resource()
	return {"rank": rank, "trials": passed_trials.duplicate(), "spirit": res.current if res != null else 0}


func checkpoint_load(state: Dictionary) -> bool:
	if not state.get("trials", []) is Array:
		return false
	set_rank(str(state.get("rank", "")))
	for t in state.trials:
		on_trial_passed(StringName(str(t)))
	var res := _class_resource()
	var spirit := int(state.get("spirit", 0))
	if res != null and spirit > res.current:
		res.restore(spirit)
	return true


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
