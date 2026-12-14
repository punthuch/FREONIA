# WP-A.2b: Swappable warrior outfits and weapons (before A.3)

Owner request 2026-12-14: changing clothes and weapons must work in the game now. Reference: the owner's
"Freonia Warrior Armor Progression Guide.png" (project root). It sets the look and the tier names below: cloth
and rope, then leather, then wood, then iron, then lacquered steel, then gold-inlaid steel with sacred ore at the top.
Palette: deep red, navy, gold, ivory, dark brown. Lore stays as in docs/07 and docs/08; tier titles come only from
the owner's reference.

Base commit for both halves: **311baa3** (tip of local `claude/WP-A.3-arena-art`). Local only: nobody pushes,
opens a PR or publishes. Codex: `codex/WP-A.2b-equip-visuals`. Claude: `claude/WP-A.2b-equip-picker`.

## 1. Codex: assets and visuals API v2 (assets/, data/defs/visual/)
Owner approved the full wardrobe on 2026-12-14 ("จัดไปให้สุดยอดไปเลย"). Every number and option id is a draft.

### 1.1 Slots
A paper doll: every slot can show any tier, mix and match (second reference, "Freonia 2D Warrior System Infographic.png").
"Gear" slots are inventory items that carry stats. "Look" slots are appearance only.

| slot | kind | wear |
|---|---|---|
| hair | look | hairstyle (see appearance) |
| head_1 | gear | hat or helm |
| head_2 | gear | head ornament |
| mongkhon | gear | มงคล head ring (Muay Thai) |
| face_1 | gear | mask |
| face_2 | gear | mouth cloth |
| neck | gear | necklace, scarf or shoulder sash |
| back | gear | ย่าม bag, quiver or spare-weapon holder |
| cape | gear | cape |
| top | gear | shirt or body armor |
| arms | gear | arm armor |
| prajiad | gear | ประเจียด arm band (Muay Thai) |
| gloves | gear | gloves or hand wraps worn as armor |
| wrist | gear | wrist bangle |
| bottom | gear | pants |
| belt | gear | waist sash |
| shins | gear | shin guards |
| knees | gear | knee guards |
| ankle | gear | ankle bangle |
| feet | gear | shoes |
| acc_1, acc_2 | gear | other ornaments |
| yant | gear | ยันต์ (boosts magic) |
| amulet | gear | ตะกรุด or amulet (boosts magic, pairs with yant) |
| effect | look | aura |
| weapon | gear (`hands`) | main weapon, socket `hand_r` |
| offhand | gear | shield, เขน, short sword or torch, socket `hand_l` |

Pieces use tier looks `warrior_10` … `warrior_100`. The weapons are `hand_wraps_basic, hand_wraps_reinforced, staff,
sword_single, ngao`. The off-hand items are `shield_round, khen, dagger_short, torch`. A two-handed main weapon (staff,
ngao) removes the off-hand.

### 1.2 Node API
`assets/models/a2/equip/equipment_visuals.gd`, `class_name EquipmentVisuals`, at `Model/EquipmentVisuals` in
`assets/models/a2/warrior.tscn`. Unknown ids return false and change nothing.

| call | meaning |
|---|---|
| `set_piece(slot, look) -> bool` | the look the slot shows; `&""` = nothing. The game already resolves fashion and hidden pieces (1.3), so this is the final look |
| `set_outfit(look) -> bool` | every piece slot shows that tier (shortcut) |
| `set_weapon(id) -> bool` | main hand, `&""` = empty |
| `set_offhand(id) -> bool` | off hand, `&""` = empty |
| `set_dye(slot, channel, color: Color) -> bool` | channel `&"primary"`, `&"secondary"` or `&"accent"`. Each piece is built with these three colour groups; `Color(0,0,0,0)` = the piece's own colour |
| `set_appearance(key, id) -> bool` | key `hair_style, hair_color, skin, eyes, tattoo, sak_yant`; ids below |
| `get_piece(slot)`, `get_weapon()`, `get_offhand()` | read back |
| `list_slots()`, `list_looks()`, `list_weapons()`, `list_offhands()`, `list_appearance(key)` | `Array[StringName]` |
| `signal visuals_changed(slot, id)` | slot is a piece slot, `&"weapon"`, `&"offhand"`, `&"dye"` or `&"appearance"`; fires only on a real change |

Appearance ids, from data/defs/rules/wardrobe_rules.json:
- `hair_style`: hair_topknot, hair_short, hair_long, hair_shaved
- `hair_color`, `skin` and `eyes`: palette ids in that file
- `tattoo`: none, tattoo_arm_band, tattoo_back
- `sak_yant`: none, sak_yant_chest, sak_yant_back, sak_yant_arms

The default look is warrior_10 for every piece, with hand_wraps_basic, an empty off-hand, no dye and the first
appearance option of each key. The budget is unchanged: at most 3k tris for any combination, flat colours, origin at the
feet, -Z forward, named meshes, and the weapons following their sockets through all 8 clips.

### 1.3 What the game resolves before calling the model
- **Fashion layer (transmog):** each slot may show another look than the real gear. Stats always come from the real gear.
- **Hide:** a hidden slot is sent as `set_piece(slot, &"")`, but its stats stay.
- **Dye:** up to three colour channels per slot, from the dye palette in wardrobe_rules.json.
- **Saved outfits:** up to 5 named outfits hold gear, fashion, dye, hidden pieces and appearance, and swap at once.
- **Set bonus:** wearing 2, 4 or 6 real pieces of one tier adds draft stats (rules file). This has no visuals.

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
