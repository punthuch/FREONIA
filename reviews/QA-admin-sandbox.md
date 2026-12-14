# QA: admin test room (`scenes/admin/admin_sandbox.tscn`)

- **Tested:** 2026-12-14, by Claude (LEAD), standing in for Cursor (out of weekly quota).
- **Build:** 7b709c8 plus the fixes below. Local only.
- **How:**
  - an automated sweep, [`tools/qa/qa_admin_sweep.gd`](../tools/qa/qa_admin_sweep.gd), run headless at a fixed 60 fps;
  - rendered contact sheets of the doll canvas (5 clips × 8 directions × 4 outfits);
  - windowed FPS on this PC with vsync off.
- **Reproduce:**
  ```
  godot --headless --fixed-fps 60 --path . --script res://tools/qa/qa_admin_sweep.gd
  ```
  The sweep prints `ISSUE …` lines and ends with `issues: N`.

## Result

**0 open issues after fixes.**
- **Found:** 2 bugs, both mine, both fixed.
- **To decide:** 4 notes, listed under "Notes (not bugs)".

| area | what was driven | outcome |
|---|---|---|
| **Wardrobe** | <ul><li>230 gear items worn and removed one by one in 23 slots</li><li>every weapon</li><li>every off-hand × main hand (the two-handed rule)</li><li>fashion looks: 10 looks per slot</li><li>hide</li><li>dye: 3 channels × 12 colours per slot</li><li>all appearance options</li><li>5 outfits saved and worn back</li><li>clothes changed during an attack</li></ul> | pass after fix 1 |
| **Combat** | <ul><li>4 attacks from idle</li><li>4 combos</li><li>dodge</li><li>holding guard 10 s against the spear soldier (14 blocked hits)</li><li>timed guard presses</li></ul> | pass after fix 2. Combos: 4 of 4 reported by the game. Parry: every timed press was a parry (6 of 6 in the sweep, 8 of 8 in a clean run). |
| **Animation** | <ul><li>8 clips × 8 directions at 0.1×</li><li>stepped frame by frame, checking every bone stays on the canvas</li><li>slow 360° turn in 0.5° steps</li></ul> | pass. Every direction shows the right view and mirror. 0 bones off the canvas. 0 flip-backs on the slow turn, so no flicker. |
| **Effects** | <ul><li>all 30 effect buttons</li><li>leftovers checked 11 s later (the longest status lasts 10 s)</li><li>camera shake reset</li><li>hit-stop released</li></ul> | pass. Nothing left behind. |
| **Overlays** | hitbox view on and off, debug text | pass |
| **Performance** (this PC, 1600×900, windowed) | <ul><li>quiet room</li><li>busy room: hitboxes on, 3 soldiers, effects every 10 frames</li></ul> | <ul><li>quiet: about 1300 FPS, 126 MB video memory, 87 MB static memory</li><li>busy: about 520 FPS, 137 MB and 94 MB</li><li>see note 4 for the one-off hitches</li></ul> |

## Bugs found and fixed

### 1. Tiers without art kept showing the previous tier's clothes
- **Severity:** major (wrong outfit on screen).
- **Repro:**
  1. Open the wardrobe.
  2. Wear Lv 90 (top, bottom, cape).
  3. Wear Lv 20.
- **Expected:** a Lv 20 look, or the nearest drawn tier.
- **Actual:** the Lv 90 pieces stayed on screen while the gear said Lv 20.
- **Cause:** art exists only for Lv 10, 50 and 100. `set_piece` refused other tiers, so the old piece stayed. The sweep logged 21 cases.
- **Fix:**
  - `PaperDollEquipmentVisuals.art_look()` picks the nearest drawn tier at or below the requested one (otherwise the lowest above): Lv 20–40 show Lv 10, Lv 60–90 show Lv 50.
  - Tested in `test_paperdoll_wpa2s.gd`.
  - When Codex draws more tiers, they are used automatically.

