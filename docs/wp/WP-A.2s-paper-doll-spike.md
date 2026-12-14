# WP-A.2s: 2D paper-doll spike (approved by the owner 2026-12-14)

The owner rejected the low-poly look (those models stay as system test stand-ins).

## Owner's answers
- **Who draws:** AI makes all the art.
- **Views:** enough views that walking looks smooth in every direction.
- **Tools:** Godot's free tools first. A paid tool such as Spine is allowed if Godot isn't pretty enough.

## Goal
Prove the look before any wider change. The scope:
- the warrior at tiers 10 and 100;
- `top`, `bottom` and `cape`, plus one weapon (`sword_single`), all swappable;
- the clips idle, walk and punch;
- 5 drawn views mirrored to 8 directions, in the 3D arena.

Nothing else switches renderer yet. The 3D stand-in stays the default, and the spike is turned on per character.

Base: `claude/WP-A.2s-paper-doll`, the commit that adds this file. Codex works on `codex/WP-A.2s-pieces`, and Claude on
`claude/WP-A.2s-renderer`. Everything stays local: nobody pushes, opens a PR or publishes.

## 1. Views and directions
- The drawn views are `s, se, e, ne, n`, where `s` means facing the camera.
- `sw`, `w` and `nw` are `se`, `e` and `ne` mirrored horizontally. **Draw nothing asymmetric that would break when
  mirrored**, such as a weapon held in the "wrong" hand. Mirroring swaps the left and right parts.
- The renderer picks the view from the actor's facing relative to the camera yaw, in 8 sectors of 45°.

## 2. Canvas, scale and pivot (every PNG)
| rule | value |
|---|---|
| canvas | 512 × 512 px, transparent, straight (not premultiplied) alpha |
| origin | the feet, at pixel (256, 480) |
| scale | 256 px = 1 m. The chibi warrior is about 1.5 m tall, about 384 px |
| pose | every part is drawn **in place in the rest pose** of its view (2.3), on the full canvas. The renderer trims it on import, so no offsets need recording |
| style | clean chibi anime lines, flat cel shading with at most 2 tones, and the palette of the owner's reference (deep red, navy, gold, ivory, dark brown) |

## 3. Rig
### 3.1 Bones
The bones form one Skeleton2D tree, with the same names in every view:

```
root (feet)
└ hips
  ├ torso ─ chest ─ neck ─ head
  │          ├ upper_arm_l ─ forearm_l ─ hand_l
  │          ├ upper_arm_r ─ forearm_r ─ hand_r
  │          └ cape_root ─ cape_1 ─ cape_2
  ├ thigh_l ─ shin_l ─ foot_l
  └ thigh_r ─ shin_r ─ foot_r
```

`_l` and `_r` are the character's own left and right.

### 3.2 Sockets
The sockets are Marker2D nodes:
- `hand_r_socket` is the main weapon.
- `hand_l_socket` is the off-hand, which is out of scope for the spike.
- `back_socket` is the back slot.

### 3.3 Rest pose file
Codex supplies the rest pose of each view in `assets/paperdoll/warrior/rig/<view>.json`:

```json
{"schema": "paperdoll_rig@1", "view": "se",
 "bones": {"hips": {"parent": "root", "pos": [256, 330]}, "torso": {"parent": "hips", "pos": [256, 300]}, "...": {}},
 "sockets": {"hand_r_socket": {"bone": "hand_r", "pos": [300, 300], "rot_deg": -30}}}
```

`pos` is the bone's joint on the canvas, in pixels.

**Agreed with Codex on 2026-12-14:**
- The rig may list a `root` bone at `[256, 480]`.
- `hand_r_socket.rot_deg` is 0.
- The sword is drawn in place in the right hand and follows `hand_r`.
- Tier `warrior_50` is added. The renderer finds looks from the folders.

### 3.4 Cloth
- The cape and loose sash ends are split into pieces on `cape_root`, `cape_1` and `cape_2`.
- The renderer swings them with a spring that lags the body's motion.
- No mesh skinning is needed for the spike.

