## WP-V.12: สมุดข่อย glossary (autoload "Glossary"). Entries from data/content/glossary/glossary.json:
## Thai word, RTGS romanization, one-line meaning key. A word is found the first time the player enters a
## showcase step that lists it (seen_in) or meets an actor of a listed kind (enemies); a toast shows the
## word once, and the book (journal action, J) lists every word found. Found words are kept in
## user://glossary.cfg across runs.
extends Node

signal discovered(entry_id: StringName)

const PATH := "res://data/content/glossary/glossary.json"
const USER_PATH := "user://glossary.cfg"
const TOAST_SEC := 4.5

var entries: Array = []
var found := {}               # entry id -> true
var save_path := USER_PATH
var layer: CanvasLayer
var toast: PanelContainer
var book: PanelContainer
var _toast_left := 0.0
var _queue: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if row is Dictionary and row.get("schema") == "glossary@1" and row.get("entries") is Array:
		entries = row.entries
	load_found()
	_build_ui()
	var flow := get_node_or_null("/root/SceneFlow")
	if flow != null:
		flow.step_changed.connect(_on_step)
	var bus := get_node_or_null("/root/CombatBus")
	if bus != null:
		bus.combat_event.connect(_on_combat_event)


func entry(id: StringName) -> Dictionary:
	for e in entries:
		if e.id == String(id):
			return e
	return {}


## Marks a word found. True the first time (shows the toast), false if already found or unknown.
func encounter(id: StringName) -> bool:
	var e := entry(id)
	if e.is_empty() or found.has(id):
		return false
	found[id] = true
	save_found()
	_queue.append(e)
	discovered.emit(id)
	return true


func _on_step(step: StringName) -> void:
	for e in entries:
		if String(step) in e.get("seen_in", []):
			encounter(StringName(e.id))


func _on_combat_event(event: CombatEvent) -> void:
	if event == null or event.context == null:
		return
	for actor_id in [event.context.attacker_id, event.context.defender_id]:
		var kind := String(actor_id).get_slice(":", 0)
		var cut := kind.rfind("_")
		if cut > 0 and kind.substr(cut + 1).is_valid_int():
			kind = kind.substr(0, cut)
		for e in entries:
			if kind in e.get("enemies", []):
				encounter(StringName(e.id))


func save_found() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("glossary", "found", found.keys().map(func(k: StringName) -> String: return String(k)))
	cfg.save(save_path)


func load_found() -> void:
	found.clear()
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	for id in cfg.get_value("glossary", "found", []):
		if id is String and not entry(StringName(id)).is_empty():
			found[StringName(id)] = true


## Forget every found word (tests, a fresh profile).
func clear_found() -> void:
	found.clear()
	save_found()


func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.name = "GlossaryLayer"
	layer.layer = 60
	add_child(layer)
	toast = PanelContainer.new()
	toast.name = "Toast"
	toast.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast.custom_minimum_size = Vector2(380, 0)
	toast.position = Vector2(-400, 90)
	toast.hide()
	layer.add_child(toast)
	var tv := VBoxContainer.new()
	toast.add_child(tv)
	for n in ["Head", "Word", "Rtgs", "Meaning"]:
		var l := Label.new()
		l.name = n
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		tv.add_child(l)
	(tv.get_node("Word") as Label).add_theme_font_size_override("font_size", 28)
	(tv.get_node("Word") as Label).add_theme_color_override("font_color", Color(1, 0.86, 0.45))
	(tv.get_node("Rtgs") as Label).add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	book = PanelContainer.new()
	book.name = "Book"
	book.set_anchors_preset(Control.PRESET_CENTER)
	book.custom_minimum_size = Vector2(720, 460)
	book.position = Vector2(-360, -230)
	book.hide()
	layer.add_child(book)
	var bv := VBoxContainer.new()
	bv.name = "Col"
	book.add_child(bv)
	var title := Label.new()
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 28)
	bv.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 380)
	bv.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var hint := Label.new()
	hint.name = "Hint"
	bv.add_child(hint)


func toggle_book() -> void:
	if book.visible:
		book.hide()
		return
	_fill_book()
	book.show()


func _fill_book() -> void:
	(book.find_child("Title", true, false) as Label).text = tr("GLOSS_TITLE")
	(book.find_child("Hint", true, false) as Label).text = tr("GLOSS_HINT")
	var list := book.find_child("List", true, false) as VBoxContainer
	for c in list.get_children():
		c.queue_free()
	var shown := 0
	for e in entries:
		if not found.has(StringName(e.id)):
			continue
		var l := Label.new()
		l.name = String(e.id)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.text = "%s  (%s)\n%s" % [e.th, e.rtgs, tr(e.meaning_key)]
		list.add_child(l)
		shown += 1
	if shown == 0:
		var l := Label.new()
		l.name = "Empty"
		l.text = tr("GLOSS_EMPTY")
		list.add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(&"journal") and event.is_action_pressed(&"journal"):
		toggle_book()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			toast.hide()
	if _toast_left <= 0.0 and not _queue.is_empty():
		var e: Dictionary = _queue.pop_front()
		(toast.find_child("Head", true, false) as Label).text = tr("GLOSS_NEW")
		(toast.find_child("Word", true, false) as Label).text = String(e.th)
		(toast.find_child("Rtgs", true, false) as Label).text = String(e.rtgs)
		(toast.find_child("Meaning", true, false) as Label).text = tr(String(e.meaning_key))
		toast.show()
		_toast_left = TOAST_SEC
