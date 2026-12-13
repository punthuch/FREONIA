# ADR-001: Engine version

- Status: **proposed**
- Date: 2026-12-13
- Deciders: SCENE (Cursor) for WP-0.1; OWNER approval required
- WP: WP-0.1

## Context

The project targets Godot 4 with typed GDScript, Forward+ rendering, and headless CI/tests. `docs/06-decisions.md` previously listed a draft pin of Godot 4.4.x (P-07). The owner-provided runtime for this skeleton pass is **Godot 4.7.2 stable** (Windows console/editor binary).

## Decision (proposed)

Pin the game project to **Godot 4.7.2 stable**.

- Renderer: **Forward+** (`renderer/rendering_method="forward_plus"` in `project.godot`)
- Features tag: `PackedStringArray("4.7", "Forward Plus")`
- Local binary used for WP-0.1 verification: `Godot_v4.7.2-stable_win64.exe` (owner Desktop / OneDrive path)

## Consequences

- Codex CI (WP-0.4) should install the same minor/patch when pinning the headless build.
- Prototype under `prototype/` historically used gl_compatibility / older builds; WP-0.2 move must not change this ADR without OWNER.
- Until OWNER accepts this ADR, status remains **proposed** (not accepted).

## Alternatives considered

- Godot 4.4.x (earlier LEAD draft P-07) — superseded for this proposal by the 4.7.2 binary the owner directed Cursor to use for WP-0.1.
- Compatibility renderer — rejected for the main game; Forward+ is the WP-0.1 default unless OWNER says otherwise.
