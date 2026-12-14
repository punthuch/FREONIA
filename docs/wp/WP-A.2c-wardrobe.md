# WP-A.2c: Full warrior wardrobe (slots, off-hand, fashion, dye, appearance, saved outfits, set bonus)

The owner approved every extension on 2026-12-14 ("จัดไปให้สุดยอดไปเลย"), on top of the owner's slot list from the same day.
References: "Freonia Warrior Armor Progression Guide.png" (project root) and "Freonia 2D Warrior System Infographic.png".
Every number and option id is a draft. Local only: nobody pushes, opens a PR or publishes.

## 1. Base and branches
- **A.2b (approved, playtest):** codex/check-a2b efe87ca (picker e02184e + visuals e90c4aa) plus the leak fix,
  `claude/WP-A.2b-playtest` **035c72a**. It has 9 visual slots: hair, head, top, arms, belt, bottom, legs, cape and effect.
- **A.2c base for Codex:** `claude/WP-A.2c-wardrobe`, the commit that adds this file (reported in the thread).
  Codex works on `codex/WP-A.2c-wardrobe-visuals` from it. Claude keeps adding core and UI commits on
  `claude/WP-A.2c-wardrobe`, and the two meet in a local test merge like codex/check-a2b.
- **Old to new slot ids:**

  | old | new |
  |---|---|
  | head | head_1 |
  | legs | shins |
  | hair, top, arms, belt, bottom, cape, effect | unchanged |

  - Saves: `Inventory.migrate_save` renames the slot keys and the items `warrior_<lv>_head` → `_head_1` and `_legs` → `_shins`.
  - Models: until the v2 models land, `PlayerEquipment.visual_slot` shows head_1 as v1 `head` and shins as v1 `legs`.
    It skips any slot a model does not list.
- **Naming:** the inventory slot `hands` stays the main weapon. Gloves and hand wraps worn as armor use the slot `gloves`.

## 2. Codex: assets and visuals API v2 (assets/, data/defs/visual/)
Owner approved the full wardrobe on 2026-12-14 ("จัดไปให้สุดยอดไปเลย"). Every number and option id is a draft.

### 2.1 Slots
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
| weapon | gear (`hands`) | main weapon (right hand) |
| offhand | gear | shield, เขน, short sword or torch (left hand) |

Pieces use tier looks `warrior_10` … `warrior_100`. The weapons are `hand_wraps_basic, hand_wraps_reinforced, staff,
sword_single, ngao`. The off-hand items are `shield_round, khen, dagger_short, torch`. A two-handed main weapon (staff,
ngao) removes the off-hand.

### 2.2 Node API
**Renderer-agnostic (owner, 2026-12-14).** The low-poly models are system test stand-ins only; their look is not approved and
must not be extended. The owner is weighing 2D layered paper-doll art (Skeleton2D → SubViewport → Sprite3D in the 2.5D
scene) and will decide on the art style first. The API below is ids only: pieces, looks, weapons, named dye channels and
appearance ids. Any renderer, 3D or 2D, implements it as a node named `EquipmentVisuals` on the character's visual root.
Unknown ids return false and change nothing. The current 3D test model (`assets/models/a2/equip/equipment_visuals.gd`)
only needs to keep working for system tests. Do not build new 3D art for it.

| call | meaning |
|---|---|
| `set_piece(slot, look) -> bool` | the look the slot shows; `&""` = nothing. The game already resolves fashion and hidden pieces (2.3), so this is the final look |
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
appearance option of each key. Each renderer follows the 8 animation states (idle, walk, run, windup, active, recovery,
dodge, hit) with the weapon in hand. Art budgets wait for the owner's style decision.

### 2.3 What the game resolves before calling the model
- **Fashion layer (transmog):** each slot may show another look than the real gear. Stats always come from the real gear.
- **Hide:** a hidden slot is sent as `set_piece(slot, &"")`, but its stats stay.
- **Dye:** up to three colour channels per slot, from the dye palette in wardrobe_rules.json.
- **Saved outfits:** up to 5 named outfits hold gear, fashion, dye, hidden pieces and appearance, and swap at once.
- **Set bonus:** wearing 2, 4 or 6 real pieces of one tier adds draft stats (rules file). This has no visuals.

## 3. Claude: core, data and picker (on claude/WP-A.2c-wardrobe)
- **Inventory slots:** `hands` (main weapon), `offhand`, and every gear slot in 2.1.
- **Two-handed rule:** items with `"two_handed": true` (staff, ngao) put the off-hand back in the bag when equipped. While one
  is held, an off-hand cannot be equipped.
- **Set bonus** (`data/defs/rules/set_bonus_rules.json`): the count of real gear pieces per tier look, at thresholds 2, 4
  and 6, adds an attribute modifier `equip:set_bonus` (draft values).
- **Wardrobe** (core RefCounted, saved next to the inventory):
  - fashion look per slot;
  - hidden slots;
  - dye per slot and channel (palette ids);
  - appearance;
  - up to 5 saved outfits (gear item ids, fashion, dye, hidden, appearance) that apply at once, equipping what is in the bag.
- **Picker tabs:** Gear (per-slot rows, a whole-set row, main hand and off-hand), Looks (fashion, hide and dye per slot),
  Appearance, and Saved outfits.
- **Tests** cover each rule, the failure cases, save round trips and the v1 migration.
