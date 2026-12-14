# Source of Truth — Thai Fantasy MMORPG
Title: **The Legend of the Unbound** (ผู้ไร้พันธนาการ). Status: design baseline, not a finished game.
## Approved concepts
- Original Thai fantasy world, inspired by the appeal of Ragnarok Online and Seal Online, without copying their IP, assets, formulas or UI.
- Five core classes: Warrior (นักรบ), Hunter (พราน), Sorcerer (หมออาคม), Sage (นักพรต), Artisan (นายช่าง). Everyone begins as Adventurer (นักเดินทาง).
- Learn from teachers, practice, pass trials and request class changes. Preserve previously earned class progress, attributes and mastery. One active class; limited skill loadout.
- Muay Thai is a foundational warrior discipline; weapon and mounted mastery are separate. Cross-class learning and hybrid/secret arts are supported.
- Eight core attributes, no primary Luck stat. Growth through allocation, training and teachers. Weapon-specific scaling, skill-based combat and derived stats separate from core attributes.
- Combat concepts approved in principle: hit detection, strike quality, active defense, damage types, elemental interaction, break/poise and class resources. Exact numerical implementation remains draft.
- Team: Claude is team lead (specs, reviews, content); Codex implements pure logic with tests; Cursor implements Godot scenes, controls, camera, UI and animation. See 12-team-workflow.md.
- World: **FREONIA**. The five classes follow 07-freonia-classes.md (owner design 2026-12-13): each class overcomes obstacles differently, all five are equal in importance and potential. The Warrior who became "The Unbound" (inspired by นายขนมต้ม) is FREONIA's founding legend; players begin in a later era and make their own legend. The founder's path of learning from four masters is the in-world origin of the hybrid/cross-class system.
## Product direction
Characters are 2D layered paper-doll sprites (separate parts for body, clothing and gear, so outfits mix freely) on 3D 2.5D isometric scenes; the owner rejected the low-poly 3D look (decision 2026-12-14, docs/17 D-4). Isometric 2.5D camera, expressive cute/funny/elegant/handsome character design. Thai-inspired clothing, towns, temples, forests and mythology. PC first is a proposed development default; mobile later. Solo developer with AI assistance. Build a small playable offline vertical slice before multiplayer. No unrelated real-world institutional branding.
- Thai identity in every dimension (clothing, map and regions, buildings, food, festivals, music), blending past and present as "contemporary Thai inside the fantasy world": one world and one era, no literal modern objects or brands (owner 2026-12-14, docs/17 §3).
- Long-term vision, map after Thailand's regions and the Showcase milestone M1: docs/17.
## Authority
This file governs concepts; other documents expand them. Draft numbers may be used for prototypes only. Do not treat illustrative examples as final balance or historical claims. See decision log for unresolved issues.
