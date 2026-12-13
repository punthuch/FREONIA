# WP-2.8.1 | Cursor — CombatActor determinism

Branch `cursor/WP-2.8.1-determinism` from `origin/main`. SCENE only (`game/combat_nodes/combat_actor.gd` + tests). No `core/` edits.

## Changes
- `@export rng_seed` on `CombatActor` (0 → `hash(actor_id)`); one `RandomNumberGenerator` seeded once, reused across resolves
- `CombatEvent.tick = Engine.get_physics_frames()` (was `Time.get_ticks_msec()`)
- Removed `_resolve_count` and hard-coded `ctx.rng.seed = 1`
- `test_wp28`: assert `CombatBus.poise_broken` includes `&"training_dummy"`; same-seed quality×20; tick in physics-frame range

## Verification
```
godot --headless --path . --script tests/run_all.gd
```
Exact trailing result (Godot 4.7.2 stable):
```
Suites: 31, failures: 0
```

## Acceptance
- [x] Per-actor RNG seeded once
- [x] event.tick from physics frames
- [x] No `_resolve_count`
- [x] poise_broken assert
- [x] Same seed → same quality sequence (20)
