# Review request — WP-3.6 Inventory/equip (core half)
- Agent: CLAUDE (CORE role). UI half is Cursor's.
- Branch: claude/WP-3.6-inventory from origin/main d31b2f6

## What changed
- `core/inventory/inventory.gd` (Inventory): bag of item stacks with a distinct-stack capacity (draft 20, `inventory_rules@1`); `add`/`remove` all-or-nothing within item `stack` limits; `use(potion, ActorResources)` heals and consumes only if it worked (not at full HP, not dead); `equip`/`unequip` for the "hands" slot. The equipped item leaves the bag, a swapped-out item returns, attribute modifiers go through `CharacterAttributes.set_modifier("equip:hands")` (source-keyed, never stacking), `equipment_armor()` for the caller to add to derived armor (docs/13), `hand_weapon()` for CombatContext.weapon_id. Save/atomic load re-applies modifiers.
- New schema `item@1` (needs a docs/13 entry if approved): equipment {slot, weapon, armor, modifiers} with stack 1; consumable {effect.heal_hp} with a stack size.
- Data (drafts): `hand_wraps_basic` (armor 1, PWR +1), `hand_wraps_reinforced` (armor 3, PWR +2, END +1), `potion_heal_small` (heal 50 HP, stack 20). Generic ids, label keys only.

## Files changed
```
 core/inventory/inventory.gd                | 153 +++++++++++++++++++++++++++++
 core/inventory/inventory.gd.uid            |   1 +
 data/defs/items/hand_wraps_basic.json      |   1 +
 data/defs/items/hand_wraps_reinforced.json |   1 +
 data/defs/items/potion_heal_small.json     |   1 +
 data/defs/rules/inventory_rules.json       |   1 +
 tests/core/test_inventory.gd               | 101 +++++++++++++++++++
 tests/core/test_inventory.gd.uid           |   1 +
 8 files changed, 260 insertions(+)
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
res://tests/core/test_inventory.gd exit 0
Inventory failures: 0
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
Suites: 22, failures: 0
```

## Acceptance
- [x] 2 hand wraps + 1 potion from data; stacks and capacity (test_inventory)
- [x] Equip/swap/unequip: modifiers and armor follow the equipped item, never both wraps (test_inventory)
- [x] Potion heals 50 and is consumed only when it heals (test_inventory)
- [x] Save/load round trip re-applies modifiers; 7 invalid saves rejected without change (test_inventory)
- [x] 10 item schema rejections (test_inventory)

## Open questions
- item@1 is new; numbers are drafts. Only the "hands" slot exists for P3.
- Weapon power of wraps is not modelled (weapon@1 handles muay power); wraps only give armor and attribute modifiers.

## Update after LEAD ruling (2026-12-13)
- item@1 approved and documented in docs/13 with inventory_rules@1 (merged latest main first).
