## Dialogue runner (WP-3.4, dialogue@1 in docs/13). Walks one dialogue graph: nodes with `next`,
## nodes with `choices`, or an end node. Entering a node with `action` emits action_requested
## (QuestRunner.apply_action handles "start_quest_step:*"); a choice with `set_flag` emits
## flag_requested (QuestRunner.set_flag). Text is localization keys only.
class_name DialogueRunner
extends RefCounted

signal node_entered(node_id: StringName)
signal action_requested(action: String)
signal flag_requested(flag: StringName)
signal finished(dialogue_id: StringName)

var dialogue_id: StringName = &""
var _nodes := {}
var _first: String = ""
var _current: String = ""

func setup(row: Dictionary) -> bool:
	if dialogue_id != &"" or not valid_def(row): return false
	dialogue_id = StringName(row.id)
	for node in row.nodes: _nodes[node.id] = node.duplicate(true)
	_first = row.nodes[0].id
	return true

func start() -> bool:
	if dialogue_id == &"" or running(): return false
	_enter(_first)
	return true

func running() -> bool:
	return not _current.is_empty()

## Current node as data: {"id","speaker","text_key"?,"choices"?: [text_key...]}; {} when not running.
func current() -> Dictionary:
	if not running(): return {}
	var node: Dictionary = _nodes[_current]
	var out := {"id": node.id, "speaker": node.speaker}
	if node.has("text_key"): out.text_key = node.text_key
	if node.has("choices"): out.choices = node.choices.map(func(c: Dictionary) -> String: return c.text_key)
	return out

## Continues a node without choices (to `next`, or ends).
func advance() -> bool:
	if not running() or _nodes[_current].has("choices"): return false
	_go(_nodes[_current].get("next", ""))
	return true

func choose(index: int) -> bool:
	if not running() or not _nodes[_current].has("choices"): return false
	var choices: Array = _nodes[_current].choices
	if index < 0 or index >= choices.size(): return false
	var choice: Dictionary = choices[index]
	if choice.has("set_flag"): flag_requested.emit(StringName(choice.set_flag))
	_go(choice.get("next", ""))
	return true

func _go(next: String) -> void:
	if next.is_empty():
		_current = ""
		finished.emit(dialogue_id)
	else:
		_enter(next)

func _enter(id: String) -> void:
	_current = id
	node_entered.emit(StringName(id))
	if _nodes[id].has("action"): action_requested.emit(_nodes[id].action)

## dialogue@1: unique node ids; every next exists; a node has text_key unless it offers choices;
## choices have text_key and optional next/set_flag; first node is the start. No cycles to self.
static func valid_def(row: Variant) -> bool:
	if not row is Dictionary or row.get("schema") != "dialogue@1": return false
	if not row.get("id") is String or row.id.is_empty() or not row.get("nodes") is Array or row.nodes.is_empty(): return false
	var ids := {}
	for node in row.nodes:
		if not node is Dictionary or not node.get("id") is String or node.id.is_empty() or ids.has(node.id): return false
		if not node.get("speaker") is String or node.speaker.is_empty(): return false
		ids[node.id] = true
	for node in row.nodes:
		if node.has("action") and (not node.action is String or node.action.is_empty()): return false
		if node.has("choices"):
			if node.has("next") or not node.choices is Array or node.choices.is_empty(): return false
			for choice in node.choices:
				if not choice is Dictionary or not _key(choice.get("text_key")): return false
				if choice.has("next") and not (choice.next is String and ids.has(choice.next)): return false
				if choice.has("set_flag") and not (choice.set_flag is String and not choice.set_flag.is_empty()): return false
		else:
			if not _key(node.get("text_key")): return false
			if node.has("next") and not (node.next is String and ids.has(node.next) and node.next != node.id): return false
	return true

static func _key(value: Variant) -> bool:
	return value is String and not value.is_empty() and value == value.to_upper()
