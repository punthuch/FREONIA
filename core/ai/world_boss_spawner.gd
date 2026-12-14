## WP-4.B: offline schedule for อสูรเจ้าถิ่น (SYS_WORLD_BOSS, docs/10 and docs/15). One spawner per boss
## spawn point. After a kill the next spawn is a seeded random time in [respawn_min_sec, respawn_max_sec];
## when it is due the spawner emits `spawned` with the map-wide announcement key. 60 Hz ticks,
## deterministic for a given RNG seed. P5: the server owns this schedule; the client never decides it.
class_name WorldBossSpawner
extends RefCounted

signal spawned(boss_id: StringName, announce_key: String)

var boss_id: StringName = &""
var alive := false

var _hz := 0
var _min := 0
var _max := 0
var _announce := ""
var _left := 0
var _fraction := 0.0
var _rng: RandomNumberGenerator

## "" when the enemy@1 row's boss.world block is valid.
static func world_error(row: Variant) -> String:
	if not row is Dictionary or not row.get("boss") is Dictionary or not row.boss.get("world") is Dictionary:
		return "world boss: missing boss.world block"
	var w: Dictionary = row.boss.world
	for key in ["respawn_min_sec", "respawn_max_sec"]:
		var v: Variant = w.get(key)
		if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(v) or v != floor(v) or v <= 0:
			return "%s: boss.world.%s must be a whole number of seconds > 0" % [row.get("id"), key]
	if w.respawn_max_sec < w.respawn_min_sec: return "%s: respawn_max_sec < respawn_min_sec" % row.get("id")
	if not w.get("announce_key") is String or w.announce_key.is_empty(): return "%s: boss.world.announce_key missing" % row.get("id")
	return ""

## first_spawn_sec: delay before the first spawn (0 = spawn on the first advance()).
func setup(row: Dictionary, hz: int, rng: RandomNumberGenerator, first_spawn_sec: int = 0) -> bool:
	if _hz > 0 or hz <= 0 or rng == null or first_spawn_sec < 0 or world_error(row) != "": return false
	if not row.get("id") is String or row.id.is_empty(): return false
	boss_id = StringName(row.id)
	_hz = hz
	_min = int(row.boss.world.respawn_min_sec)
	_max = int(row.boss.world.respawn_max_sec)
	_announce = row.boss.world.announce_key
	_rng = rng
	_left = first_spawn_sec * hz
	return true

## Whole seconds until the next spawn (0 while alive or due).
func seconds_left() -> int:
	@warning_ignore("integer_division")
	return 0 if alive or _hz <= 0 else (_left + _hz - 1) / _hz

func advance(delta: float) -> void:
	if _hz <= 0 or alive or not is_finite(delta) or delta < 0: return
	_fraction += minf(delta, float(_max) + 1.0) * _hz
	var steps := floori(_fraction + 1e-9)
	_fraction = maxf(0.0, _fraction - steps)
	_left = maxi(0, _left - steps)
	if _left == 0:
		alive = true
		_fraction = 0.0
		spawned.emit(boss_id, _announce)

## The boss died: schedule the next spawn. Ignored while not alive.
func on_killed() -> void:
	if _hz <= 0 or not alive: return
	alive = false
	_left = _rng.randi_range(_min, _max) * _hz
	_fraction = 0.0
