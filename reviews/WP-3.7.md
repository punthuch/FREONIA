# Review request — WP-3.7 SaveGame v2
- Agent: CLAUDE (CORE role)
- Branch: claude/WP-3.7-savegame from origin/main a158681, **with WP-3.4 and WP-3.6 merged in** (it needs QuestRunner and Inventory). Merge WP-3.4 and WP-3.6 first; this PR then shows only the SaveGame commit.

## What changed
- `core/save/save_game.gd` (SaveGame): wires the live systems (CharacterAttributes, CharacterProgression, ClassBook, Loadout, Inventory, QuestRunner, plus a Callable for learned skills).
- `save_data()` returns exactly the docs/13 shape: {"version":2, "attributes" (v1 block), "progression", "classes", "loadout", "inventory", "quests", "flags"}.
- `load_data()` is atomic. It checks the version and the exact block set, normalises JSON whole floats to ints, snapshots every live system, then applies blocks in dependency order (attributes, progression, classes, loadout, inventory, quests+flags). On the first failure it restores every system from the snapshot. Attributes go first, so equipment modifiers are re-applied.
- `to_json` / `load_json`; `save_to(path)` writes a temp file and renames it over the target; `load_from(path)`.

## Files changed (SaveGame commit only)
```
 core/save/save_game.gd          |  99 +++++++++++++++++++++++++++++++++
 core/save/save_game.gd.uid      |   1 +
 tests/core/test_savegame.gd     | 118 ++++++++++++++++++++++++++++++++++++++++
 tests/core/test_savegame.gd.uid |   1 +
 4 files changed, 219 insertions(+)
```
`git diff --check` exit 0

## Tests (Godot 4.7.2 headless, APPDATA=$TEMP)
```
godot --headless --path . --import   (exit 0)
godot --headless --path . --script tests/run_all.gd   (exit 0)
res://tests/assets/test_placeholder_assets.gd exit 0
Placeholder asset checks, failures: 0
res://tests/core/test_action_state.gd exit 0
Action failures: 0
res://tests/core/test_attribute_rules.gd exit 0
Attribute cases: 13, failures: 0
res://tests/core/test_attributes.gd exit 0
Attribute tests passed
res://tests/core/test_auto_attack.gd exit 0
Auto-attack failures: 0
res://tests/core/test_class_trial.gd exit 0
Class/trial failures: 0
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
res://tests/core/test_enemy_brain.gd exit 0
Enemy AI failures: 0
res://tests/core/test_inventory.gd exit 0
Inventory failures: 0
res://tests/core/test_loadout.gd exit 0
Loadout failures: 0
res://tests/core/test_poise.gd exit 0
Poise failures: 0
res://tests/core/test_progression.gd exit 0
Progression failures: 0
res://tests/core/test_quality.gd exit 0
Quality failures: 0
res://tests/core/test_quest_dialogue.gd exit 0
Quest/dialogue failures: 0
res://tests/core/test_resources.gd exit 0
Resource failures: 0
res://tests/core/test_savegame.gd exit 0
SaveGame failures: 0
res://tests/core/test_scaling.gd exit 0
Scaling failures: 0
res://tests/core/test_skills.gd exit 0
Skill failures: 0
res://tests/scenes/test_input_wp21.gd exit 0
WP-2.1 input scene tests passed
res://tests/scenes/test_player_controller_wp22.gd exit 0
WP-2.2 player controller tests passed
res://tests/scenes/test_single_hit.gd exit 0
Single-hit scene tests passed
res://tests/scenes/test_wp28_anim_hitbox.gd exit 0
WP-2.8 anim/hitbox/poise/hit-stop tests passed
res://tests/sim/test_mirror.gd exit 0
Mirror cases: 15, max delta: 0, failures: 0
Suites: 27, failures: 0
```

## Acceptance (G3: save/load mid-way)
- [x] Played state (level 3 + allocation, class level 2, loadout slot 2, wraps equipped, potions, quest at the trial step, flags) survives a JSON round trip into a fresh world identically (test_savegame)
- [x] Each of the 7 blocks broken in turn: the load fails and the live world is byte-identical, including equipment modifiers (test_savegame)
- [x] Wrong version, extra or missing block, bad JSON rejected; a valid different save applies fully (test_savegame)
- [x] File save via temp + rename, overwrite, load, missing file (test_savegame)

## Open questions
- v1 saves (attributes only) are rejected rather than migrated. Is a v1 → v2 migration wanted?
- Learned skills are not a saved system yet; the loadout validates against the caller's known-skills list.

## Update: v1 migration + crash-safe save (LEAD request)
- `load_data` migrates a version-1 save (attributes only) to v2: the attributes document is kept, progression starts at the same level with 0 EXP, and every other block is empty (no active class, default loadout, empty bag/equipment, no quests/flags). The result is then validated like any v2 save, so an invalid v1 is rejected atomically.
- `save_to` now runs: (1) write `<slot>.tmp`, (2) delete old `<slot>.bak`, (3) rename slot → `.bak`, (4) rename `.tmp` → slot. It never deletes the only good copy.
- `load_from` falls back to `<slot>.bak` when the slot is missing or fails validation.
- Tests: v1 migration (level kept, EXP 0, empty blocks, default loadout), invalid v1 rejected without changes, an interruption after each of the 4 steps (including a half-written temp file) still loads the last complete save, and a corrupt slot falls back to `.bak`.
- `godot --headless --path . --script tests/run_all.gd` → `Suites: 27, failures: 0`, exit 0.
