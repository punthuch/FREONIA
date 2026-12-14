## WP-4.2: class skill tree rules (docs/proposals/4.0-class-trees.md, accepted 2026-12-14, docs/06 Q-15).
## A tree has mastery branches; each node sits in tier 1..6. Tier t opens at rank index t-1
## (progression_rules ranks: ศิษย์ใหม่ = T1 … ปรมาจารย์ = T6). A node is unlocked when the rank,
## class level, its mastery level and all prerequisite nodes are met. There are no skill points
## (the shipped Warrior works the same way via skill@1.requires). Read-only and deterministic.
## WP-4.3: a "secret_art" node (docs/01) sits in tier 6 and also needs requires.flag, a story
## flag set by its teacher quest, so points or levels alone never unlock it. Any node may carry
## an optional label_key (localization key for its Thai name).
class_name SkillTree
extends RefCounted

const KINDS := ["active", "passive", "trait_hook", "secret_art"]
const MAX_TIER := 6

var id: StringName = &""
var class_id: StringName = &""
var spec_tier := 0
var _ranks: Array = []              # rank ids in order
var _branches: Dictionary = {}      # branch id -> Array of mastery ids
var _nodes: Dictionary = {}         # node id -> row
var _order: Array[StringName] = []  # file order

## "" when valid, else a readable reason naming the tree and field.
static func tree_error(row: Variant, ranks: Array) -> String:
	if not row is Dictionary or row.get("schema") != "skill_tree@1": return "not a skill_tree@1 row"
	var tid: Variant = row.get("id")
	if not tid is String or tid.is_empty(): return "skill_tree: id must be a non-empty string"
	if not row.get("class_id") is String or not row.class_id.begins_with("class_"): return "%s: class_id must start with class_" % tid
	if ranks.size() < MAX_TIER: return "%s: progression ranks must list at least %d ranks" % [tid, MAX_TIER]
	if not _whole(row.get("spec_tier"), 1, MAX_TIER): return "%s: spec_tier must be 1..%d" % [tid, MAX_TIER]
	var branches: Variant = row.get("branches")
	if not branches is Array or branches.is_empty(): return "%s: branches must be a non-empty array" % tid
	var masteries_by_branch := {}
	for b in branches:
		if not b is Dictionary or not b.get("id") is String or b.id.is_empty(): return "%s: branch id must be a non-empty string" % tid
		if masteries_by_branch.has(b.id): return "%s: duplicate branch %s" % [tid, b.id]
		var m: Variant = b.get("masteries")
		if not m is Array or m.is_empty(): return "%s: branch %s needs masteries" % [tid, b.id]
		for x in m:
			if not x is String or x.is_empty(): return "%s: branch %s has a bad mastery id" % [tid, b.id]
		masteries_by_branch[b.id] = m
	var nodes: Variant = row.get("nodes")
	if not nodes is Array or nodes.is_empty(): return "%s: nodes must be a non-empty array" % tid
	var seen := {}
	for n in nodes:
		if not n is Dictionary or not n.get("id") is String or n.id.is_empty(): return "%s: node id must be a non-empty string" % tid
		var nid: String = n.id
		if seen.has(nid): return "%s: duplicate node %s" % [tid, nid]
		if not masteries_by_branch.has(n.get("branch")): return "%s: %s has unknown branch" % [tid, nid]
		if not _whole(n.get("tier"), 1, MAX_TIER): return "%s: %s tier must be 1..%d" % [tid, nid, MAX_TIER]
		if not KINDS.has(n.get("kind")): return "%s: %s kind must be one of %s" % [tid, nid, KINDS]
		if not masteries_by_branch[n.branch].has(n.get("mastery")): return "%s: %s mastery is not in branch %s" % [tid, nid, n.branch]
		if n.has("label_key") and (not n.label_key is String or not n.label_key.begins_with("SKILL_")): return "%s: %s label_key must start with SKILL_" % [tid, nid]
		if n.has("skill") and (not n.skill is String or n.skill.is_empty()): return "%s: %s skill must be a skill@1 id" % [tid, nid]
		var req: Variant = n.get("requires")
		if not req is Dictionary: return "%s: %s requires must be an object" % [tid, nid]
		if not _whole(req.get("class_level"), 0, 1000000) or not _whole(req.get("mastery"), 0, 100):
			return "%s: %s requires.class_level >= 0 and requires.mastery 0..100 (whole numbers)" % [tid, nid]
		if not req.get("nodes") is Array: return "%s: %s requires.nodes must be an array" % [tid, nid]
		if req.has("flag") and (not req.flag is String or req.flag.is_empty()): return "%s: %s requires.flag must be a non-empty string" % [tid, nid]
		if n.kind == "secret_art":
			if int(n.tier) != MAX_TIER: return "%s: %s secret_art must be tier %d" % [tid, nid, MAX_TIER]
			if not req.has("flag"): return "%s: %s secret_art needs requires.flag (teacher quest)" % [tid, nid]
		seen[nid] = n
	# Prerequisites: same tree, same branch, strictly lower tier (so no cycles).
	for n in nodes:
		for p in n.requires.nodes:
			if not p is String or not seen.has(p): return "%s: %s requires unknown node %s" % [tid, n.id, p]
			var pre: Dictionary = seen[p]
			if pre.branch != n.branch or int(pre.tier) >= int(n.tier):
				return "%s: %s prerequisite %s must be in the same branch and a lower tier" % [tid, n.id, p]
	return ""

