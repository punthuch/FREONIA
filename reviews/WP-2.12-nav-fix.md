# WP-2.12 re-PR | Cursor — nav / bake / ray LEAD items

Branch `cursor/wp-2.12-nav-fix-eac2` from `origin/main`. SCENE only. Supersedes incomplete #18 landing per FREONIA LEAD.

## Changes
- a. `get_nav_wish`: follow remaining NavigationAgent3D path points on XZ; removed straight-line / `dot>0.25` fallback
- b. `arena_nav_bake`: `parse_source_geometry_data` + `PARSED_GEOMETRY_STATIC_COLLIDERS`, mask WORLD; agent sizes from `data/defs/movement/nav.json`
- c. `_raycast_at_screen`: drop `PLAYER_HURTBOX`; exclude host RIDs; `probe_ground_at_screen` test seam
- d. Tests: obstacle path arrives; click dummy → `combat_event` on `training_dummy`; probe under capsule → ground

## Verification
```
godot --headless --path . --script tests/run_all.gd
Suites: 45, failures: 0
```
Godot 4.7.2.stable (headless). Asia/Bangkok.
