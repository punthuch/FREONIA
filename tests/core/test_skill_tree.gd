## WP-4.2: class skill trees (Hunter, Sorcerer, Sage, Artisan) and the SkillTree unlock rules.
extends SceneTree

const DIR := "res://data/defs/skill_trees/"

var failures := 0
var ranks: Array = []

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func st(rank: String, cl: int, masteries: Dictionary) -> Dictionary:
	return {"rank": rank, "class_level": cl, "masteries": masteries}

func fixture() -> Dictionary:
	return {"schema": "skill_tree@1", "id": "tree_test", "class_id": "class_test", "spec_tier": 2,
		"branches": [{"id": "a", "masteries": ["ma", "mb"]}, {"id": "c", "masteries": ["mc"]}],
		"nodes": [
			{"id": "n1", "branch": "a", "tier": 1, "kind": "active", "mastery": "ma", "requires": {"class_level": 1, "mastery": 0, "nodes": []}},
			{"id": "n2", "branch": "a", "tier": 2, "kind": "passive", "mastery": "mb", "requires": {"class_level": 5, "mastery": 10, "nodes": ["n1"]}},
			{"id": "n3", "branch": "a", "tier": 3, "kind": "trait_hook", "mastery": "ma", "requires": {"class_level": 5, "mastery": 20.0, "nodes": ["n2", "n1"]}},
			{"id": "c1", "branch": "c", "tier": 1, "kind": "active", "mastery": "mc", "skill": "basic", "requires": {"class_level": 0, "mastery": 0, "nodes": []}},
			{"id": "s1", "label_key": "SKILL_TEST_S1", "branch": "a", "tier": 6, "kind": "secret_art", "mastery": "ma", "requires": {"class_level": 70, "mastery": 85, "nodes": ["n3"], "flag": "secret_art_test"}},
		]}

func mutate(path: Array, value: Variant) -> Dictionary:
	var row := fixture()
	var target: Variant = row
	for i in path.size() - 1: target = target[path[i]]
	target[path[-1]] = value
	return row

func test_rules() -> void:
	var t := SkillTree.new()
	check(t.setup(fixture(), ranks) and t.id == &"tree_test" and t.class_id == &"class_test" and t.spec_tier == 2, "setup")
	check(not t.setup(fixture(), ranks), "setup once")
	var none := st("rank_novice", 0, {})
	check(t.check(&"zz", none) == &"unknown_node", "unknown")
	check(t.check(&"c1", none) == &"ok", "class level 0 node")
	check(t.check(&"n1", none) == &"class_level", "class level")
	var s := st("rank_novice", 5, {"ma": 50, "mb": 50})
	check(t.check(&"n1", s) == &"ok" and t.check(&"n2", s) == &"rank", "tier 2 needs rank index 1")
	s.rank = "rank_trainee"
	check(t.check(&"n2", s) == &"ok", "trainee opens tier 2")
	s.masteries.mb = 9
	check(t.check(&"n2", s) == &"mastery", "node's own mastery")
	s.masteries.mb = 10
	s.rank = "rank_adept"
	check(t.check(&"n3", s) == &"ok", "tier 3, float mastery in data")
	s.masteries.mb = 0
	check(t.check(&"n3", s) == &"prerequisite", "prerequisite chain")
	check(t.check(&"n3", st("bogus", 99, {"ma": 99, "mb": 99})) == &"rank", "unknown rank locks everything above T1")
	check(t.check(&"c1", st("bogus", 0, {})) == &"rank", "unknown rank locks T1 too")
	check(t.check(&"n1", {"rank": "rank_novice", "class_level": "9", "masteries": []}) == &"class_level", "bad state types read as 0")
	var full := st("rank_grandmaster", 100, {"ma": 100, "mb": 100, "mc": 100})
	check(t.unlocked(full) == [&"n1", &"n2", &"n3", &"c1"], "unlocked in file order; secret art needs its flag")
	check(t.check(&"s1", full) == &"flag", "secret art without flag")
	full.flags = {"secret_art_test": false}
	check(t.check(&"s1", full) == &"flag", "flag must be true")
	full.flags = ["secret_art_test"]
	check(t.check(&"s1", full) == &"flag", "flags must be a dictionary")
	full.flags = {"secret_art_test": true}
	check(t.check(&"s1", full) == &"ok", "secret art with flag")
	check(t.unlocked(full) == [&"n1", &"n2", &"n3", &"c1", &"s1"], "secret art unlocked in file order")
	full.masteries.ma = 84
	check(t.check(&"s1", full) == &"mastery", "flag alone is not enough")
	full.masteries.ma = 100
	full.rank = "rank_master"
	check(t.check(&"s1", full) == &"rank", "secret art needs the last rank")
	full.rank = "rank_grandmaster"
	full.flags = {}
	check(t.branch_tier(&"a", full) == 3 and t.branch_tier(&"c", full) == 1 and t.branch_tier(&"zz", full) == 0, "branch tier")
	check(t.specialization_branches(full) == [&"a"], "specialization needs spec_tier")
	var n := t.node(&"n3")
	n.tier = 1
	check(t.node(&"n3").tier == 3 and t.node(&"zz").is_empty(), "node() returns a copy")

