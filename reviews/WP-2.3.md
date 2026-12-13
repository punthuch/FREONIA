# WP-2.3 | Cursor
Branch `cursor/WP-2.3-isometric-camera` from `origin/main` (`e982d46`).
## Changes
RO-style isometric camera (docs/09, 15): pitch 50° (40–60), FOV ~30°, follow lerp, free yaw 360° + reset north, 3 zoom levels, lock-on framing (player+target), occlusion dither fade. Tunables in `data/defs/camera/iso.json` (`camera_iso@1`). Arena wires `lock_on` + stick `cam_rotate_vector`. TrainingDummy in `lock_on_target`. Floor in `no_camera_fade`. No `core/` edits. WP-2.8 APPROVE follow-ups (RNG seed / hit_stop per quality / docs/13) intentionally not touched.
## Files
```
 data/defs/camera/iso.json                 | new camera_iso@1
 game/camera/iso_test_camera.gd            | full RO camera
 game/enemies/training_dummy.gd            | lock_on_target group
 scenes/arena/arena_grey.gd                | lock_on + cam stick wiring
 scenes/arena/arena_grey.tscn              | drop hardcoded camera exports
 tests/scenes/test_iso_camera_wp23.gd      | headless acceptance
 reviews/WP-2.3.md                         | this report
```
## Verification
```
godot --headless --path . --script tests/run_all.gd
```
Exact trailing result (Godot 4.7.2 stable):
```
Suites: 25, failures: 0
```
(WP-2.3 suite alone: `WP-2.3 iso camera tests passed`)
## Acceptance
- [x] Follow lerp (not snap)
- [x] Free yaw + reset north
- [x] Zoom 3 levels
- [x] Lock-on shows player+target (midpoint focus)
- [x] Occlusion fade on WORLD occluders
- [x] No combat auto-rotate
- [x] No core/ edits
## Contract changes
none (new data schema `camera_iso@1` under SCENE-owned camera path; LEAD may note in docs/13 if desired)
## Open questions
none blocking; pitch player-control left as data export only (40–60 clamp)
## Next step
WP-2.12 click-to-move + RO camera RMB (after this PR opens)
