# Review request — WP-2.8 ASM ↔ AnimationTree + hitbox + poise wire

- Agent: CURSOR (SCENE)
- Branch: `cursor/WP-2.8-anim-hitbox`
- Depends on: WP-2.2, WP-2.4, WP-2.7, contract PR #10
- Contract changes authored here: none (accepted `core/` from main via merge)

## LEAD notes addressed

### Note 1 (merge + phase_tick)
1. Merged `main` (no rebase/force-push). `combat_rules.json`: mastery_* + `hit_stop_sec: 0.06`.
2. Iframes / hitbox / overlay from ASM `phase_tick` / `phase_length_ticks` / `action_id`; no hard-coded `60.0`.
3. STA `resources.tick` + jab on ASM.

### Note 2 (determinism + poise_broken assert) — this push
2. Determinism in `CombatActor`:
   - One `RandomNumberGenerator` per actor in `ensure_action_systems()`; `@export var rng_seed` (0 → `hash(actor_id)`).
   - `ctx.rng` is that shared rng (never `seed = 1` per hit).
   - `event.tick = Engine.get_physics_frames()`; removed `_resolve_count`.
   - Headless: same seed → same quality sequence (20 hits); tick delta == physics frames apart.
3. `test_wp28`: fail if `CombatBus.poise_broken` lacks `&"training_dummy"` after drain.
- Nit: `HitStopController` takes duration from `CombatActor.get_hit_stop_sec()`.
- Nit: `resolve_against` null-checks defender on first line; dead `pass` branch removed earlier.

## Tests run

```
godot --headless --path . --script tests/run_all.gd
Placeholder asset checks, failures: 0
Action failures: 0
Attribute cases: 13, failures: 0
Auto-attack failures: 0
Combo failures: 0
Damage failures: 0
Defense failures: 0
Enemy AI failures: 0
Poise failures: 0
Quality failures: 0
Resource failures: 0
Scaling failures: 0
Skill failures: 0
WP-2.1 input scene tests passed
WP-2.2 measured physics FPS (arena, 120 frames avg): 359.62
WP-2.2 player controller tests passed
WP-2.8 anim/hitbox/poise/hit-stop tests passed
Mirror cases: 15, max delta: 0, failures: 0
Suites: 21, failures: 0
```

## Acceptance

- [x] Merge main (PR #10) without rebase/force-push
- [x] phase_tick APIs drive iframes/hitbox/overlay
- [x] Per-actor rng + physics `event.tick`
- [x] poise_broken assert; STA tick; jab on ASM
- [x] No damage calc in scene; no Cursor-authored `core/` edits

## Out of scope

- WP-2.3+ (await coordinator after merge)
