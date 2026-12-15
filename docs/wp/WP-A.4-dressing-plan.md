# Character dressing plan (consolidated, 2026-12-15)

Owner's ask: "plan the new character dressing system: what we can realistically do, done as well as possible". This plan replaces the scattered notes in WP-A.2d and WP-A.3 and the C-11 addendum. Where they differ, this plan wins once the owner approves it.

## 0. Concept fit
The owner's concept: a Ragnarok-style dressing system, Seven Knights-style spectacular attacks, and Thai martial arts and Thai art as the content.
- **Ragnarok-style system:**
  - layered paper doll
  - every piece dyeable
  - a fashion look can be worn over the gear
  - tiered gear with set bonuses
  - the character's look visibly grows from a bare loincloth start to tier-100 gold
- **Spectacular attacks:** gear is designed to look good inside big skill animations.
  - Capes, sashes and loose cloth get secondary motion: they trail and snap on strikes, built on the C-03 key poses and smear.
  - Weapon trails take the weapon's dye colour.
  - Tier 70–100 pieces get gold lai Thai edges that catch a glow during skills.
  - Weapons are sized so their silhouette reads in a fast swing.
- **Thai martial arts:**
  - weapons from krabi krabong and muay boran (sword pairs, ngao, staff, spear, mai sok)
  - outfits from boxers, ancient foot soldiers, hunters and village life
- **Thai art:**
  - motifs: kanok flame, prachamyam flower, lai kranok
  - patterned pha khao ma and sabai
  - a traditional palette: deep red, indigo, gold, jade, saffron
  - sak yant designs on bare skin, original designs only
  - Effects reuse the same motifs: gold kanok sparks and flame-shaped trails.

## 1. Principles
- **Everything must read at game scale.** If a piece can't be seen on the 2.5D paper doll at normal zoom, we don't make it.
- **Quality before quantity.** Every art brief starts with one sample piece that the owner reviews. Codex draws the full batch only after that sample is approved.
- **Colour is free.** Colours come from dye masks, so one drawing gives many looks without extra art.
- **One rig.** Every piece uses the existing warrior bones, sizes and pivots. We draw 5 facings and mirror the other 3.
- **Motif guide first.** C-11 adds `docs/art/thai-motif-guide.md`, a one-page sheet of our own motif drawings and the palette that every art brief follows.
- **Original art with a Thai flavour.** Nothing is copied from other games, and there are no real royal or institutional names or insignia.

## 2. What the player can change
| Layer | Options (round one) | Colour |
|---|---|---|
| Body | one body + loincloth base layer (the start look) | skin 8 tones |
| Head shape | 4 | skin |
| Eyes | 6 (they swap for expressions: hurt, shout, calm) | eye 8 colours |
| Mouth | 6 (same expression swaps) | – |
| Hair | 9 styles (default undercut + 8) | hair 12 colours |
| Gear: hands, offhand, head (hat), top, bottom, cape, feet | see §3 | 2 dye channels per piece |

Wardrobe features that already exist and stay:
- A fashion look can be shown in place of the worn gear, with the gear's stats kept.
- Any piece can be hidden.
- Each piece takes two dye channels.
- Five saved outfits.

**Cut to protect quality:** face items, necklaces, back items, arm pieces, prajiad, gloves, wrists, belts, shins, knees, ankles, rings and other accessories, yant and amulet slots, and cosmetic aura effects.

## 3. Content, round one
| Group | Pieces | Notes |
|---|---|---|
| Starter | plain shirt, plain trousers, sandals | in the bag at new game; the character starts bare with a loincloth |
| Warrior tiers 10–100 | 10 sets × 4 (hat, top, bottom, cape) | top, bottom and cape exist; the 10 hats are new |
| Themed sets, batch A | 4 sets × 4 + 4 footwear | farmer, old-style boxer, ancient foot soldier, forest hunter |
| Themed sets, batch B | 4 sets × 4 | market trader, pi phat musician, herbal healer, Songkran (after batch A is approved) |
| Weapons | 12 (sword, knife, staff, ngao, spear, mai sok × 2 grades) | 6 already have data with no art |
| Off-hand | 6 (3 shields, torch, left-hand sword, oil lamp) | |
| Hair | 8 new styles | 4 with batch A, 4 with batch B |

**Totals:** 18 four-piece sets, 5 footwear, 18 weapons and off-hand items, 9 hair styles, 4 head shapes, 6 eyes and 6 mouths.

**Round two** comes only if round one looks good: 8 more sets, Hunter weapons, and a skill-effect pass where each weapon type gets its own big skill effect with Thai motifs (separate brief).

## 4. Screens
- **Character screen (C key):** four tabs.
  - *Character:* name, level and stats, where you allocate and confirm points.
  - *Bag:* the inventory.
  - *Equipment:* 7 slots placed around the character.
  - *Wardrobe:* looks, dye, appearance and outfits.
  - A preview in the centre rotates through 8 facings and plays idle, walk and attack.
  - *Try-on* shows an item on the character, with green and red stat changes, before you equip it.
- **Bag:** stacks, sorting, filters, a "new" marker and discard.
  - Icons are generated from the real paper-doll pieces.
  - You can drag an item to equip it, or right-click to try it on.
  - The capacity number lives in data.
- **New game:** you pick a name (2–16 characters, with a banned-word list) and set up your appearance (head, eyes, mouth, hair and the three colours). The start preset is the bare loincloth look.

## 5. Build order (Codex briefs)
1. **C-11 Slots and start:**
   - 7 slots and the slimmed data
   - save migration
   - 2/3/4 set bonus
   - loincloth base layer and the 3 starter items
   - hats for the 10 tiers, sample first
   - Thai motif guide sheet
   - secondary motion for capes and sashes
2. **C-17 Modular head and colours:** the layers, palettes and expressions, sample first.
3. **Built alongside C-17:**
   - C-12 Character screen
   - C-13 Bag
   - C-16 Weapons and off-hand, sample first
4. **C-15A Themed sets, batch A:** 4 sets, 4 footwear and 4 hair styles, then owner review.
5. **C-15B:** the remaining 4 sets and 4 hair styles.
6. **C-14 Naming and new-game appearance screen:** after C-12 and C-17.

## 6. Changes for the owner to approve
- **Feet slot returns.** It holds footwear such as sandals and shoes. You asked for sandals, and feet read well on the doll. Warrior sets stay at 4 pieces, and footwear doesn't count toward set bonuses for now.
- **Themed sets are split into two batches of 4.** Batch B waits for your review of batch A.
- **Sample-first gate.** Every art brief shows you one sample piece before the full batch.
- **All counts and palettes are drafts.** You can change any of them.
