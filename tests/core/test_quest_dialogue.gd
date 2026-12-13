## WP-3.4: quest runner + dialogue runner using the docs/13 examples (warrior_first_lesson).
extends SceneTree

const Bus = preload("res://core/contracts/combat_bus.gd")

const QUEST := {"schema":"quest@1","id":"warrior_first_lesson","giver":"npc_teacher_warrior",
	"steps":[{"id":"talk","type":"talk","target":"npc_teacher_warrior"},
		{"id":"trial","type":"trial","trial":"trial_parry_3"},
		{"id":"report","type":"talk","target":"npc_teacher_warrior"}],
	"rewards":{"exp":120,"mastery":{"muay_thai":5},"flags":{"learned_basic_muay":true}}}
const DIALOGUE := {"schema":"dialogue@1","id":"dlg_warrior_first_lesson","nodes":[
	{"id":"n1","speaker":"npc_teacher_warrior","text_key":"DLG_WFL_001","next":"n2"},
	{"id":"n2","speaker":"player","choices":[{"text_key":"DLG_WFL_002A","next":"n3"},{"text_key":"DLG_WFL_002B","next":"n3","set_flag":"teased_teacher"}]},
	{"id":"n3","speaker":"npc_teacher_warrior","text_key":"DLG_WFL_003","action":"start_quest_step:trial"}]}

var failures := 0
var events := Bus.new()
var bus_flags: Array = []
var done: Array = []
var steps: Array = []

func check(ok: bool, label: String = "") -> void:
	if not ok:
		failures += 1
		print("FAIL ", label, " ", get_stack())

func runner() -> QuestRunner:
	var q := QuestRunner.new()
	check(q.setup([QUEST], events), "quest setup")
	q.completed.connect(func(id: StringName, r: Dictionary) -> void: done.append([id, r]))
	q.step_changed.connect(func(id: StringName, s: StringName) -> void: steps.append(s))
	return q

func _initialize() -> void:
	events.quest_flag_set.connect(func(f: StringName, v: Variant) -> void: bus_flags.append([f, v]))
	_test_flow()
	_test_quest_rules()
	_test_dialogue_rules()
	events.free()
	print("Quest/dialogue failures: ", failures)
	quit(1 if failures else 0)

# Full slice: talk to teacher → dialogue (choice B sets a flag, n3 starts the trial step) →
# trial passes → report → rewards + flag on CombatBus.
func _test_flow() -> void:
	var q := runner()
	var d := DialogueRunner.new()
	check(d.setup(DIALOGUE) and d.start(), "dialogue start")
	d.action_requested.connect(func(a: String) -> void: check(q.apply_action(a), "action " + a))
	d.flag_requested.connect(func(f: StringName) -> void: q.set_flag(f))
	check(d.current() == {"id":"n1", "speaker":"npc_teacher_warrior", "text_key":"DLG_WFL_001"}, "n1")
	check(not d.choose(0) and d.advance(), "n1 → n2")
	check(d.current().choices == ["DLG_WFL_002A", "DLG_WFL_002B"] and not d.advance(), "n2 choices")
	check(not d.choose(2) and d.choose(1), "choose B")
	check(q.flag(&"teased_teacher") == true and bus_flags == [[&"teased_teacher", true]], "flag via bus")
	check(q.is_active(&"warrior_first_lesson") and q.current_step(&"warrior_first_lesson") == &"trial", "n3 action starts trial step")
	var ended: Array = []
	d.finished.connect(func(id: StringName) -> void: ended.append(id))
	check(d.advance() and not d.running() and ended == [&"dlg_warrior_first_lesson"], "dialogue ends")
	check(d.current().is_empty() and not d.advance(), "not running")

	q.notify_talk(&"npc_teacher_warrior")
	check(q.current_step(&"warrior_first_lesson") == &"trial", "talk does not skip trial")
	q.notify_trial(&"trial_parry_3", false)
	q.notify_trial(&"trial_other", true)
	check(q.current_step(&"warrior_first_lesson") == &"trial", "failed/other trial ignored")
	q.notify_trial(&"trial_parry_3", true)
	check(q.current_step(&"warrior_first_lesson") == &"report", "trial passed → report")
	q.notify_talk(&"someone_else")
	check(done.is_empty(), "wrong npc")
	q.notify_talk(&"npc_teacher_warrior")
	check(q.is_completed(&"warrior_first_lesson") and not q.is_active(&"warrior_first_lesson"), "completed")
	check(done.size() == 1 and done[0][1].exp == 120 and done[0][1].mastery == {"muay_thai":5}, "rewards reported")
	check(q.flag(&"learned_basic_muay") == true and bus_flags.back() == [&"learned_basic_muay", true], "reward flag")
	q.notify_talk(&"npc_teacher_warrior")
	check(done.size() == 1 and not q.start(&"warrior_first_lesson"), "no repeat")
	check(not q.apply_action("start_quest_step:trial"), "completed quest ignores action")

	# Save / atomic load.
	var saved := q.save_data()
	check(saved == {"quests":{"warrior_first_lesson":{"step":3, "done":true}},
		"flags":{"teased_teacher":true, "learned_basic_muay":true}}, "save shape")
	var copy := runner()
	check(copy.load_data(JSON.parse_string(JSON.stringify(saved))) and copy.save_data() == saved, "round trip")
	for bad in [{"quests":{"nope":{"step":0, "done":false}}, "flags":{}},
			{"quests":{"warrior_first_lesson":{"step":3, "done":false}}, "flags":{}},
			{"quests":{"warrior_first_lesson":{"step":4, "done":true}}, "flags":{}},
			{"quests":{"warrior_first_lesson":{"step":1.5, "done":false}}, "flags":{}},
			{"quests":{}, "flags":{"x":{}}}, {"quests":{}}]:
		check(not copy.load_data(bad) and copy.save_data() == saved, "reject %s" % bad)

