# Review request — WP-3.1 Progression
- Agent: CLAUDE (CORE role)
- Branch: claude/WP-3.1-progression from origin/main fce2526

## What changed
- `core/progression/level_track.gd` (LevelTrack): one level line with `exp_to_next(level) = round(base × level^exponent)`, `add_exp` returns levels gained and emits `leveled_up` per level; at max level EXP is 0 and further EXP is rejected silently. Reused for class levels in WP-3.2.
- `core/progression/character_progression.gd`: character level 1–100 on the "character" curve; level-ups call `CharacterAttributes.set_level` once with the final level (attribute points per docs/02). `save_data` {level, exp} and atomic `load_data` (level must match the attributes' loaded level).
- Data: `data/defs/rules/exp_rules.json` (`exp_rules@1`): character max 100, base 100, exponent 1.5; class max 50, base 80, exponent 1.4. All drafts (docs/06 lists the EXP curve as TBD). Kept in its own file so it does not collide with WP-3.3's progression_rules.json.

## Files changed
```
 core/progression/character_progression.gd     | 51 ++++++++++++++++++
 core/progression/character_progression.gd.uid |  1 +
 core/progression/level_track.gd               | 57 +++++++++++++++++++++
 core/progression/level_track.gd.uid           |  1 +
 data/defs/rules/exp_rules.json                |  6 +++
 tests/core/test_progression.gd                | 74 +++++++++++++++++++++++++++
 tests/core/test_progression.gd.uid            |  1 +
 7 files changed, 191 insertions(+)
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
res://tests/core/test_poise.gd exit 0
Poise failures: 0
res://tests/core/test_progression.gd exit 0
Progression failures: 0
res://tests/core/test_quality.gd exit 0
Quality failures: 0
res://tests/core/test_resources.gd exit 0
Resource failures: 0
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
res://tests/sim/test_mirror.gd exit 0
Mirror cases: 15, max delta: 0, failures: 0
Suites: 21, failures: 0
```

## Acceptance
- [x] Curve values read from data (test_progression)
- [x] 99 EXP stays level 1; 100 → level 2 and 5 attribute points; multi-level gain signals each level and leaves remainder EXP (test_progression)
- [x] Cap at 100 rejects further EXP; class curve caps at 50 (test_progression)
- [x] Save/load round trip; 6 invalid saves rejected without change; bad curves rejected (test_progression)

## Open questions
- EXP curve numbers are placeholders until LEAD/owner sets the curve (docs/06). EXP sources (kills, quests) are not defined yet; quests can grant via `add_exp`.