### 2. The combo button stalled on "Elephant Quake" (teep → elbow → knee)
- **Severity:** minor (admin tool only).
- **Repro:** admin panel → Combat → press the Elephant Quake combo button.
- **Expected:** the 3 attacks play and the game reports the combo.
- **Actual:** it stopped after the teep.
- **Cause:** the elbow press was refused during the teep's early recovery. The button had already counted its one press, so it gave up.
- **Fix:**
  - The button presses again each frame until that attack starts, like a player pressing repeatedly.
  - It reports success only when the game itself reports the combo (`CombatBus.combo_triggered`).
  - All 4 combos now pass.

## Notes (not bugs)

1. **The doll draws only top, bottom, cape and the main weapon.**
   - The other 20 slots and the off-hand are stored and saved, and the wardrobe shows them, but nothing is drawn yet.
   - Appearance options (skin, hair colour and so on) are not drawn by the 2D renderer yet.
   - This waits on more art from Codex.
2. **The sword changes hands in mirrored views.**
   - Directions 1–3 are mirrors of 5–7. Visible in [the Lv 100 sheet](qa-admin-sandbox/sheet_t100.jpg), columns 4 and 6.
   - Already reported to Codex. It is fixed with per-hand art or a mirror rule for weapons.
3. **The dodge pose barely differs from idle at mid-dodge** (bottom row of every sheet).
   - The 2D clips are drafts I made in code; the dodge needs a real pose (a lean or tuck).
   - Low priority until the art direction is approved.
4. **One-off frame hitches** (worst frames of 112 ms in the quiet room and 49 ms in the busy room) appear the first time something is drawn, most likely shader compiling.
   - The sweep repeats the same effects without hitches.
   - If it shows in normal play, warm the effects up at load.

Other behaviour seen during the run, which is not a bug in the room:
- **The training dummy hits back:** it attacks the player when close (seen in the guard test). This is the current arena behaviour.
- **Holding guard never parries:** only the press opens the 0.15 s parry window, as docs/09 specifies.

## Screenshots

- [The room](qa-admin-sandbox/room.jpg): the admin panel on the left, the wardrobe on the right, and a burn status on the dummy.
- Contact sheets (rows: idle, walk, wind-up, strike, dodge; columns: directions 0–7 as the panel numbers them, from back through front):
  - [Lv 100 with a sword](qa-admin-sandbox/sheet_t100.jpg)
  - [Lv 10](qa-admin-sandbox/sheet_t10.jpg)
  - [Lv 50 with jade and crimson dye](qa-admin-sandbox/sheet_t50dye.jpg)
  - [top and bottom hidden](qa-admin-sandbox/sheet_hidden.jpg): the body shows underneath with no gap.
- Layer order checked on all sheets: hair over headband tails, cape behind the body in front views and over it in back views, sword in front of the hand. Nothing was out of order, missing or detached in any frame shown.

## Re-test after WP-A.2s-r1

- **Tested:** 2026-12-14.
- **Build:** d99d564, which merges Codex's art (ac227da) with the renderer change (dbee33f).

**Checks:**
- `check_art.gd`: 1120 layers and 8 grips, 0 failures.
- `run_all`: 50 suites, 0 failures.
- QA sweep: 0 issues.

**Notes 2 and 3 are fixed:**
- **Note 2, the sword changing hands:** mirrored views now use the sw, w and nw sword art on hand_l, drawn just under that hand. The sword stays in the same hand in all 8 directions, and the strike uses that arm.
- **Note 3, the dodge pose:** the dodge now crouches 24 px, leans 26°, bends the knees 40° and raises the arms, with the feet kept on the ground. The values come from `paperdoll_anims.json`.

**All 10 tiers now have their own art**, plus the hips and torso under the clothes, so hiding the top and bottom leaves no gap.

**Screenshots:**
- [Sword in 8 directions](qa-admin-sandbox/r1_dirs.jpg), with rows for idle, strike and mid-dodge.
- [Dodge over time](qa-admin-sandbox/r1_dodge.jpg), with rows for front, side, mirrored side and mirrored front-side.
- [All 10 tiers, dressed and with top and bottom hidden](qa-admin-sandbox/r1_tiers.jpg).

**Known limitation:** in the back-left direction the sword sits behind the body and is mostly hidden. That is correct for the far hand.
