# Assessment: 2D layered paper-doll characters in the 2.5D 3D scene (LEAD, 2026-12-14)

Status: **assessment only.** Nothing changes until the owner confirms the art style. The owner rejected the low-poly look;
those models stay as system test stand-ins. Reference: "Freonia 2D Warrior System Infographic.png".

## What the reference asks for
Chibi anime characters drawn in 2D, split into layered pieces (hair, head, top, arms, belt, bottom, legs, cape, effect),
moved by bones (Skeleton2D) with skinned cloth. Animations: idle, walk, run, attack, skill, kick, hit. Gear changes per
piece across ten tiers.

## How it fits the game we have
- **The world stays 3D:** the isometric camera, click-to-move, navmesh, hitboxes and the combat core do not change.
  Only the character's look is swapped.
- **Rendering:** each character draws its Skeleton2D paper doll into a small SubViewport, and a Sprite3D billboard in the
  3D world shows that texture at the actor's feet.
  - The existing `ActorVisual` node (game/visual) is the only place that would change. It already drives animation
    from action phases and is renderer-agnostic.
- **Wardrobe:** the WP-A.2c API is ids only, so a 2D `EquipmentVisuals` can implement it:
  - `set_piece` swaps a piece texture;
  - `set_dye` sets a channel colour through a palette-mask shader (the R, G and B masks become primary, secondary and accent);
  - `set_appearance` swaps the hair, skin, eyes and tattoo layers.
  - Inventory, set bonuses, saved outfits and the picker need no change.

## Cost and risks
- **Views.** A 2D doll faces one way. The isometric camera needs at least 2 drawn views (front three-quarter and back
  three-quarter), mirrored to cover 4 diagonals. A side view costs one more set.
  - Every piece is drawn once per view and per tier: about 23 gear slots × 10 tiers × 2 views, roughly 460 piece
    drawings, plus weapons, off-hands, hair and tattoos.
  - The art load is the main cost, more than the code.
  - Mitigation: draw tiers 10, 40, 70 and 100 first, then recolour them with dye for the tiers in between.
- **Camera.** The camera rotates (Q/E and drag), so the billboard must pick the right view from the camera angle. This is
  a small piece of code, but turning will snap between views.
- **Lighting and depth.** Sprites don't receive 3D light the same way, so they need an unshaded or toon material and a
  drop shadow decal. Draw order with other sprites uses the depth of the billboard.
- **Performance.** One SubViewport per character is fine for an offline arena and a few dozen actors. A crowded MMO map
  would need a baked atlas per outfit. This is a P5 concern.
- **Pipeline.** The source art could come from a 2D tool (Spine or Godot's own Skeleton2D), split into piece PNGs on a
  shared pivot grid. One rig per body type is shared by every outfit.

## Recommendation
1. The owner confirms the art style on **one** test: the warrior, tiers 10 and 100, two views, idle and walk only.
2. If it passes, write a renderer WP. It would add a 2D `EquipmentVisuals` behind the same API, keep the 3D stand-in for
   tests, and switch `ActorVisual` per character.
3. Keep building rules, items and UI now (WP-A.2c). They don't depend on the art choice.

Questions for the owner:
- How many views (2 or 3)?
- Is Spine allowed (paid), or should we use only Godot's Skeleton2D?
- Who draws the pieces?
