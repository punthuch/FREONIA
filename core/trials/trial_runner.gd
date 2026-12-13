## Trial logic (WP-3.2, SYS_TRIAL). Runs one trial@1 (docs/13): counts matching CombatBus
## combat_event payloads until `count`, within `time_limit` seconds (0 = no limit).
## The scene forwards CombatBus.combat_event to on_combat_event() and ticks it.
class_name TrialRunner
extends RefCounted

## Filter keys a trial may use and how each reads a CombatEvent.
const FILTER_KEYS := ["parried", "hit", "broke_poise", "quality", "defender", "attacker", "skill"]

signal finished(trial_id: StringName, passed: bool)

var trial_id: StringName = &""
var status: StringName = &"idle"     # idle | running | passed | failed
var progress: int = 0
var _filter := {}
var _count: int = 0
var _limit: float = 0.0
var _elapsed: float = 0.0

func start(row: Dictionary) -> bool:
	if status == &"running" or not valid_def(row): return false
	trial_id = StringName(row.id)
	_filter = row.condition.filter.duplicate()
	_count = int(row.condition.count)
	_limit = float(row.get("time_limit", 0))
	_elapsed = 0.0
	progress = 0
	status = &"running"
	return true

func on_combat_event(event: CombatEvent) -> void:
	if status != &"running" or event == null or event.context == null or event.result == null: return
	if not _matches(event): return
	progress += 1
	if progress >= _count: _finish(true)

func tick(delta: float) -> void:
	if status != &"running" or _limit <= 0 or not is_finite(delta) or delta <= 0: return
	_elapsed += delta
	if _elapsed + 1e-9 >= _limit: _finish(false)

func abandon() -> void:
	if status == &"running": _finish(false)

func time_left() -> float:
	return maxf(0.0, _limit - _elapsed) if _limit > 0 else INF

func _finish(passed: bool) -> void:
	status = &"passed" if passed else &"failed"
	finished.emit(trial_id, passed)

func _matches(event: CombatEvent) -> bool:
	for key in _filter:
		var want: Variant = _filter[key]
		var have: Variant
		match key:
			"parried": have = event.result.parried
			"hit": have = event.result.hit
			"broke_poise": have = event.result.broke_poise
			"quality": have = String(event.result.quality)
			"defender": have = String(event.context.defender_id)
			"attacker": have = String(event.context.attacker_id)
			"skill": have = String(event.context.skill_id)
		if have != want: return false
	return true

static func valid_def(row: Dictionary) -> bool:
	if row.get("schema") != "trial@1" or not row.get("id") is String or row.id.is_empty(): return false
	var condition: Variant = row.get("condition")
	if not condition is Dictionary or condition.get("event") != "combat_event": return false
	var count: Variant = condition.get("count")
	if not WeaponDef.numeric(count) or count < 1 or floor(count) != count: return false
	if not condition.get("filter") is Dictionary or condition.filter.is_empty(): return false
	for key in condition.filter:
		if key not in FILTER_KEYS: return false
		var value: Variant = condition.filter[key]
		if key in ["parried", "hit", "broke_poise"]:
			if not value is bool: return false
		elif not value is String or value.is_empty(): return false
	var limit: Variant = row.get("time_limit", 0)
	return WeaponDef.numeric(limit) and limit >= 0
