# Handoff prompts — P0 และ P1 (คัดลอกไปวางให้ agent ได้ทันที)
ลำดับที่แนะนำ: Cursor WP-0.1 → Codex WP-0.2/0.3/0.4 → (ขนาน) Codex WP-1.1…1.4 กับ Cursor WP-1.5 → Codex 1.6, 1.7
ทุก prompt สมมติว่า repo มี AGENTS.md และ docs/ จากแพ็กเกจนี้แล้ว

---
## สำหรับ Cursor — WP-0.1 Repo skeleton
```
You are the SCENE agent for "The Legend of the Unbound" (Godot 4, typed GDScript).
Read AGENTS.md, docs/12-team-workflow.md and docs/13-interfaces.md first.
Task WP-0.1: Create the Godot 4 project skeleton exactly per the folder layout in docs/13 (empty folders get a .gdkeep), a Godot .gitignore, physics layer names per docs/13, and a placeholder main scene scenes/boot/boot.tscn that prints the version. Use Forward+ renderer unless the owner says otherwise; record the Godot version you used in docs/adr/ADR-001-engine-version.md (status: proposed).
Do not touch core/, tests/ or docs/ other than the ADR. Do not copy the old prototype; Codex will move it in WP-0.2.
Branch: cursor/WP-0.1-skeleton. Open one PR. End with the standard report from docs/12 (changed files, what you ran and the exact output, open questions).
```

## สำหรับ Codex — WP-0.2 + WP-0.3 + WP-0.4 Core move, test runner, CI
```
You are the CORE agent for "The Legend of the Unbound" (Godot 4, typed GDScript).
Read AGENTS.md and all of docs/ (00–13). WP-0.1 skeleton is merged.
Tasks:
WP-0.2 Move prototype/attributes/* to core/attributes/ and prototype/tests/test_attributes.gd to tests/core/; fix preload paths; keep behaviour identical. Delete prototype/demo only if the owner approved; otherwise move it to tests/scenes/attributes_demo/.
WP-0.3 Add tests/run_all.gd (extends SceneTree) that discovers tests/**/test_*.gd, runs each, counts failures, prints a summary and quits with exit code 1 on any failure. Replace bare assert() (which is stripped in release and only warns headless) with a small check helper that records failures. Prove it: temporarily break one check, show the non-zero exit, then revert.
WP-0.4 Add .github/workflows/ci.yml that installs a pinned Godot 4 headless build, imports the project, runs tests/run_all.gd, and runs python3 tools/sim/combat_sim.py.
Rules: only edit core/, tests/, tools/, .github/. No UI, no .tscn except the moved demo. Branch codex/WP-0.2-0.4-foundation, one PR. Run the commands and paste exact output; if Godot is unavailable say so. End with the standard report from docs/12.
```

## สำหรับ Codex — WP-1.1 ถึง WP-1.4 (หลัง G0)
```
CORE agent. Read AGENTS.md, docs/02, 03, 10, 11, 13.
Do these as separate PRs in order, each with tests and the standard report:
WP-1.1 Attributes: make every acceptance item in docs/02 a named test (budget boundaries, cost boundaries, derived base values, unknown IDs, invalid bonuses, exact cap, insufficient points, modifier replace/remove, negative floor, retrain, JSON roundtrip, invalid save atomicity, signal emitted only on successful mutation).
WP-1.2 Weapon scaling: data/defs/weapons/*.json for the 10 weights in docs/03 (schema weapon@1 with weapon_power), a DefRegistry loader that rejects unknown attribute IDs and weights not summing to 1 (±0.001), and pure attack() per docs/03.
WP-1.3 Damage engine: implement core/contracts CombatContext/CombatResult as given in docs/13 and CombatResolver.resolve for neutral single-component damage, quality, guard/shield/parry, armor factor. Element, type resistance and barrier are explicit stubs returning neutral defaults. Rounding: round half away from zero once at the end (provisional until ADR-003). Deterministic with injected RNG.
WP-1.4 Resources: current HP/STA/MP with max from derived stats, spend/regen per fixed tick, clamp, death signal, behaviour when max changes = keep ratio (provisional, flag in report).
Never change approved concepts; put every number in data. Do not start P2 work.
```

## สำหรับ Cursor — WP-1.5 Hitbox arena (ขนานกับ Codex)
```
SCENE agent. Read AGENTS.md, docs/09, 12, 13.
WP-1.5: Build scenes/arena/arena_grey.tscn: flat floor, an isometric test camera (simple, full camera is WP-2.3), a capsule player that can perform ONE punch on LMB using hard-coded timing from data/defs/actions/muay_punch_jab.json (create the file per the schema in docs/13), and a training dummy with a hurtbox. Use the physics layers from docs/13. Each active window may register at most one hit per target. On hit, build a CombatContext and call CombatResolver.resolve; if Codex's resolver is not merged yet, use the stub in core/contracts (ask the LEAD if it is missing) — never calculate damage in the scene. Show a floating damage number and print the CombatResult.
Add tests/scenes/test_single_hit.gd (headless) proving one press = exactly one combat_event.
Only edit game/, scenes/, ui/, data/defs/actions/, tests/scenes/. Branch cursor/WP-1.5-hitbox-arena. Standard report from docs/12.
```