func _test_quest_rules() -> void:
	steps.clear()
	var q := runner()
	check(not q.start(&"missing") and q.start(&"warrior_first_lesson") and not q.start(&"warrior_first_lesson"), "start once")
	check(steps == [&"talk"], "first step announced")
	q.notify_talk(&"npc_teacher_warrior")
	check(q.current_step(&"warrior_first_lesson") == &"trial", "talk step")
	check(q.apply_action("start_quest_step:trial") and steps.size() == 2, "same step is a no-op")
	check(not q.apply_action("start_quest_step:talk"), "never backward")
	check(not q.apply_action("start_quest_step:nope") and not q.apply_action("give_item:x"), "unknown actions")
	var other := QUEST.duplicate(true)
	other.id = "copy_lesson"
	var both := QuestRunner.new()
	check(both.setup([QUEST, other], events), "two quests")
	check(not both.apply_action("start_quest_step:trial"), "ambiguous step id refused")

	var bad := [["schema", "quest@2"], ["id", ""], ["giver", null], ["steps", []],
		["steps", [{"id":"a", "type":"talk", "target":"x"}, {"id":"a", "type":"talk", "target":"x"}]],
		["steps", [{"id":"a", "type":"fly", "target":"x"}]], ["steps", [{"id":"a", "type":"trial", "target":"x"}]],
		["rewards", {"gold":1}], ["rewards", {"exp":-1}], ["rewards", {"exp":1.5}], ["rewards", {"mastery":{"m":-1}}],
		["rewards", {"flags":[]}]]
	for item in bad:
		var row := QUEST.duplicate(true)
		row[item[0]] = item[1]
		check(not QuestRunner.valid_def(row), "reject quest %s" % [item])
	check(not QuestRunner.new().setup([QUEST, QUEST], events) and not QuestRunner.new().setup([QUEST], null), "bad setup")

func _test_dialogue_rules() -> void:
	check(DialogueRunner.valid_def(DIALOGUE), "docs/13 dialogue valid")
	var mutate := func(index: int, key: String, value: Variant) -> Dictionary:
		var row: Dictionary = DIALOGUE.duplicate(true)
		if value == null: row.nodes[index].erase(key)
		else: row.nodes[index][key] = value
		return row
	var bad := [mutate.call(0, "next", "n9"), mutate.call(0, "next", "n1"), mutate.call(0, "text_key", null),
		mutate.call(0, "text_key", "dlg_lower"), mutate.call(1, "next", "n3"), mutate.call(1, "choices", []),
		mutate.call(1, "choices", [{"text_key":"DLG_X", "next":"zz"}]), mutate.call(1, "choices", [{"next":"n3"}]),
		mutate.call(2, "action", ""), mutate.call(2, "speaker", ""), mutate.call(2, "id", "n1")]
	for row in bad: check(not DialogueRunner.valid_def(row), "reject dialogue %s" % [row.nodes])
	var d := DialogueRunner.new()
	check(not d.start() and d.setup(DIALOGUE) and not d.setup(DIALOGUE), "setup once")
	var entered: Array = []
	d.node_entered.connect(func(id: StringName) -> void: entered.append(id))
	check(d.start() and not d.start(), "start once while running")
	d.advance()
	d.choose(0)
	check(entered == [&"n1", &"n2", &"n3"], "path A")
	d.advance()
	check(d.start() and entered.size() == 4, "restart after finish")
