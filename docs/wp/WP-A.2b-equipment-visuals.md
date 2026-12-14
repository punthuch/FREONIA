# WP-A.2b: Swappable warrior outfits and weapons (before A.3)

Owner request 2026-12-14: changing clothes and weapons must work in the game now. Reference: the owner's
"Freonia Warrior Armor Progression Guide.png" (project root). It sets the look and the tier names below: cloth
and rope, then leather, then wood, then iron, then lacquered steel, then gold-inlaid steel with sacred ore at the top.
Palette: deep red, navy, gold, ivory, dark brown. Lore stays as in docs/07 and docs/08; tier titles come only from
the owner's reference.

Base commit for both halves: **311baa3** (tip of local `claude/WP-A.3-arena-art`). Local only: nobody pushes,
opens a PR or publishes. Codex: `codex/WP-A.2b-equip-visuals`. Claude: `claude/WP-A.2b-equip-picker`.

## 1. Codex: assets and visuals API (assets/, data/defs/visual/)
- `assets/models/a2/equip/equipment_visuals.gd`, `class_name EquipmentVisuals`, a Node at `Model/EquipmentVisuals` in
  `assets/models/a2/warrior.tscn` (confirmed by Codex and the owner 2026-12-14). The owner's second reference
  ("Freonia 2D Warrior System Infographic.png") asks for a paper doll: every slot can show any tier (mix and match).
  - `set_piece(slot: StringName, tier_id: StringName) -> bool`. Slots follow the owner's list of 2026-12-14:
    | slot | wear |
    |---|---|
    | hair | hairstyle (look only) |
    | head_1, head_2 | two head layers: hat or helm, and a head ornament |
    | face_1, face_2 | two face pieces: mask, and mouth cloth |
    | neck | necklace, scarf or shoulder sash |
    | top | shirt or body armor |
    | arms | arm armor |
    | bottom | pants |
    | cape | cape |
    | belt | waist sash |
    | feet | shoes |
    | shins | shin guards |
    | knees | knee guards |
    | acc_1, acc_2 | other ornaments (draft: two) |
    | yant | ยันต์, boosts magic (draft: MND) |
    | effect | aura (look only) |

    tier_id is `warrior_10` … `warrior_100`, and `&""` means no piece in that slot.
  - `set_outfit(tier_id) -> bool`: every slot shows that tier.
  - `set_weapon(id) -> bool`: one of `hand_wraps_basic, hand_wraps_reinforced, staff, sword_single, ngao`.
  - Unknown ids return false and change nothing. `get_outfit()`, `get_weapon()`.
  - `list_outfits()` and `list_weapons()` return `Array[StringName]`.
  - `signal visuals_changed(slot, id)`, where slot is `&"outfit"`, `&"weapon"` or a piece slot. It fires only on a real change.
  - The default look is warrior_10 with hand_wraps_basic. Slots and the weapon are independent, and the weapon follows
    `hand_r` through every one of the 8 clips.
- `data/defs/visual/equipment_visuals.json` (`equipvis@1`) lists the tiers and weapons.
- The budget is unchanged: at most 3k tris for any combination, flat colours, origin at the feet, -Z forward, and named meshes.

## 2. Claude: arena picker and inventory link (done locally on `claude/WP-A.2b-equip-picker`)
- Core: `Inventory.SLOTS` = `hands` (the weapon) plus every slot above except hair and effect.
  - Only hands items carry `weapon`.
  - The optional `look` field is the visual id (for example `warrior_30`).
- Data: 160 gear items `warrior_<lv>_<slot>` (16 slots × 10 tiers) (all stats are drafts: armor by tier, END on tops), plus the weapons `staff`,
  `sword_single` and `ngao`, next to the existing hand wraps. Thai names use the owner's tier titles.
- `PlayerEquipment` (child of Player) owns the Inventory and decides what the warrior wears.
  - Equipping goes through core (stats and armor), then `set_piece(slot, look)` and `set_weapon(id)`.
  - Hair and effect are looks only.
  - `wear_set(tier)` wears every piece of a tier and keeps the weapon.
  - If the model has no `set_piece`, it falls back to `set_outfit`.
- `EquipmentPanel` opens with I (the `inventory` action). It has a whole-set row, one row per slot with "none" plus all
  10 tiers, and a weapon row.
- Combat stays muay for now: a sword, staff or ngao changes the look and `hand_weapon()`, but not the attacks.
  The staff and ngao have no weapon@1 rows yet.

## Acceptance
Pressing I in the arena opens the picker. Each outfit and each weapon can be chosen independently while moving and
attacking. The choice survives the other slot changing. The import, `check.gd` and `run_all` pass with 0 failures.
