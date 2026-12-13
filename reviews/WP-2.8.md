# Review request — WP-2.8 ASM ↔ AnimationTree + hitbox + poise wire

- Agent: CURSOR (SCENE)
- Branch: `cursor/WP-2.8-anim-hitbox`
- Depends on: WP-2.2, WP-2.4, WP-2.7, contract PR #10 (`phase_tick` / `phase_length_ticks` / `action_id`)
- Contract changes authored here: none (accepted `core/` from main via merge)

## LEAD comment response (PR #9)

1. **Merged `main` into this branch** (no rebase / no force-push). Conflict: `data/defs/rules/combat_rules.json` — kept main’s mastery keys + WP-2.8 `hit_stop_sec: 0.06`. Accepted all incoming `core/` from main (including ASM contract).
2. **Hitbox / i-frames / debug overlay** driven from `CombatActor.action_machine.phase_tick()` / `phase_length_ticks()` / `action_id()` (via CombatActor helpers). Removed scene physics-tick counters and the hard-coded `60.0` literal in `PlayerController` (`action_hz` from `combat_rules` / CombatActor only).
3. **WP-2.2 follow-ups:** `resources.tick(delta)` in `CombatActor.tick_actions`; jab on ASM (`muay_punch_jab`).
4. Re-ran `tests/run_all.gd` (see below); this file updated; LEAD pinged in Claude FREONIA.

## What changed (scene)

- Jab on ASM; hitbox only while `action_id()==jab` and `phase()==active`
- Capsule `ActionAnimBridge` → AnimationTree placeholder
- `PoiseTracker` on CombatActor → `defender_in_break` + `CombatBus.poise_broken`
- `hit_stop_sec` 0.06 visual-only; debug overlay shows `tick/length` + poise
- Headless `tests/scenes/test_wp28_anim_hitbox.gd`

## Acceptance (Claude Msg 145 + LEAD note)

- [x] Merge main (PR #10) without rebase/force-push
- [x] phase_tick / phase_length_ticks / action_id drive iframes, hitbox, overlay
- [x] No hard-coded `60.0` in PlayerController
- [x] STA `resources.tick` + jab on ASM
- [x] No damage calc in scene; no Cursor-authored `core/` edits

## Tests run

```
godot --headless --path . --script tests/run_all.gd
Suites: 21, failures: 0
```

## Out of scope

- WP-2.3 / 2.12 / 2.9 scene nodes / 2.10 HUD
- Real animation assets beyond placeholder (WP-A.1 assets may already be on main)
