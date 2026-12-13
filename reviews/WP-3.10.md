# WP-3.10 Wai khru — core half (CORE)

## Scope
- `core/effects/wai_khru.gd` (`WaiKhru`): ritual hold, cancel on a landed hit or release, buff, duration and cooldown timers, and the damage scaling helper.
- `core/combat/poise_tracker.gd`: `set_bonus(amount)` for temporary extra poise. Raising it adds the difference to the current pool, and lowering it clamps.
- `data/defs/effects/wai_khru.json` (`waikru@1`), draft values: ritual 3 s, buff 60 s, cooldown 120 s, +5% damage, +10 poise.
- docs/13 schema entry; docs/06 Q-11 about bonus versus barrier ordering.
- Not in scope (SCENE): input hold on `wai_khru`, the animation, and the HUD ring (`ritual_progress()`).

## Rules and draft decisions
- An interrupted or released ritual gives no buff and starts no cooldown. The cost is the time spent at risk.
- The cooldown starts when the ritual completes. Hits after completion keep the buff.
- docs/09 lists "ขวัญ" (+poise, +STA regen) and "สมาธิ" (+accuracy). Per the LEAD request, P3 implements one buff with +damage and +poise only. STA regen and accuracy are left for SYS_EFFECT (P4).

## Tests
`tests/core/test_wai_khru.gd`: data validation with 11 rejects, the full ritual, +10 poise and its return, ×1.05 damage with ADR-003 rounding, miss untouched, 60 s duration, 120 s cooldown, signal order, cancel on hit, no cancel on miss, cancel on release, reset, invalid deltas, and no tracker.

```
godot --headless --path . --script tests/core/test_wai_khru.gd  → WaiKhru failures: 0
godot --headless --path . --script tests/run_all.gd             → Suites: 27, failures: 0 (exit 0)
```
