## Per-actor skill use (WP-2.6): requirements, cooldown, cost. Pure RefCounted, tick-based at action_hz.
## check() explains a refusal; use() is atomic: a refused use changes nothing.
class_name SkillExecutor
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")
const COST_KEYS := {"sta": &"sta", "mp": &"mp"}
const RENAMED_COST_KEYS := {"stamina": "sta", "mana": "mp"}
const TIMING_KEYS := ["windup", "active", "recovery"]

var _skills := {}
var _resources: ActorResources
var _progression: SkillProgression
var _hz: int = 0
var _cooldowns := {}
var _elapsed: float = 0.0

func setup(defs: DefRegistry, resources: ActorResources, progression: SkillProgression) -> bool:
	if _hz > 0 or defs == null or resources == null or progression == null: return false
	var hz: Variant = defs.combat_rules.get("action_hz")
	if not WeaponDef.numeric(hz) or hz <= 0 or floor(hz) != hz: return false
	var pending := {}
	for id in defs.skills:
		var skill: Dictionary = defs.skills[id]
		if skill.get("kind") != "active": continue
		if not valid_active(skill): return false
		var cost := {}
		for key in skill.cost: cost[COST_KEYS[key]] = int(skill.cost[key])
		pending[StringName(id)] = {
			"mastery": StringName(skill.mastery),
			"class_level": int(skill.requires.class_level),
			"mastery_level": int(skill.requires.mastery),
			"cost": cost,
			"cooldown_ticks": Rounding.round_away(skill.cooldown * hz),
			"timing": {"windup": float(skill.timing.windup), "active": float(skill.timing.active),
				"recovery": float(skill.timing.recovery)},
		}
	_skills = pending
	_resources = resources
	_progression = progression
	_hz = int(hz)
	return true

## &"ok" or the first failing reason: unknown_skill, class_level, mastery, cooldown, cost.
func check(skill_id: StringName) -> StringName:
	if _hz <= 0 or not _skills.has(skill_id): return &"unknown_skill"
	var skill: Dictionary = _skills[skill_id]
	if _progression.class_level() < skill.class_level: return &"class_level"
	if _progression.mastery_level(skill.mastery) < skill.mastery_level: return &"mastery"
	if cooldown_ticks(skill_id) > 0: return &"cooldown"
	if _resources.dead: return &"cost"
	for key in skill.cost:
		if _resources.current(key) < skill.cost[key]: return &"cost"
	return &"ok"

func can_use(skill_id: StringName) -> bool:
	return check(skill_id) == &"ok"

## Spends cost, starts cooldown and returns {skill_id, windup, active, recovery} (seconds)
## for ActionStateMachine. Returns {} and changes nothing when refused.
func use(skill_id: StringName) -> Dictionary:
	if not can_use(skill_id): return {}
	var skill: Dictionary = _skills[skill_id]
	if not _resources.spend_many(skill.cost.duplicate()): return {}
	if skill.cooldown_ticks > 0: _cooldowns[skill_id] = skill.cooldown_ticks
	return skill.timing.merged({"skill_id": skill_id})

func cooldown_ticks(skill_id: StringName) -> int:
	return _cooldowns.get(skill_id, 0)

func tick(delta: float) -> void:
	if _hz <= 0 or not is_finite(delta) or delta <= 0: return
	_elapsed += delta * _hz
	var steps := floori(_elapsed + 1e-9)
	_elapsed = maxf(0, _elapsed - steps)
	if steps == 0: return
	for id in _cooldowns.keys():
		_cooldowns[id] -= steps
		if _cooldowns[id] <= 0: _cooldowns.erase(id)

## Schema for skills with "kind" (docs/03, docs/13). Only "active" is executable in P2.
static func valid_active(skill: Dictionary) -> bool:
	return active_error(skill).is_empty()

## "" when valid, otherwise a readable reason (DefRegistry.load_error reports it).
static func active_error(skill: Dictionary) -> String:
	var id := str(skill.get("id", "?"))
	if skill.get("kind") != "active": return "%s: kind must be \"active\"" % id
	if not skill.get("mastery") is String or skill.mastery.is_empty(): return "%s: mastery must be a non-empty string" % id
	if not skill.get("cost") is Dictionary or skill.cost.is_empty(): return "%s: cost must be a non-empty object" % id
	for key in skill.cost:
		if RENAMED_COST_KEYS.has(key):
			return "%s: cost key \"%s\" was renamed to \"%s\" (resource IDs are hp/mp/sta)" % [id, key, RENAMED_COST_KEYS[key]]
		if not COST_KEYS.has(key): return "%s: unknown cost key \"%s\" (use sta or mp)" % [id, key]
		if not _whole(skill.cost[key], 0): return "%s: cost.%s must be a whole number >= 0" % [id, key]
	if not WeaponDef.numeric(skill.get("cooldown")) or skill.cooldown < 0: return "%s: cooldown must be >= 0" % id
	if not skill.get("requires") is Dictionary: return "%s: requires must be an object" % id
	if not _whole(skill.requires.get("class_level"), 0) or not _whole(skill.requires.get("mastery"), 0) \
			or skill.requires.mastery > 100:
		return "%s: requires.class_level >= 0 and requires.mastery 0..100 (whole numbers)" % id
	if not skill.get("timing") is Dictionary: return "%s: timing must be an object" % id
	for key in TIMING_KEYS:
		if not WeaponDef.numeric(skill.timing.get(key)) or skill.timing[key] < 0: return "%s: timing.%s must be >= 0" % [id, key]
	if skill.timing.active <= 0: return "%s: timing.active must be > 0" % id
	return ""

static func _whole(value: Variant, minimum: int) -> bool:
	return WeaponDef.numeric(value) and value >= minimum and floor(value) == value
