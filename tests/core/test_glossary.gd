## WP-V.12 (data half): the สมุดข่อย glossary (docs/17 §8). Every entry has a unique id, Thai script, a lowercase
## RTGS romanization, a known category and a meaning_key (TH/EN text is checked by test_l10n_keys).
extends SceneTree

const CATEGORIES := ["martial", "ritual", "people", "clothing", "place", "food", "art", "music", "creature", "lore"]

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/content/glossary/glossary.json"))
	check(data is Dictionary and data.get("schema") == "glossary@1", "schema glossary@1")
	var entries: Array = data.get("entries", []) if data is Dictionary else []
	check(entries.size() >= 20, "M1 has at least 20 entries (%d)" % entries.size())
	var ids := {}
	var thai_re := RegEx.create_from_string("^[\\x{0E00}-\\x{0E7F} ]+$")
	var rtgs_re := RegEx.create_from_string("^[a-z]+( [a-z]+)*$")
	for e in entries:
		var id: String = str(e.get("id", ""))
		check(not id.is_empty() and not ids.has(id), "unique id " + id)
		ids[id] = true
		check(thai_re.search(str(e.get("thai", ""))) != null, id + " thai is Thai script")
		check(rtgs_re.search(str(e.get("rtgs", ""))) != null, id + " rtgs is lowercase latin")
		check(str(e.get("category", "")) in CATEGORIES, id + " category")
		check(str(e.get("meaning_key", "")) == "GLOSS_" + id.to_upper(), id + " meaning_key naming")
	print("Glossary entries: %d, failures: %d" % [entries.size(), failures])
	quit(1 if failures else 0)