## 4. Pieces and files
```
assets/paperdoll/warrior/
  rig/<view>.json                         rest pose per view (Codex)
  body/<view>/<bone>.png                  bare body: head, chest, arms, legs (skin) (Codex)
  body/<view>/<bone>_mask.png             optional, see 5
  pieces/<look>/<slot>/<view>/<bone>.png  gear pieces, e.g. pieces/warrior_100/top/se/chest.png (Codex)
  pieces/<look>/<slot>/<view>/<bone>_mask.png
assets/paperdoll/weapons/<item_id>/<view>.png   weapon drawn in place on the full canvas in the right hand, rest pose (Codex)
data/defs/visual/paperdoll_layers.json    draw order per view (Claude, Codex adjusts)
game/visual/paperdoll/                    renderer (Claude)
```

### 4.1 Bones per piece
A piece draws one PNG per bone it covers.

| slot | bones it may cover |
|---|---|
| `top` | chest, torso, upper_arm_l/r |
| `bottom` | hips, thigh_l/r, shin_l/r |
| `cape` | cape_root, cape_1, cape_2 |

Any other bone file is ignored.

### 4.2 Looks and empty pieces
- `<look>` is the tier id (`warrior_10`, `warrior_100`), the same ids that A.2c `set_piece(slot, look)` uses.
- A missing file means that piece shows nothing on that bone.

## 5. Dye mask
Each piece PNG may have a `_mask.png` of the same size:
- red holds `primary`, green holds `secondary` and blue holds `accent`, with intensity from 0 to 255;
- the shader mixes in the dye colour where the mask is set: `rgb = mix(base, luma(base) * dye * 2.0, mask.c)`;
- a pixel with no mask, or a channel with no dye, keeps the drawn colour.

The same rule later covers skin, hair and eye recolours through a body mask.

## 6. Layer order
`data/defs/visual/paperdoll_layers.json` gives a back-to-front list per view of `"<slot or body>:<bone>"`.

```json
{"schema": "paperdoll_layers@1",
 "views": {"s": ["cape:cape_2", "cape:cape_1", "cape:cape_root", "body:upper_arm_l", "top:upper_arm_l", "...", "weapon"],
           "n": ["weapon", "body:upper_arm_r", "...", "cape:cape_root", "cape:cape_1", "cape:cape_2"]}}
```

The weapon's entry is `weapon:hand_r`. Mirrored views use the same list unchanged, because the whole picture is mirrored.

## 7. Clips
- The clips are `idle`, `walk` and `punch`, keyed on bone rotations and positions for each view.
- Claude authors a first pass in code from the rest pose, and Codex may tune it. For the spike, clips live in `data/defs/visual/paperdoll_anims.json` (`paperdoll_anim@1`).
- `punch` maps to the combat phases windup, active and recovery through `ActorVisual`, as the 3D clips do today.

## 8. Renderer (Claude)
- **Drawing:** `PaperDoll2D` (Skeleton2D) draws into a transparent SubViewport of 512 × 512.
- **In the world:** a `Sprite3D` shows it. It turns to face the camera around a pivot at the actor's feet, so it stays parallel to the screen and the steep camera doesn't squash it. It uses `pixel_size = 1/256`, is unshaded and uses alpha discard. A blob shadow is to do.
- **Wardrobe API:** it implements the WP-A.2c API under the name `EquipmentVisuals`: `set_piece`, `set_weapon`, `set_dye`, `list_*` and `visuals_changed`. The game's picker, wardrobe and save work unchanged.
- **Switch:** `ActorVisual.use_paper_doll(art_root, weapons_root)`. The arena turns the paper doll on for the player when `res://assets/paperdoll/warrior/rig/s.json` exists.

## 9. Acceptance
- **In the arena,** the warrior at tiers 10 and 100:
  - walks in 8 directions while the camera turns, with no view flicker at the sector edges;
  - punches;
  - swaps top, bottom, cape and the sword independently through the I picker;
  - takes dye on the top.
- **Tests:** `run_all` passes with 0 failures and a new scene test covers:
  - view selection for all 8 sectors and camera yaw;
  - piece swaps;
  - a dye mask;
  - a missing file shows nothing.
- **Review:** the owner judges the look from screenshots and a short capture before any wider rollout.
