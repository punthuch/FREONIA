## WP-V.12: every glossary entry has Thai, ASCII romanization and a meaning in Thai and English; entering a
## step or meeting an enemy finds its words once, with a toast; the J book lists found words; found
## words survive a reload.
extends SceneTree

var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var g := root.get_node("Glossary")
	g.save_path = "user://test_glossary.cfg"
	g.clear_found()
	_check(g.entries.size() >= 8, "glossary has entries (%d)" % g.entries.size())
	var ascii := RegEx.create_from_string("^[a-z ]+$")
	for e in g.entries:
		_check(String(e.th) != "" and ascii.search(String(e.rtgs)) != null, "%s: Thai word and ASCII romanization" % e.id)
		for loc in ["th", "en"]:
			Localization.set_locale(loc)
			_check(tr(e.meaning_key) != e.meaning_key, "%s meaning in %s" % [e.id, loc])
	Localization.set_locale("th")

	var found := []
	g.discovered.connect(func(id: StringName) -> void: found.append(id))
	var flow := root.get_node("SceneFlow")
	flow.fade_sec = 0.0
	await flow.go_to(&"camp")
	await _frames(3)
	_check(found.has(&"muay_thai") and found.has(&"wai_khru") and found.size() == 4, "entering the camp finds its 4 words (%s)" % [found])
	_check(g.toast.visible and (g.toast.find_child("Word", true, false) as Label).text != "", "toast shows the word")
	await flow.go_to(&"camp")
	await _frames(2)
	_check(found.size() == 4, "words are found only once")

	var ev := CombatEvent.new()
	ev.context = CombatContext.new()
	ev.context.attacker_id = &"wild_cock_7"
	ev.context.defender_id = &"player"
	ev.result = CombatResult.new()
	root.get_node("CombatBus").combat_event.emit(ev)
	ev.context.attacker_id = &"boss_chain_buffalo:chain_neck"
	root.get_node("CombatBus").combat_event.emit(ev)
	_check(found.has(&"kai_chon") and found.has(&"khwai"), "meeting enemies finds their words")

	var press := InputEventAction.new()
	press.action = &"journal"
	press.pressed = true
	root.push_input(press)
	await _frames(2)
	var list: Node = g.book.find_child("List", true, false)
	_check(g.book.visible and list.get_node_or_null("muay_thai") != null and list.get_node_or_null("nang_yai") == null, "J opens the book with found words only")
	g.toggle_book()
	_check(not g.book.visible, "and closes it")

	g.load_found()
	_check(g.found.size() == found.size(), "found words survive a reload (%d)" % g.found.size())
	g.clear_found()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_glossary.cfg"))
	print("Glossary tests ", "passed" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures else 0)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
