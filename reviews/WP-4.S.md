# WP-4.S Status effects core (CORE)

## Scope
- `data/defs/statuses/` holds the 12 `status@1` rows from docs/03: burn, bleed, poison, slow, stagger, stun, fear, curse, seal, root, armor_break, weaken. Each has a Thai and an English label in strings.csv.
- `data/defs/rules/status_rules.json`: 60 Hz, PvP DR window 15 s with steps 1 / 0.5 / 0.25 / 0.
- `core/effects/effect_manager.gd` (`EffectManager`, one per actor) covers:
  - durations in whole 60 Hz ticks (accumulator), and stacks;
  - 4 refresh rules (refresh, stack, extend, ignore);
  - DoT ticks via a signal;
  - modifiers and control flags (`can_move`, `can_act`, `can_use_skills`, `is_feared`);
  - post-expiry immunity and permanent immunity by id or tag;
  - remove, cleanse by id or tag, and PvP diminishing returns per group.
- Status ids match `ReactionDetector.STATUS_IDS` (WP-4.R), so reaction statuses and cleanse map directly.

## Choices to confirm (docs/06 Q-14)
- Which statuses stack, stun's 2 s post-expiry immunity, the PvP DR steps, flat DoT numbers, and how fear is handled.
- All numbers and Thai labels are drafts.

## Needs SCENE / later WPs
- The scene applies `dot_tick` to HP via ActorResources.
- Movement reads `modifier("move_speed_pct")`.
- Armor and damage read `armor_pct` / `damage_dealt_pct` when building CombatContext.
- Fear movement.

## Tests
`tests/core/test_status_effects.gd` covers:
- data validation: 12 ids, labels, 14 rejected rows, 4 rejected rule blocks;
- DoT timing and expiry, bleed stacks and their damage;
- 30 fps frames giving whole ticks;
- every control flag and modifier;
- the refresh, stack, ignore and extend rules;
- remove and cleanse by id or tag, with no immunity after a remove;
- post-expiry stun immunity, and boss immunity by tag or id;
- PvE with no DR, PvP DR 2 / 1 / 0.5 / immune, DR per group, and the window resetting.

```
godot --headless --path . --script tests/core/test_status_effects.gd → Status failures: 0
godot --headless --path . --script tests/run_all.gd                 → Suites: 32, failures: 0 (exit 0)
```
