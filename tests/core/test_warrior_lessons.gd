## WP-3.8 data: warrior teacher quest, dialogues, trials and Thai strings. Validates every file,
## cross-checks every reference, then plays the whole quest with QuestRunner + DialogueRunner + TrialRunner.
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")
const TEACHER := &"npc_teacher_warrior"
const QUEST := &"warrior_first_lesson"

var failures := 0
var events := Bus.new()
var trials := {}
var dialogues := {}
var strings := {}
var done: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(parsed is Dictionary, "json " + path)
	return parsed if parsed is Dictionary else {}

func rows(dir: String) -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".json"):
			var row := json(dir.path_join(file))
			check(row.get("id") == file.get_basename(), "id matches file " + file)
			out.append(row)
	return out

func on_completed(id: StringName, rewards: Dictionary) -> void: done.append([id, rewards])

func _initialize() -> void:
	_load_strings()
	for row in rows("res://data/defs/trials"):
		check(TrialRunner.valid_def(row), "trial " + row.id)
		trials[StringName(row.id)] = row
	for row in rows("res://data/content/dialogue"):
		check(DialogueRunner.valid_def(row), "dialogue " + row.id)
		dialogues[StringName(row.id)] = row
	var teacher := json("res://data/defs/teachers/npc_teacher_warrior.json")
	var quests := rows("res://data/content/quests")
	_test_references(teacher, quests)
	_test_play(quests)
	events.free()
	print("Warrior lessons failures: ", failures)
	quit(1 if failures else 0)

func _load_strings() -> void:
	var file := FileAccess.open("res://data/content/localization/strings.csv", FileAccess.READ)
	check(file != null, "strings.csv")
	if file == null: return
	check(Array(file.get_csv_line()) == ["keys", "th", "en"], "csv header keys,th,en")
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == 1 and line[0].is_empty(): continue
		check(line.size() == 3 and not line[0].is_empty() and line[0] == line[0].to_upper(), "csv row " + str(line))
		check(not strings.has(line[0]), "unique key " + line[0])
		check(line.size() == 3 and not line[1].is_empty() and not line[2].is_empty(), "th and en for " + line[0])
		if line.size() == 3: strings[line[0]] = line[1]

func _test_references(teacher: Dictionary, quests: Array) -> void:
	check(ClassBook.valid_teacher(teacher) and strings.has(teacher.label_key), "teacher valid + named")
	check(strings.get("NPC_TEACHER_WARRIOR") == "ครูมวย", "teacher is ครูมวย")
	check(teacher.trials == ["trial_punch_basic_5", "trial_parry_3", "trial_combo_monkey_sky", "trial_spar_dummy"], "4 lessons offered")
	check(teacher.requires_trials.is_empty(), "teacher still teaches without trials")
	for id in teacher.trials:
		check(trials.has(StringName(id)), "trial exists " + id)
		check(strings.has(trials.get(StringName(id), {}).get("label_key", "")), "trial named " + id)
	check(quests.size() == 1, "one quest")
	var quest: Dictionary = quests[0]
	check(QuestRunner.valid_def(quest) and quest.giver == String(TEACHER) and strings.has(quest.label_key), "quest valid")
	var used_dialogues := {}
	for step in quest.steps:
		if step.type == "trial":
			check(trials.has(StringName(step.trial)) and step.trial in teacher.trials, "quest trial offered " + step.trial)
		else:
			check(step.target == String(TEACHER), "talk to teacher " + step.id)
			check(dialogues.has(StringName(step.get("dialogue", ""))), "talk step has dialogue " + step.id)
			used_dialogues[step.get("dialogue", "")] = true
	check(used_dialogues.size() == dialogues.size(), "every dialogue is used")
	for d in dialogues.values():
		for node in d.nodes:
			check(node.speaker in ["player", String(TEACHER)], "speaker " + node.speaker)
			var keys: Array = [node.get("text_key", "")] if not node.has("choices") else node.choices.map(func(c: Dictionary) -> String: return c.text_key)
			for key in keys: check(strings.has(key), "string for " + key)
			if node.has("action"):
				var step: String = node.action.trim_prefix("start_quest_step:")
				check(node.action.begins_with("start_quest_step:") and quest.steps.any(func(s: Dictionary) -> bool: return s.id == step), "action step " + node.action)
	# Every combat filter targets real ids used by the arena scene.
	for id in teacher.trials:
		var f: Dictionary = trials[StringName(id)].condition.filter
		for key in ["attacker", "defender"]:
			if f.has(key): check(f[key] in ["player", "training_dummy"], "actor id " + id)
	check(trials[&"trial_combo_monkey_sky"].condition.filter.skill == json("res://data/defs/combos/muay_monkey_sky.json").result_skill, "combo trial = monkey sky skill")
	check(FileAccess.file_exists("res://data/defs/enemies/training_dummy.json"), "dummy exists")

