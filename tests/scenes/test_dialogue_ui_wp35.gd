## WP-3.5: dialogue UI + quest tracker + interact prompt, driven only by the 3.4 runners and
## CombatBus. Plays the warrior teacher's first dialogue through the UI in both languages.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const TEACHER := &"npc_teacher_warrior"
const QUEST := &"warrior_first_lesson"

var failures := 0
var bus: Node
var quest_rows: Array = []
var dialogue_rows: Array = []
var trial_rows: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func rows(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"): out.append(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f))))
	return out

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in ["res://data/content/localization/strings.th.translation", "res://data/content/localization/strings.en.translation"]:
		var t := load(path) as Translation
		check(t != null, "translation " + path)
		if t != null and not TranslationServer.get_loaded_locales().has(t.locale): TranslationServer.add_translation(t)
	TranslationServer.set_locale("th")
	quest_rows = rows("res://data/content/quests")
	dialogue_rows = rows("res://data/content/dialogue")
	trial_rows = rows("res://data/defs/trials")
	bus = Bus.new()
	root.add_child(bus)
	await _test_flow()
	bus.queue_free()
	await process_frame
	print("Dialogue UI failures: ", failures)
	quit(1 if failures else 0)

func _test_flow() -> void:
	var quests := QuestRunner.new()
	check(quests.setup(quest_rows, bus), "quests")
	var director := TalkDirector.new()
	check(director.setup(quests, quest_rows, dialogue_rows), "director")
	var tracker := QuestTracker.new()
	root.add_child(tracker)
	tracker.bind(quests, quest_rows, trial_rows, {"npc_teacher_warrior": "NPC_TEACHER_WARRIOR"}, bus)
	var box := DialogueBox.new()
	root.add_child(box)
	var prompt := InteractPrompt.new()
	root.add_child(prompt)
	await process_frame

	# Interact prompt shows the bound key and the NPC name.
	prompt.show_for(TEACHER, "NPC_TEACHER_WARRIOR")
	check(prompt.visible and prompt.text == "[%s] คุยกับครูมวย" % InteractPrompt.key_text(), "prompt th: " + prompt.text)
	check(InteractPrompt.key_text() == "G", "interact key from InputMap")
	prompt.hide_prompt()
	check(not prompt.visible and prompt.target == &"", "prompt hidden")
	check(tracker.get_child_count() == 0, "no quest yet")
	check(director.dialogue_for(&"nobody").is_empty() and director.talk_to(&"nobody") == null, "stranger has nothing to say")

	# Play the teacher's first dialogue through the box.
	var closed: Array = []
	box.closed.connect(func(id: StringName) -> void: closed.append(id))
	check(box.open(director.talk_to(TEACHER), {"npc_teacher_warrior": "NPC_TEACHER_WARRIOR"}), "open intro")
	await process_frame
	check(box.visible and tr(box.speaker_label.text) == "ครูมวย", "speaker ครูมวย")
	check(tr(box.line_label.text) == TranslationServer.translate("DLG_WL_INTRO_001") and tr(box.line_label.text) != "DLG_WL_INTRO_001", "line 1 translated")
	check(box.continue_button.visible and box.choices_box.get_child_count() == 0, "continue only")
	check(not quests.is_active(QUEST), "quest not started before the action")
	box.continue_button.pressed.emit()
	await process_frame
	check(tr(box.speaker_label.text) == "เจ้า" and box.choices_box.get_child_count() == 2 and not box.continue_button.visible, "player choices")
	var second: Button = box.choices_box.get_child(1)
	check(tr(second.text) == "ต้องเริ่มจากหมัดจริง ๆ หรือ", "choice text th")
	second.pressed.emit()
	await process_frame
	check(quests.flag(&"teased_teacher") == true, "choice flag reaches QuestRunner")
	check(box.line_label.text == "DLG_WL_INTRO_003" and quests.current_step(QUEST) == &"punch", "action started the punch lesson")
	box.advance()
	await process_frame
	check(not box.visible and closed == [&"dlg_warrior_lesson_intro"], "closed")

	# Tracker shows the quest and the trial objective with progress.
	check(tracker.lines.has(QUEST), "tracker line")
	check(tracker.lines[QUEST].text == "บทเรียนจากครูมวย: ออกหมัดเข้าเป้า (0/5)", "tracker th: " + tracker.lines[QUEST].text)
	var trial := TrialRunner.new()
	check(trial.start(trial_rows.filter(func(r: Dictionary) -> bool: return r.id == "trial_punch_basic_5")[0]), "trial")
	trial.finished.connect(quests.notify_trial)
	bus.combat_event.connect(trial.on_combat_event)
	tracker.bind_trial(trial)
	for i in 2: bus.combat_event.emit(hit())
	await process_frame
	check(tracker.lines[QUEST].text.ends_with("(2/5)"), "progress via CombatBus: " + tracker.lines[QUEST].text)
	for i in 3: bus.combat_event.emit(hit())
	await process_frame
	check(quests.current_step(QUEST) == &"talk_parry" and tracker.lines[QUEST].text.ends_with("ไปคุยกับครูมวย"), "next: talk: " + tracker.lines[QUEST].text)

	# Language switch re-renders the tracker.
	TranslationServer.set_locale("en")
	tracker.propagate_notification(Node.NOTIFICATION_TRANSLATION_CHANGED)
	await process_frame
	check(tracker.lines[QUEST].text == "Lessons from the Muay Teacher: Talk to Muay Teacher", "tracker en: " + tracker.lines[QUEST].text)
	TranslationServer.set_locale("th")

	# Second talk opens the parry dialogue (picked before notify_talk), then a trial objective.
	check(director.dialogue_for(TEACHER).id == "dlg_warrior_lesson_parry", "parry dialogue chosen")
	check(box.open(director.talk_to(TEACHER)), "open parry")
	check(not box.open(director.talk_to(TEACHER)), "one dialogue at a time")
	var guard := 0
	while box.is_open() and guard < 10:
		guard += 1
		box.advance()
	await process_frame
	check(quests.current_step(QUEST) == &"parry" and tracker.lines[QUEST].text.ends_with("ฝึกปัดป้อง (0/3)"), "parry objective: " + tracker.lines[QUEST].text)
	check(director.dialogue_for(TEACHER).is_empty(), "teacher waits during a trial")

	# Completion removes the line.
	var state := quests.save_data()
	state.quests[String(QUEST)] = {"step": 8, "done": false}
	check(quests.load_data(state), "jump to report")
	tracker.refresh()
	check(box.open(director.talk_to(TEACHER)), "open done")
	while box.is_open(): box.advance()
	await process_frame
	check(quests.is_completed(QUEST) and tracker.last_completed == QUEST and not tracker.lines.has(QUEST), "completed, line removed")
	check(director.talk_to(TEACHER) == null, "nothing more to say")
	bus.combat_event.disconnect(trial.on_combat_event)
	for n in [tracker, box, prompt]: n.queue_free()
	await process_frame

func hit() -> CombatEvent:
	var e := CombatEvent.new()
	e.context = CombatContext.new()
	e.context.attacker_id = &"player"
	e.context.defender_id = &"training_dummy"
	e.result = CombatResult.new()
	e.result.hit = true
	return e
