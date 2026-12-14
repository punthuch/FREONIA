# WP-2.9 | Cursor (node half)
Branch `cursor/WP-2.9-enemy-nodes` from `origin/main` @ `67865a4`.
Decision half already on main (`core/ai/enemy_brain.gd`). **No `core/` edits.**

## Changes
- `EnemyController` CharacterBody3D: loads `enemy@1`, applies attrs, rebuilds CombatActor systems, ticks `EnemyBrain`, faces/chases/starts actions, hitbox on ASM active, telegraph mesh flash.
- `training_dummy.gd` / `soldier_spear.gd` thin subclasses.
- Arena: dummy is CharacterBody3D with enemy hitbox; adds `SoldierSpear`.
- `HitboxArea.enemy_strike` for ENEMY_HITBOX → PLAYER_HURTBOX.
- Player joins `player_target` group for AI perception.
- Headless `tests/scenes/test_enemy_nodes_wp29.gd`.

## Files
```
 game/enemies/enemy_controller.gd
 game/enemies/training_dummy.gd
 game/enemies/soldier_spear.gd
 game/combat_nodes/hitbox_area.gd
 game/combat_nodes/combat_actor.gd   | rebuild_action_systems()
 game/player/player_controller.gd    | player_target group
 scenes/arena/arena_grey.tscn / .gd
 tests/scenes/test_enemy_nodes_wp29.gd
 reviews/WP-2.9-nodes.md
```

## Verification
```
godot --headless --path . --script tests/run_all.gd
```
Exact trailing result (Godot 4.7.2 stable):
```
Suites: 31, failures: 0
```

## Acceptance
- [x] Dummy telegraphs then attacks in range; hitbox monitoring on active
- [x] Soldier chases out of attack range then telegraphs when closed
- [x] Short soak: both attack; not stuck idle-in-range
- [x] No core/ edits
- [ ] Readable telegraph VFX — mesh albedo/emission flash (confirm with LEAD if enough for F-F1)

## Contract changes
none (SCENE only)

## Open questions (asked LEAD)
- Telegraph VFX minimum; NavigationAgent vs steer; CI soak length; dummy→EnemyController OK.

## Follow-ups (not this WP)
- Clear `_pending_resolve_skill` on idle whiff (after WP-2.12 on main)
- Teacher dialogue then `notify_talk` on NPC WP
- Merge WP-2.12 (#18) onto `origin/main` (currently only on WP-2.3 branch)