static func _whole(v: Variant, lo: int, hi: int) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(v) and v == floor(v) and v >= lo and v <= hi

## ranks: rank ids in order (e.g. Loadout.rank_ids(progression_rules)). Once only.
func setup(row: Dictionary, ranks: Array) -> bool:
	if id != &"" or tree_error(row, ranks) != "": return false
	_ranks = ranks.duplicate()
	for b in row.branches: _branches[StringName(b.id)] = b.masteries.duplicate()
	for n in row.nodes:
		var copy: Dictionary = n.duplicate(true)
		copy.tier = int(copy.tier)
		copy.requires.class_level = int(copy.requires.class_level)
		copy.requires.mastery = int(copy.requires.mastery)
		_nodes[StringName(n.id)] = copy
		_order.append(StringName(n.id))
	spec_tier = int(row.spec_tier)
	class_id = StringName(row.class_id)
	id = StringName(row.id)
	return true

func has_node(node_id: StringName) -> bool:
	return _nodes.has(node_id)

func node(node_id: StringName) -> Dictionary:
	return _nodes.get(node_id, {}).duplicate(true)

func branch_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for b in _branches: out.append(b)
	return out

## state: {"rank": String, "class_level": int, "masteries": {mastery_id: level}, "flags": {flag: true}}.
## Returns &"ok" or the first failing reason: unknown_node, rank, class_level, mastery, flag, prerequisite.
func check(node_id: StringName, state: Dictionary) -> StringName:
	if not _nodes.has(node_id): return &"unknown_node"
	var n: Dictionary = _nodes[node_id]
	var rank_index := _ranks.find(String(state.get("rank", "")))
	if rank_index < n.tier - 1: return &"rank"
	if _level(state.get("class_level")) < n.requires.class_level: return &"class_level"
	var masteries: Variant = state.get("masteries", {})
	var mastery := _level(masteries.get(n.mastery) if masteries is Dictionary else 0)
	if mastery < n.requires.mastery: return &"mastery"
	if n.requires.has("flag"):
		var flags: Variant = state.get("flags", {})
		if not flags is Dictionary or flags.get(n.requires.flag) != true: return &"flag"
	for p in n.requires.nodes:
		if check(StringName(p), state) != &"ok": return &"prerequisite"
	return &"ok"

func is_unlocked(node_id: StringName, state: Dictionary) -> bool:
	return check(node_id, state) == &"ok"

## Unlocked node ids in file order.
func unlocked(state: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	for nid in _order:
		if check(nid, state) == &"ok": out.append(nid)
	return out

## Highest unlocked tier in a branch (0 = none).
func branch_tier(branch: StringName, state: Dictionary) -> int:
	var best := 0
	for nid in _order:
		var n: Dictionary = _nodes[nid]
		if StringName(n.branch) == branch and n.tier > best and check(nid, state) == &"ok": best = n.tier
	return best

## Branches deep enough for a specialization title (docs/01); titles themselves are not decided here.
func specialization_branches(state: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	for b in _branches:
		if branch_tier(b, state) >= spec_tier: out.append(b)
	return out

static func _level(v: Variant) -> int:
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(v) else 0