func test_invalid() -> void:
	var cases := {
		"schema": mutate(["schema"], "skill_tree@2"),
		"class prefix": mutate(["class_id"], "hunter"),
		"spec tier": mutate(["spec_tier"], 7),
		"no branches": mutate(["branches"], []),
		"dup branch": mutate(["branches", 1, "id"], "a"),
		"empty masteries": mutate(["branches", 0, "masteries"], []),
		"dup node": mutate(["nodes", 1, "id"], "n1"),
		"unknown branch": mutate(["nodes", 0, "branch"], "x"),
		"tier 0": mutate(["nodes", 0, "tier"], 0),
		"tier 1.5": mutate(["nodes", 0, "tier"], 1.5),
		"kind": mutate(["nodes", 0, "kind"], "secret"),
		"mastery not in branch": mutate(["nodes", 0, "mastery"], "mc"),
		"skill empty": mutate(["nodes", 3, "skill"], ""),
		"mastery > 100": mutate(["nodes", 0, "requires", "mastery"], 101),
		"class level negative": mutate(["nodes", 0, "requires", "class_level"], -1),
		"class level NaN": mutate(["nodes", 0, "requires", "class_level"], NAN),
		"nodes not array": mutate(["nodes", 0, "requires", "nodes"], "n2"),
		"unknown prerequisite": mutate(["nodes", 1, "requires", "nodes"], ["zz"]),
		"same tier prerequisite": mutate(["nodes", 1, "requires", "nodes"], ["n2"]),
		"higher tier prerequisite": mutate(["nodes", 0, "requires", "nodes"], ["n2"]),
		"cross branch prerequisite": mutate(["nodes", 1, "requires", "nodes"], ["c1"]),
		"secret art below tier 6": mutate(["nodes", 4, "tier"], 5),
		"secret art without flag": _without_flag(),
		"empty flag": mutate(["nodes", 4, "requires", "flag"], ""),
		"flag not string": mutate(["nodes", 4, "requires", "flag"], true),
		"flag on normal node empty": mutate(["nodes", 0, "requires", "flag"], ""),
		"label key prefix": mutate(["nodes", 4, "label_key"], "HUNTER_X"),
		"label key type": mutate(["nodes", 4, "label_key"], 3),
	}
	for label in cases:
		var err := SkillTree.tree_error(cases[label], ranks)
		check(err != "", "rejects " + label)
		check(not SkillTree.new().setup(cases[label], ranks), "setup rejects " + label)
	check(SkillTree.tree_error(fixture(), ranks.slice(0, 5)) != "", "needs six ranks")
	check(SkillTree.tree_error(mutate(["nodes", 0, "branch"], "x"), ranks).begins_with("tree_test: n1"), "readable error")

func _without_flag() -> Dictionary:
	var row := fixture()
	row.nodes[4].requires.erase("flag")
	return row

func csv_keys() -> Dictionary:
	var keys := {}
	var f := FileAccess.open("res://data/content/localization/strings.csv", FileAccess.READ)
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() >= 3 and not line[0].is_empty():
			check(not keys.has(line[0]), "csv key unique: " + line[0])
			keys[line[0]] = line[1]
	return keys

func test_data() -> void:
	var keys := csv_keys()
	var files := DirAccess.get_files_at(DIR)
	check(files.size() == 4, "four trees")
	var resources := {}
	for f in DirAccess.get_files_at("res://data/defs/class_resources/"):
		var r := read("res://data/defs/class_resources/" + f)
		resources[r.class_id] = true
	var skills := {}
	for f in DirAccess.get_files_at("res://data/defs/skills/"):
		skills[f.get_basename()] = true
	var classes := {}
	var all_ids := {}
	for f in files:
		var row := read(DIR + f)
		var err := SkillTree.tree_error(row, ranks)
		check(err == "", "%s valid: %s" % [f, err])
		var t := SkillTree.new()
		if not t.setup(row, ranks): continue
		classes[row.class_id] = true
		check(resources.has(row.class_id), "%s has a class resource" % f)
		check(t.branch_ids().size() == 3, "%s has three branches (Q-15.1)" % f)
		var prefix := String(row.class_id).trim_prefix("class_") + "_"
		var full := {"rank": "rank_grandmaster", "class_level": 100, "masteries": {}, "flags": {}}
		var novice := {"rank": "rank_novice", "class_level": 1, "masteries": {}}
		var secrets := []
		for b in row.branches:
			for m in b.masteries: full.masteries[m] = 100
		for n in row.nodes:
			check(String(n.id).begins_with(prefix), "%s id prefix" % n.id)
			check(not all_ids.has(n.id), "%s unique across trees" % n.id)
			all_ids[n.id] = true
			check(n.get("label_key") == "SKILL_" + String(n.id).to_upper(), "%s: label_key follows the id (Q-19)" % n.id)
			check(not String(keys.get(n.get("label_key"), "")).is_empty(), "%s: Thai name in strings.csv" % n.id)
			if n.kind == "secret_art":
				secrets.append(n.id)
				check(String(n.requires.flag).begins_with("secret_art_"), "%s: flag naming" % n.id)
				full.flags[n.requires.flag] = true
			if n.has("skill"): check(skills.has(n.skill), "%s skill exists" % n.id)
		check(secrets.size() == 1, "%s: one secret art per class (Q-15.3)" % f)
		check(t.unlocked(full).size() == row.nodes.size(), "%s: every node reachable" % f)
		full.flags = {}
		check(t.unlocked(full).size() == row.nodes.size() - 1, "%s: secret art locked without its quest flag" % f)
		for b in t.branch_ids():
			check(t.branch_tier(b, novice) == 1, "%s/%s: a T1 node at level 1" % [f, b])
			check(t.branch_tier(b, full) >= 4, "%s/%s reaches the specialization tier" % [f, b])
		check(t.specialization_branches(full).size() == 3, "%s: all branches can specialize" % f)
	for c in ["class_hunter", "class_sorcerer", "class_sage", "class_artisan"]:
		check(classes.has(c), "tree for " + c)

func _initialize() -> void:
	ranks = Loadout.rank_ids(read("res://data/defs/rules/progression_rules.json"))
	check(ranks.size() == 6, "six ranks")
	test_rules()
	test_invalid()
	test_data()
	print("SkillTree failures: ", failures)
	quit(1 if failures else 0)
