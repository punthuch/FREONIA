# Agent instructions — The Legend of the Unbound
Original Thai fantasy action RPG (offline first, MMORPG later). Godot 4 / typed GDScript. Not a clone of any game.
## Read first
docs/00-source-of-truth.md (binding concepts), then 01–03 (design, attributes, combat), 07 FREONIA classes, 08 world, 09 controls, 10 systems, 11 phases, 12 team workflow, 13 interfaces, 14 team play, 15 RO×Seal gameplay blend, 17 vision and M1 plan, 06 decisions. Your task is always one Work Package (WP-x.y) from 11 or docs/wp/.
## Roles (docs/12)
- Codex = CORE: core/, tests/, tools/, .github/. Pure RefCounted logic, deterministic, tested. No scenes/UI/InputMap.
- Cursor = SCENE: game/, ui/, scenes/, assets/, project.godot InputMap. Never computes damage or rules; calls core.
- Claude = LEAD: docs/, data/content/, core/contracts/. Specs, reviews, decisions.
- Owner (Phanthuch) approves designs and gates and merges.
- Current staffing (owner 2026-12-14, docs/17 D-7): Cursor is out of quota, so a Claude Remote Control session on the owner's PC ("Claude-local") takes the SCENE role and also core work; Codex designs visual assets in assets/ (delivered via the owner); the cloud Claude is LEAD.
## Rules
Approved concepts are binding; numbers are drafts and live in data/, never hard-coded. Never invent approval; record questions in docs/06-decisions.md. Do not change core/contracts signatures except in a "contract:" PR approved by LEAD. Preserve Thai labels and stable English IDs; user-facing text uses localization keys. Lore is limited to 07, 08 and the owner-approved world plan in 17 (FREONIA); do not invent further story, names or lore; never real royal names, institutional branding, or copied assets. Inspect the repo before editing; never overwrite unrelated files or another agent's branch. One WP per branch/PR. Add tests for every rule and failure case; run Godot headless and paste exact commands and output, or state the runtime was unavailable. Never claim tests passed without running them. Client input is untrusted; the future server owns combat and progression. Ask before destructive changes. End every task with the standard report in docs/12.
