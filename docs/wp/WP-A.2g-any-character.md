# WP-A.2g — Paper doll for any character (renderer)

- **Owner:** LOCAL (game/).
- **Art:** CODEX (assets/).
- **Status:** done locally on 2026-12-14.
- **Base:** the A.2s renderer (`game/visual/paperdoll/`).

## Goal

New characters drop in as art folders with no code changes:
- the other 4 classes: hunter, sorcerer, sage, artisan;
- kru_muay and other NPCs;
- training_dummy and soldier_spear;
- later enemies.

## Character folder

`assets/paperdoll/<id>/`

| file | required | meaning |
|---|---|---|
| `rig/<view>.json` | at least `s` | `paperdoll_rig@1`, one file per drawn view (`s`, `se`, `e`, `ne`, `n`). Missing views fall back to the nearest drawn view around n–ne–e–se–s. A character drawn only from the front works. |
| `rig/*.json` → `root.pos` | no, default (256, 480) | Where the feet are on the 512 canvas. The 3D sprite is placed so these feet stand on the actor's position. |
| `body/<view>/<bone>.png` (+ `_mask.png`) | yes | Same as the warrior. |
| `pieces/<look>/<slot>/<view>/<bone>.png` | no | Outfit pieces. The slots are found from the folder names, not from a fixed list: top, bottom and cape first, then the rest by name. The wardrobe API lists exactly these slots. |
| `layers.json` | no | `paperdoll_layers@1` for this character. Without it, the shared `data/defs/visual/paperdoll_layers.json` is used. |
| `anims.json` | no | `paperdoll_anim@1`. Its `defaults` and `clips` values are laid over the shared `data/defs/visual/paperdoll_anims.json` key by key. |

**Bones and rig shape:**
- Bone names follow the warrior rig.
- A pose skips bones that are missing.
- The clips assume a humanoid. A 4-legged rig, such as the buffalo boss, needs its own pose set; that is a later work package.

## Which actor uses which folder

`data/defs/visual/paperdoll_characters.json` (`paperdoll_characters@1`) maps a CombatActor `actor_id` to an art folder:
- A trailing `_<number>` is ignored, so spawned copies such as `soldier_spear_2` match `soldier_spear`.
- `ArenaGrey.apply_paper_doll(node)` switches an actor to its paper doll when `rig/s.json` exists. Without that file, the actor keeps its 3D stand-in.
- Today the table lists the player (warrior), training_dummy and soldier_spear.

## Clips

| clip | length | loops | notes |
|---|---|---|---|
| idle | 2.0 s | yes | |
| walk | 0.8 s | yes | |
| run | 0.5 s | yes | |
| windup | 0.3 s | no | |
| active | 0.3 s | no | |
| recovery | 0.3 s | no | |
| dodge | 0.5 s | no | |
| hit | 0.35 s | no | |
| talk | 1.2 s | yes | New: nod plus an open-hand gesture. `ActorVisual.talk(true/false)` starts and stops it. |
| fall | 0.8 s | no, holds the last frame | New: the body topples like a plank about the feet and stays inside the canvas. It plays automatically when the CombatBus reports the actor's `actor_died`. A revive returns the actor to normal clips. |

The tunable values (draft numbers) are:
- `talk_nod` 4 and `talk_gesture` 30;
- `fall_angle` 80, `fall_knees` 25 and `fall_rest` 90.

## Tests

`tests/scenes/test_paperdoll_wpa2s.gd` uses a second fixture character with:
- only the `s` view;
- feet at (256, 460);
- its own `layers.json` and `anims.json`;
- a `sash` slot.

It checks:
- the view fallback;
- the feet placement;
- the slot discovery;
- the own layers and anims;
- the art folder lookup per actor id;
- the fall and talk poses.

`tests/scenes/test_admin_sandbox.gd` checks that defeat plays the fall clip, revive stands the actor back up, and the talk clip plays.
