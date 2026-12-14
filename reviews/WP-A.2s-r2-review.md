# Review: WP-A.2s-r2 walk cycle (Codex, 9d0d4cf)

- **Verdict:** APPROVED by LEAD on 2026-12-14. The owner still has to approve the look.
- **Base:** 93c6978, fast-forwarded on claude/WP-A.4-admin-sandbox.
- **Files changed:** `paperdoll_2d.gd`, `paperdoll_anims.json` and `test_paperdoll_wpa2s.gd` only. No gameplay or core changes.

## Checks run here

**Test runs:**
- `run_all`: 50 suites, 0 failures.
- QA sweep `tools/qa/qa_admin_sweep.gd`: 0 issues.

**Measured in the admin room, with the player walking at 4 m/s through the game's real movement:**
- **Cadence:** 1.09 steps per second, under the 1.1 cap.
- **Planted foot:** it moves only along the ground line of the view, 0.0 px off the line, so it does not float or bob. It slides with the world, as the LEAD decision allows.
- **Hips in the side view:** lowest at the widest stance (373.7 px against 369.3 px in the narrow stance; a larger value is lower). This fixes the owner's complaint that the hips were highest when the legs were spread.

**One measurement artifact:** the first sample after a sudden turn showed an 18 px offset. It came from the view changing during the sample, not from the walk itself, and repeat samples were clean.

**Contact sheet:** [r2_gait.jpg](qa-admin-sandbox/r2_gait.jpg) shows 8 phases. The rows are side walk, front-side walk, front walk and side run, with a ground line drawn under each. The feet meet the line at contact, and the legs pass each other cleanly.

## Notes

- **Front and back views show little leg movement.** Steps toward the camera are mostly depth, so the feet move up and down on the canvas. Owner feedback decides whether to exaggerate it.
- **The walk-in-place preview is the admin room's Animation tab.** Choose walk or run there. With the player standing still, the clip plays at its own cycle with the feet locked to the ground. Nothing new was added to the game for it.
- **Coupling:** `_advance_stride` finds the model with `get_node("../..")`. This is acceptable for the spike. Pass the AnimationPlayer in explicitly if the doll is ever reused somewhere else.
