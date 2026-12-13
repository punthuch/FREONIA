# LEAD system review — 2026-12-13
Scope: repo `punthuch/FREONIA` at main `3e78b1d` (after merging #2 gitignore, #3 WP-2.7, #1 WP-2.2). Verified locally on Godot 4.7.2 headless: `tests/run_all.gd` → `Suites: 16, failures: 0`; `python3 tools/sim/combat_sim.py` OK.

## Decisions taken today
| Item | Decision |
|---|---|
| PR #1 WP-2.2 Player controller (Cursor) | First pass `df0f8d5`: REQUEST CHANGES (dodge timer in scene, STA unspent, no hurtbox, no CombatActor, wrong movement data, missing tests). Cursor fixed all 11 items in `8f8df04`; re-review **APPROVE**, merged. Follow-ups go to WP-2.8 (STA regen not ticked, hard-coded 60 Hz, jab onto ASM). |
| PR #2 gitignore secrets | Merged. |
| PR #3 WP-2.7 strike quality + poise (Claude on PC) | Merged after CI green and a local re-run. Includes contract change (`CombatContext.defender_in_break`, `CombatBus.poise_broken`) recorded in docs/13. |
| `cursor/WP-2.7-quality-poise` | Stop and delete locally; WP-2.7 is done. Never pushed to GitHub. |
| docs/16 local-review flow | Retired. GitHub PR flow (docs/12) is the only path to `main`. |
| Dodge distance | 4 m over active (WP-2.2 spec); docs/09 updated. |

## Findings (priority order)
### P0 — fix now
1. **`main` is unprotected and was force-pushed** to replace the unrelated root. Nothing stops another agent from doing it again. OWNER action: Settings → Branches → protect `main`: require PR, require status check `verify`, block force-push and deletion, include administrators (all agents push as the owner account). LEAD tried to set this via API and it needs the owner's approval.
2. **Repository is public.** It holds the unreleased design. If that is not intended, OWNER should switch it to private (Settings → General → Danger zone). LEAD did not change it.

### P1 — before WP-2.8
3. **Scene layer duplicating core rules** (fixed for dodge in PR #1; the jab timer in `game/player/arena_player.gd` remains). Also `CombatActor` never calls `resources.tick`, so STA does not regenerate in play. Rule going forward: every timed action in a scene runs through one `ActionStateMachine` owned by the actor's `CombatActor`. WP-2.8 must move the jab onto it.
4. **`ActionStateMachine` has no way to read the tick within a phase**, so the scene cannot place i-frame windows (`iframe.from/to` relative to active) or hitbox frames without counting ticks itself. Proposed `contract:` PR (CORE): add `phase_tick() -> int` and `action_id() -> StringName` (read-only). Until it lands, scenes may count `_physics_process` ticks since `action_phase_changed(..., &"active")`.
5. **docs/13 contract drift**: `ActionStateMachine.setup(actor, resources, emitter, rules, rows)` is real but not listed in docs/13; `CombatActor` does not yet own resources/ASM as docs/13 describes. LEAD to update docs/13 in the next contract PR.
6. **`CombatActor` determinism**: `ctx.rng.seed = 1` for every hit (every crit roll identical) and `event.tick = Time.get_ticks_msec()` (wall clock, not sim tick). Needs a per-actor seeded RNG and the physics tick counter. Scene-side fix (Cursor) in WP-2.8.

### P2 — housekeeping
7. **CODEOWNERS uses placeholder handles** (`@codex`, `@cursor`, `@claude`) that are not GitHub users, so GitHub ignores the file. Keep it as documentation, or replace with `@punthuch` if review requests are wanted.
8. **CI runs twice per PR** (`on: [push, pull_request]`). Change to `push: branches: [main]` + `pull_request` to halve runner time. CORE-owned (`.github/workflows`).
9. **Tests asserting draft numbers** (e.g. `dodge_distance must be 3.0`). Tests should read tunables from `data/` and assert behaviour.
10. New scripts `player_controller.gd.uid` and `test_player_controller_wp22.gd.uid` were not committed (Godot regenerates them on import, so every agent gets a different UID). Cursor should commit `.uid` files with new scripts, as earlier WPs did.

## P2 status (docs/11)
| WP | Owner | Status |
|---|---|---|
| 2.1 InputMap | Cursor | merged |
| 2.2 Player controller | Cursor | merged (#1) |
| 2.3 Iso camera | Cursor | next (2.2 done) |
| 2.4 ActionStateMachine | Codex | merged |
| 2.5 Combos | Codex | merged |
| 2.6 Skills & mastery | Claude-PC (CORE) | next |
| 2.7 Quality + poise | Claude-PC | merged (#3) |
| 2.8 ASM ↔ AnimationTree + hitboxes | Cursor | can start; best after phase_tick contract |
| 2.9 Enemy AI | Cursor node + CORE decision | CORE decision logic can start now |
| 2.10 HUD | Cursor | can start (reads bus only) |
| 2.11 Feel checklist | LEAD | this PR (`docs/qa/feel-checklist-p2.md`) |
| 2.12 Click-to-move + RO camera | Cursor | after 2.2, 2.3 |
| 2.13 Auto-attack logic | CORE | can start now (needs 2.4, 2.5: done) |

## Next-step plan
**Cursor (SCENE), now:** commit the two missing `.uid` files → WP-2.3 camera → WP-2.10 HUD → WP-2.8 (with jab moved onto ASM) → WP-2.12. One branch per WP, always from latest `main`.

**Claude on owner's PC (CORE), now:** `contract: ASM phase_tick/action_id` (small, unblocks 2.2 iframes and 2.8) → WP-2.6 skills & mastery → WP-2.13 auto-attack. Open PRs directly (or push the branch and LEAD opens the PR).

**Codex (CORE), from ~02:20 Bangkok:** WP-2.9 enemy decision logic (perception/telegraph/attack choice as pure RefCounted, deterministic, tested), then CI trigger fix (finding 8). Codex and Claude-PC must not take the same WP: Claude-PC owns 2.6 and 2.13, Codex owns 2.9-logic.

**LEAD:** review every PR against docs/12 checklist, re-run tests on Godot 4.7.2 headless, merge when green; update docs/13 with the ASM contract; schedule G2 playtest once 2.2, 2.3, 2.8, 2.9, 2.10 are merged.

**OWNER:** protect `main` (finding 1), decide public/private (finding 2).
