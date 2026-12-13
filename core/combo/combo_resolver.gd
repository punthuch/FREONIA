class_name ComboResolver
extends RefCounted

var _defs: Dictionary
var _history: Array[StringName] = []
var _times: Array[float] = []
var _limit: int = 0
var _gap: float = 0.0

func _init(registry: DefRegistry) -> void:
	_defs = registry.combos.duplicate(true)
	for row in _defs.values():
		_limit = maxi(_limit, row.sequence.size())
		_gap = maxf(_gap, row.max_gap)

func _reset() -> void:
	_history.clear()
	_times.clear()

func push(family: StringName, t: float) -> StringName:
	if not is_finite(t) or family not in [&"atk_a", &"atk_b", &"atk_c", &"atk_d"] or (not _times.is_empty() and t < _times.back()):
		_reset()
		return &""
	if not _times.is_empty() and t - _times.back() > _gap + 1e-9: _reset()
	_history.append(family)
	_times.append(t)
	if _history.size() > _limit:
		_history.pop_front()
		_times.pop_front()
	for row in _defs.values():
		var start: int = _history.size() - row.sequence.size()
		if start < 0: continue
		var matches := true
		for i in range(start, _history.size()):
			if _history[i] != row.sequence[i - start] or (i > start and _times[i] - _times[i - 1] > row.max_gap + 1e-9):
				matches = false
				break
		if matches:
			_reset()
			return row.id
	return &""
