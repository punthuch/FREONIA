# assets/

Visual asset design: CODEX (owner decision 2026-12-14); scene integration: CURSOR (see docs/12).
Only original work goes here: no assets from other games, no downloads without a licence that allows it.

## Conventions (all assets)
- **Scale:** 1 Godot unit = 1 metre.
- **Up / forward:** +Y up, characters face **-Z** (Godot forward), so `look_at()` works without extra rotation.
- **Pivot:** characters and props at the centre of the feet/base on the ground (y = 0); floors at the centre of the walk surface (top face at y = 0).
- **Style:** chibi, low-poly, flat colour with toon shading (`DIFFUSE_TOON`, `SPECULAR_TOON`), read from the isometric-like camera (pitch ~50°, FOV ~30°, docs/15).
- **Formats:** `.tscn` for use in scenes (self-contained, no external files) and `.glb` of the same model for Blender and the later art pass (WP-3.12).

## Placeholders (WP-A.1) — `models/placeholders/`
Built entirely from Godot primitive meshes by `models/placeholders/build_placeholders.gd`. Edit that script, then rebuild:

```
godot --headless --path . --script res://assets/models/placeholders/build_placeholders.gd
```

| Asset | Files | Size (m) | Pivot | Collision | Notes |
|---|---|---|---|---|---|
| Warrior | `placeholder_warrior.tscn/.glb` | 1.74 tall, 0.88 wide (incl. arm cloth tails), 0.74 deep | feet centre, y = 0 | none (visual only) | Head ~0.72 m, so ~2.4 heads tall. Muay shorts with waistband and side stripes, ผ้าประเจียด (red + gold) on both upper arms, white hand and ankle wraps, hands in guard. Same height as the grey-box player capsule (r 0.35, h 1.8); torso fits inside it. |
| Training dummy | `placeholder_training_dummy.tscn/.glb` | 1.74 tall, 1.04 wide (arm beam), 0.8 deep | base centre, y = 0 | none (visual only) | Straw body tied with rope on a wooden post and cross foot; straw head with red cloth band. Same height as the grey-box dummy capsule (r 0.4, h 1.8). |
| Arena: dirt yard | `placeholder_arena_dirt_yard.tscn/.glb` | 12 x 12 floor (12.6 with rim), posts 1.74 tall with caps | floor centre, walk surface y = 0 | Floor + 4 corner posts: `StaticBody3D`, layer 1 `world`, mask 0 | Packed dirt, wooden post on each corner with red/gold cloth wrap, 3 rope lines per side at 0.5 / 0.9 / 1.3 m (visual only, no collision). |

Placeholders carry no animation or skeleton. Node names (`Head`, `ArmL`, `ArmR`, `LegL`, `LegR`, `Torso`, `Hips`) are grouped so CURSOR can tween parts for a quick punch/hit read before real rigs exist.

## Main palette
| Key | Hex | Used for |
|---|---|---|
| skin | `#e0a878` | warrior skin |
| hair | `#2b1d16` | hair |
| shorts_blue | `#2f5fb3` | Muay shorts |
| shorts_trim | `#f2e6c8` | waistband, stripes |
| prajiad_red | `#c0392b` | ผ้าประเจียด |
| prajiad_gold | `#e8b84a` | ผ้าประเจียด trim, post wrap trim |
| wrap_white | `#efe9dc` | hand and ankle wraps |
| straw | `#d9b45a` | dummy straw |
| straw_dark | `#a8843a` | dummy skirt |
| wood | `#8a5a35` | posts, dummy beam |
| wood_dark | `#5c3a22` | dummy foot, post caps |
| rope | `#c9a66b` | ropes and ties |
| dirt | `#b07a4f` | arena floor |
| dirt_dark | `#8c5d3a` | arena rim |
| cloth_red | `#b8322a` | post cloth, dummy head band |
| eye | `#1a1a1a` | eyes |

Checked by `tests/assets/test_placeholder_assets.gd` (loads, self-contained, primitive meshes only, size and pivot).