func event(attacker: StringName, defender: StringName, skill: StringName = &"basic", hit := true, parried := false, broke := false) -> CombatEvent:
	var e := CombatEvent.new()
	e.context = CombatContext.new()
	e.context.attacker_id = attacker
	e.context.defender_id = defender
	e.context.skill_id = skill
	e.result = CombatResult.new()
	e.result.hit = hit
	e.result.parried = parried
	e.result.broke_poise = broke
	return e

## Plays the dialogue for the current talk step (picked before notify_talk), choosing option 0.
func talk(q: QuestRunner, quest: Dictionary) -> void:
	var step_id := q.current_step(QUEST)
	var dialogue_id := ""
	for s in quest.steps:
		if (step_id == &"" and s == quest.steps[0]) or s.id == String(step_id): dialogue_id = s.get("dialogue", "")
	check(not dialogue_id.is_empty(), "dialogue for " + String(step_id))
	q.notify_talk(TEACHER)
	var d := DialogueRunner.new()
	check(d.setup(dialogues[StringName(dialogue_id)]), "setup " + dialogue_id)
	d.action_requested.connect(func(a: String) -> void: check(q.apply_action(a), "action " + a))
	d.flag_requested.connect(q.set_flag)
	check(d.start(), "start " + dialogue_id)
	var guard := 0
	while d.running() and guard < 20:
		guard += 1
		if d.current().has("choices"): d.choose(0)
		else: d.advance()
	check(not d.running(), "dialogue ends " + dialogue_id)

## Runs the trial of the current step with the given events; returns its status.
func trial(q: QuestRunner, feed: Array, seconds: float = 0.0) -> StringName:
	var id := String(q.current_step(QUEST))
	var t := TrialRunner.new()
	var trial_id := ""
	for s in json("res://data/content/quests/warrior_first_lesson.json").steps:
		if s.id == id: trial_id = s.get("trial", "")
	check(t.start(trials[StringName(trial_id)]), "start " + trial_id)
	t.finished.connect(q.notify_trial)
	if seconds > 0: t.tick(seconds)
	for e in feed: t.on_combat_event(e)
	return t.status

func _test_play(quests: Array) -> void:
	var quest: Dictionary = quests[0]
	var q := QuestRunner.new()
	check(q.setup(quests, events), "runner")
	q.completed.connect(on_completed)
	talk(q, quest)
	check(q.current_step(QUEST) == &"punch", "lesson 1: punches")
	var punches: Array = []
	for i in 4: punches.append(event(&"player", &"training_dummy"))
	punches.append(event(&"player", &"training_dummy", &"basic", false))       # a miss does not count
	punches.append(event(&"training_dummy", &"player"))                         # wrong direction
	check(trial(q, punches) == &"running" and q.current_step(QUEST) == &"punch", "4 hits not enough")
	punches.append(event(&"player", &"training_dummy"))
	check(trial(q, punches) == &"passed" and q.current_step(QUEST) == &"talk_parry", "5 hits pass")
	talk(q, quest)
	check(q.current_step(QUEST) == &"parry", "lesson 2: parry")
	var parries := [event(&"training_dummy", &"player", &"basic", true, true)]
	check(trial(q, parries + parries, 91.0) == &"failed" and q.current_step(QUEST) == &"parry", "parry time limit fails, retry")
	check(trial(q, parries + parries + parries) == &"passed" and q.current_step(QUEST) == &"talk_combo", "3 parries pass")
	talk(q, quest)
	check(trial(q, [event(&"player", &"training_dummy")]) == &"running", "a jab is not the combo")
	check(trial(q, [event(&"player", &"training_dummy", &"warrior_monkey_sky")]) == &"passed", "monkey sky passes")
	talk(q, quest)
	check(q.current_step(QUEST) == &"spar", "final spar")
	check(trial(q, [event(&"player", &"training_dummy", &"basic", true, false, true)], 121.0) == &"failed", "spar time limit")
	check(trial(q, [event(&"player", &"training_dummy", &"basic", true, false, true)]) == &"passed", "break the dummy's stance")
	check(q.current_step(QUEST) == &"report" and done.is_empty(), "report back")
	talk(q, quest)
	check(q.is_completed(QUEST) and done.size() == 1, "quest complete")
	check(done[0][1].exp == 120 and q.flag(&"learned_basic_muay") == true, "rewards")
	check(q.flag(&"teased_teacher") == null, "choice 0 sets no flag")
