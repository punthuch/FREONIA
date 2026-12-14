# WP-2.12 re-PR | Cursor — nav / bake / ray LEAD items

Branch `cursor/WP-2.12-nav-fix` from `origin/main`. SCENE only. Supersedes incomplete #18 landing per FREONIA LEAD.

## Changes
- a. `get_nav_wish`: follow `next_path_position` only; removed `dot>0.25` straight-line fallback
- b. `arena_nav_bake`: `parse_source_geometry_data` + `PARSED_GEOMETRY_STATIC_COLLIDERS`, mask WORLD; agent sizes from `data/defs/movement/nav.json`
- c. `_raycast_mouse`: drop `PLAYER_HURTBOX`; exclude host RIDs; `probe_ground_at_screen` test seam
- d. Tests: obstacle path arrives; click dummy → `combat_event` on `training_dummy`; probe under capsule → ground

## Verification
```
godot --headless --path . --script tests/run_all.gd
```
Exact trailing result TBD.
