# Review request — WP-3.3 Loadout
- Agent: CLAUDE (CORE role)
- Branch: claude/WP-3.3-loadout from origin/main 9bd610b
- Depends on: WP-2.6 for skill ids at runtime (the loadout only stores ids; the executor checks the rest)

## What changed
- `core/loadout/loadout.gd` (RefCounted): `configure(loadout@1 row, ranks, emitter)`, `refresh(rank, passed_trials) -> newly unlocked` (emits `CombatBus.loadout_slot_unlocked(index)` once per slot), `is_unlocked`, `equip(index, skill, known)` (unlocked slot, learned skill, a skill occupies one slot and moves if equipped elsewhere), `clear`, `skill_at`, `equipped`, `save_data` / atomic `load_data` (no signals on load) for SaveGame v2.
- Unlock rules from data: `unlock: "default"`, `unlock_rank` (at or above that rank), `unlock_trial`. Unlocks are permanent.
- Data: `data/defs/loadout/warrior_loadout.json` exactly as the docs/13 example; `data/defs/rules/progression_rules.json` (`progression_rules@1`) with the rank order from docs/01 (ศิษย์ใหม่ → ปรมาจารย์). WP-3.1 adds the EXP curve to the same file.

## Files changed
```
 core/loadout/loadout.gd                | 143 +++++++++++++++++++++++++++++++++
 core/loadout/loadout.gd.uid            |   1 +
 data/defs/loadout/warrior_loadout.json |   1 +
 data/defs/rules/progression_rules.json |   4 +
 tests/core/test_loadout.gd             |  96 ++++++++++++++++++++++
 tests/core/test_loadout.gd.uid         |   1 +
 6 files changed, 246 insertions(+)
```
`git diff --check` exit 0

## Tests (Godot 4.7.2 headless, APPDATA=$TEMP)
```
godot --headless --path . --import   (exit 0)
godot --headless --path . --script tests/run_all.gd   (exit 0)
res://tests/core/test_action_state.gd exit 0
Action failures: 0
res://tests/core/test_attribute_rules.gd exit 0
Attribute cases: 13, failures: 0
res://tests/core/test_attributes.gd exit 0
Attribute tests passed
res://tests/core/test_combo.gd exit 0
Combo failures: 0
res://tests/core/test_contracts.gd exit 0
Contract stub tests passed
res://tests/core/test_damage.gd exit 0
Damage failures: 0
res://tests/core/test_defense.gd exit 0
Defense failures: 0
res://tests/core/test_derived.gd exit 0
Derived tests passed
res://tests/core/test_loadout.gd exit 0
Loadout failures: 0
res://tests/core/test_poise.gd exit 0
Poise failures: 0
res://tests/core/test_quality.gd exit 0
Quality failures: 0
res://tests/core/test_resources.gd exit 0
Resource failures: 0
res://tests/core/test_scaling.gd exit 0
Scaling failures: 0
res://tests/scenes/test_input_wp21.gd exit 0
WP-2.1 input scene tests passed
res://tests/scenes/test_player_controller_wp22.gd exit 0
WP-2.2 player controller tests passed
res://tests/scenes/test_single_hit.gd exit 0
Single-hit scene tests passed
res://tests/sim/test_mirror.gd exit 0
Mirror cases: 15, max delta: 0, failures: 0
Suites: 17, failures: 0
```

## Acceptance
- [x] 4 slots; default open; rank 2 opens slot 2; trial_parry_3 opens slot 3; ผู้ชำนาญ or higher opens slot 4; one signal per unlock, none on re-check or load (test_loadout)
- [x] Equip only into unlocked slots with learned skills; no duplicates (test_loadout)
- [x] Save/load round trip through JSON; 8 invalid saves rejected without change (test_loadout)
- [x] Schema rejection cases for loadout@1 and the rank list (test_loadout)

## Open questions
- Which skills may be equipped (active class only? cross-class?) is TBD in docs/06; the caller passes the allowed `known` list.

## Update after LEAD ruling (2026-12-13)
- Ranks use stable English IDs with Thai labels: rank_novice ศิษย์ใหม่, rank_trainee ผู้ฝึกวิชา, rank_adept ผู้ชำนาญ, rank_expert ผู้เชี่ยวชาญ, rank_teacher ครูวิชา, rank_grandmaster ปรมาจารย์ (progression_rules@1). Loadout unlocks reference the IDs; docs/13 example updated. `Loadout.rank_ids(rules)` validates the list (rank_* ids, label_th required).
