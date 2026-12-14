## WP-4.2 preview panel: shows the four P4 class trees (data/defs/skill_trees) by branch and tier
## with each node's requirements, and which nodes a preview state would unlock (SkillTree.check).
## Toggle with the `skills` action (K). Working English IDs only: Thai skill names and secret arts
## wait for the owner (docs/06 Q-15). Read-only; nothing here changes game state.
class_name SkillTreePanel
extends PanelContainer

const TREES_DIR := "res://data/defs/skill_trees"
const PROGRESSION_PATH := "res://data/defs/rules/progression_rules.json"

var trees := {}               # tree id -> SkillTree
var _rows := {}               # tree id -> skill_tree@1 row
var _ranks: Array = []
var _rank_labels: Array = []
var current_tree: StringName = &""
var preview := {"rank": "", "class_level": 1, "masteries": {}}

var _tabs: HBoxContainer
var _rank_pick: OptionButton
var _level_spin: SpinBox
var _mastery_spin: SpinBox
var _grid: HBoxContainer


func _ready() -> void:
	_load()
	_build()
	if not _rows.is_empty():
		show_tree(StringName(_rows.keys()[0]))
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(&"skills") and event.is_action_pressed(&"skills") and FeatureFlags.enabled(&"skill_tree_preview"):
		visible = not visible
		get_viewport().set_input_as_handled()


## Shows one tree (e.g. &"tree_hunter"). Returns false for an unknown id.
func show_tree(tree_id: StringName) -> bool:
	if not trees.has(tree_id):
		return false
	current_tree = tree_id
	_refresh()
	return true


## Preview state for unlock marks: rank index (0 = first rank), class level, and one mastery
## level applied to every mastery of the tree.
func set_preview(rank_index: int, class_level: int, mastery_level: int) -> void:
	preview.rank = _ranks[clampi(rank_index, 0, _ranks.size() - 1)] if not _ranks.is_empty() else ""
	preview.class_level = class_level
	var masteries := {}
	if _rows.has(current_tree):
		for b in _rows[current_tree].branches:
			for m in b.masteries:
				masteries[m] = mastery_level
	preview.masteries = masteries
	_refresh()


## Node ids the preview state unlocks in the current tree.
func unlocked_now() -> Array[StringName]:
	if not trees.has(current_tree):
		return []
	return (trees[current_tree] as SkillTree).unlocked(preview)


func _load() -> void:
	var prog: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROGRESSION_PATH))
	if prog is Dictionary:
		_ranks = Loadout.rank_ids(prog)
		for r in prog.get("ranks", []):
			_rank_labels.append(String(r.get("label_th", r.get("id", ""))))
	preview.rank = _ranks[0] if not _ranks.is_empty() else ""
	for file in DirAccess.get_files_at(TREES_DIR):
		if not file.ends_with(".json"):
			continue
		var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(TREES_DIR.path_join(file)))
		if not (row is Dictionary):
			continue
		var tree := SkillTree.new()
		if tree.setup(row, _ranks):
			trees[StringName(row.id)] = tree
			_rows[StringName(row.id)] = row


func _build() -> void:
	name = "SkillTreePanel"
	custom_minimum_size = Vector2(900, 520)
	var col := VBoxContainer.new()
	add_child(col)
	_tabs = HBoxContainer.new()
	col.add_child(_tabs)
	for id in _rows:
		var b := Button.new()
		b.text = String(_rows[id].class_id).trim_prefix("class_").capitalize()
		b.pressed.connect(show_tree.bind(id))
		_tabs.add_child(b)
	var bar := HBoxContainer.new()
	col.add_child(bar)
	_rank_pick = OptionButton.new()
	for i in _ranks.size():
		_rank_pick.add_item(_rank_labels[i] if i < _rank_labels.size() else String(_ranks[i]), i)
	_level_spin = _spin(bar, "Lv", 1, 50, 1)
	bar.add_child(_rank_pick)
	_mastery_spin = _spin(bar, "Mastery", 0, 100, 0)
	_rank_pick.item_selected.connect(func(_i: int) -> void: _on_preview_changed())
	_level_spin.value_changed.connect(func(_v: float) -> void: _on_preview_changed())
	_mastery_spin.value_changed.connect(func(_v: float) -> void: _on_preview_changed())
	var note := Label.new()
	note.text = "Working IDs (docs/06 Q-15)"
	note.modulate = Color(1, 1, 1, 0.6)
	bar.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_grid = HBoxContainer.new()
	_grid.add_theme_constant_override("separation", 24)
	scroll.add_child(_grid)


func _spin(parent: Control, label_text: String, lo: int, hi: int, value: int) -> SpinBox:
	var label := Label.new()
	label.text = label_text
	parent.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.value = value
	parent.add_child(spin)
	return spin


func _on_preview_changed() -> void:
	set_preview(_rank_pick.get_selected_id(), int(_level_spin.value), int(_mastery_spin.value))


func _refresh() -> void:
	if _grid == null or not _rows.has(current_tree):
		return
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var tree: SkillTree = trees[current_tree]
	var row: Dictionary = _rows[current_tree]
	for branch in row.branches:
		var column := VBoxContainer.new()
		var head := Label.new()
		head.text = "%s (%s)" % [String(branch.id).capitalize(), ", ".join(branch.masteries)]
		head.add_theme_font_size_override("font_size", 18)
		column.add_child(head)
		var nodes: Array = row.nodes.filter(func(n: Dictionary) -> bool: return n.branch == branch.id)
		nodes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.tier) < int(b.tier))
		for n in nodes:
			var reason := tree.check(StringName(n.id), preview)
			var label := Label.new()
			label.name = String(n.id)
			label.text = "T%d %s [%s]\n  Lv %d · %s %d%s" % [int(n.tier), n.id, n.kind,
				int(n.requires.class_level), n.mastery, int(n.requires.mastery),
				("" if n.requires.nodes.is_empty() else " · after " + ", ".join(n.requires.nodes))]
			label.modulate = Color.WHITE if reason == &"ok" else Color(0.6, 0.6, 0.6)
			label.tooltip_text = String(n.get("note", "")) + ("" if reason == &"ok" else "\nlocked: " + String(reason))
			column.add_child(label)
		_grid.add_child(column)
