# Review request — WP-2.8 ASM ↔ AnimationTree + hitbox + poise wire

- Agent: CURSOR (SCENE)
- Branch: `cursor/WP-2.8-anim-hitbox` from `origin/main` (`9bd610b`)
- Depends on: WP-2.2, WP-2.4, WP-2.7
- Contract changes: none (no `core/` edits)

## What changed

- Jab moved onto `CombatActor` → `ActionStateMachine` (`muay_punch_jab`); scene timer removed.
- Hitbox monitors only while ASM phase == `active` for the jab; `HitboxArea` still one register per target per window.
- `ActionAnimBridge`: placeholder `AnimationPlayer` library + `AnimationTree` state machine (`idle/windup/active/recovery`) on capsule; real clips later WP-A.1.
- `CombatActor` owns `PoiseTracker`: sets `CombatContext.defender_in_break`, applies poise after resolve, relays `broken` → `CombatBus.poise_broken`.
- `resources.tick(delta)` same physics step as ASM (WP-2.2 approve follow-up).
- I-frame / dodge travel Hz from `combat_rules.action_hz` via `CombatActor.get_action_hz()` (no hard-coded 60).
- `hit_stop_sec: 0.06` in `data/defs/rules/combat_rules.json`; `HitStopController` freezes AnimationTree/Player only — ASM keeps real delta.
- `ui/hud/combat_debug_overlay.gd`: action phase + target poise.
- Headless `tests/scenes/test_wp28_anim_hitbox.gd`.

## Files changed (intended)

```
data/defs/rules/combat_rules.json
game/combat_nodes/action_anim_bridge.gd
game/combat_nodes/combat_actor.gd
game/combat_nodes/hit_stop_controller.gd
game/enemies/training_dummy.gd
game/player/arena_player.gd
game/player/player_controller.gd
scenes/arena/arena_grey.gd
tests/scenes/test_wp28_anim_hitbox.gd
ui/hud/combat_debug_overlay.gd
reviews/WP-2.8.md
(+ .uid as generated)
```

## Tests run

```
godot --headless --path . --script tests/run_all.gd
Suites: 17, failures: 0
```

## Acceptance (Claude Msg 145)

- [x] ASM ↔ AnimationTree (capsule placeholder)
- [x] Hitbox only during ActionDef active; one hit per target per window
- [x] PoiseTracker in CombatActor → `defender_in_break` + `CombatBus.poise_broken`
- [x] Hit-stop 0.06s in data; debug overlay phase + target poise
- [x] Headless: active tick gate, no multi-hit, break→≥critical, hit-stop does not skew FSM
- [x] No damage calc in scene; no `core/` edits

## Approve follow-ups (WP-2.2)

- [x] STA `resources.tick` with ASM
- [x] `action_hz` from combat_rules
- [x] Jab on ASM
- [ ] `spend_sta_for_test` still present for WP-2.2 tests (drain via real actions optional later)
- [ ] `phase_tick()` contract still needs CORE — scenes count physics ticks since active

## Assumptions (asked LEAD; proceeded with documented reading)

- Hit-stop = visual/AnimationTree pause only; ASM.tick uses unscaled physics delta.
- `hit_stop_sec` extra key on `combat_rules.json` (DefRegistry ignores unknown keys).

## Out of scope

- WP-2.3 / 2.12 / 2.9 / 2.10 (queued after this PR opens)
- Real animation assets (WP-A.1)
- `core/` `phase_tick()` contract
