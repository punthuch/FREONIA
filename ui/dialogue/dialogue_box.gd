## WP-3.5: dialogue panel. Shows the current node of a DialogueRunner: speaker name, line and
## choice buttons. Text is localization keys only (tr). It never decides quest logic: actions and
## flags go from the runner to QuestRunner (see TalkDirector). The `interact` action advances.
class_name DialogueBox
extends PanelContainer

signal closed(dialogue_id: StringName)

var runner: DialogueRunner
var speaker_keys := {"player": "UI_SPEAKER_PLAYER"}   # speaker id -> label key
var speaker_label: Label
var line_label: Label
var choices_box: VBoxContainer
var continue_button: Button

func _init() -> void:
	var box := VBoxContainer.new()
	box.name = "Rows"
	add_child(box)
	speaker_label = Label.new()
	speaker_label.name = "Speaker"
	box.add_child(speaker_label)
	line_label = Label.new()
	line_label.name = "Line"
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(line_label)
	choices_box = VBoxContainer.new()
	choices_box.name = "Choices"
	box.add_child(choices_box)
	continue_button = Button.new()
	continue_button.text = "UI_DIALOGUE_CONTINUE"
	continue_button.pressed.connect(advance)
	box.add_child(continue_button)
	hide()

## Opens a runner (from TalkDirector.talk_to) and starts it.
func open(target: DialogueRunner, speakers: Dictionary = {}) -> bool:
	if target == null or (runner != null and runner.running()): return false
	runner = target
	speaker_keys.merge(speakers, true)
	runner.node_entered.connect(_on_node)
	runner.finished.connect(_on_finished)
	show()
	if not runner.start():
		hide()
		return false
	return true

func is_open() -> bool:
	return runner != null and runner.running()

func advance() -> void:
	if is_open(): runner.advance()

func choose(index: int) -> void:
	if is_open(): runner.choose(index)

func _unhandled_input(event: InputEvent) -> void:
	if is_open() and InputMap.has_action(&"interact") and event.is_action_pressed(&"interact") and choices_box.get_child_count() == 0:
		advance()
		get_viewport().set_input_as_handled()

func _on_node(_node_id: StringName) -> void:
	var node := runner.current()
	speaker_label.text = speaker_keys.get(node.speaker, node.speaker.to_upper())
	line_label.text = node.get("text_key", "")
	line_label.visible = node.has("text_key")
	for child in choices_box.get_children():
		choices_box.remove_child(child)
		child.queue_free()
	var choices: Array = node.get("choices", [])
	for i in choices.size():
		var b := Button.new()
		b.text = choices[i]
		b.pressed.connect(choose.bind(i))
		choices_box.add_child(b)
	continue_button.visible = choices.is_empty()

func _on_finished(id: StringName) -> void:
	runner.node_entered.disconnect(_on_node)
	runner.finished.disconnect(_on_finished)
	hide()
	closed.emit(id)
