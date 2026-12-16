# WP-2.3.1 | Cursor — occlusion fade LEAD fix

Branch `cursor/wp-2.3.1-fade-eac2` from `origin/main`. SCENE only.

## Changes (`iso_test_camera.gd`)
- Collider subtree only for fade mesh collect (removed `parent.get_children()` sibling sweep)
- `TRANSPARENCY_ALPHA_HASH`
- Store / restore original `material_override` + per-surface overrides when fade ends
- Apply fade alpha to all mesh surfaces

## Verification
```
godot --headless --path . --script tests/run_all.gd
Suites: 45, failures: 0
```
Godot 4.7.2.stable (headless). Asia/Bangkok.
