# Review request — WP-2.11 Feel checklist + playtest script
- Agent: CLAUDE (LEAD)
- Branch: claude/project-thread-nfvovt
- Depends on: none (used at G2 once P2 WPs are merged)

## What changed
- `docs/qa/feel-checklist-p2.md`: G2 feel checklist (8 areas, mandatory items, scoring, pass rule) and a timed 10-minute playtest script with a results template.
- LEAD doc sync: `docs/qa/lead-system-review-2026-12-13.md` (system review, P2 status, next-step plan); docs/09 dodge distance 4 m per WP-2.2 spec; docs/16 marked retired now that GitHub PRs exist.

## Tests run
Docs only. `godot --headless --path . --script tests/run_all.gd` on main `3e78b1d` → `Suites: 16, failures: 0`.

## Acceptance (docs/11 WP-2.11)
- [x] Checklist document in `docs/qa/`

## Out of scope
No code, data or contract changes.
