# Decisions and open issues
## Approved
- Five classes, teacher-based switching, Muay foundation, separate mastery, eight named attributes, hybrid growth, weapon scaling concept. Combat architecture approved conceptually; numeric values draft.
- 2026-12-13 Title: The Legend of the Unbound.
- 2026-12-13 Age rating target 13+ (no gore; fire shown by light; captivity focused on hope).
- 2026-12-13 END rebalance (owner: "ปรับให้สมดุลตามที่คุณคิด"): derived stats v2 in 02; armor mainly from equipment. Sim: END build at lv50 survives 2.0x a balanced build (was 3.25x). Still draft numbers.
- 2026-12-13 Team split: Claude lead (specs/review/content), Codex = core logic + tests + CI, Cursor = Godot scenes/controls/camera/UI/animation; one repo, branches per WP, shared contracts in core/contracts (12-team-workflow).

- 2026-12-13 Main story, world names, characters and art direction are removed from the package for now (owner: "เนื้อหาหลักตัดออกก่อน"). Kept: classes and the system overview, plus the dev plan. The story version is archived in project files as game-plan/archive_with_story_2026-12-13.zip and can be restored. Rating 13+ stays as a target.

- 2026-12-13 Owner design "FREONIA — The Five Paths of Mastery" adopted (07-freonia-classes.md): class philosophies, legend roles, obstacle-solving table, supernatural split (Hunter = nature, Sorcerer = arcane control, Sage = mind/life force), Warrior founding legend inspired by นายขนมต้ม, players start after the legend, all five classes equal, legend = origin of hybrid arts.

- 2026-12-13 Owner asks: Ragnarok-style 2.5D camera; systems feel like Ragnarok × Seal (original, no copied IP); five classes support each other and counter each other in team and team-vs-team play. LEAD drafts: 08 world, 14 team play, 15 gameplay blend.

- 2026-12-13 Control scheme (Q-07): hybrid A — click-to-move/click-target auto-attack (Ragnarok feel) + WASD + four combo-family keys (Seal feel). Mapping in 09; gamepad stays action mode.

- 2026-12-13 Mobile control plan approved (09): left joystick or tap-to-move; four big combo buttons; timing ring for perfect strike; swipe gestures; assist mode (one tap = preset combo, slightly less damage, draft ×0.9); separate dodge/parry. PC first; combat inputs must stay ≤ 6 buttons.
- 2026-12-14 Visual asset design: CODEX (owner decision 2026-12-14); scene integration: CURSOR. `/assets/` owner in CODEOWNERS is now @codex. WP-A.1 (placeholder warrior, training dummy, dirt arena) was done by Claude as stand-in while Codex was rate-limited (owner: "เปลี่ยนงานให้คนอื่นทำแทน ไม่ต้องรอ codex").

## Questions for owner (raised by LEAD, not resolved)
| ID | Question | LEAD suggestion |
|---|---|---|
| Q-01 | Is FREONIA the world name, with "The Legend of the Unbound" staying as the game title, or does the game title change? | FREONIA = world, title stays |
| Q-02 | Hun phayon appears for Sorcerer (สร้างหุ่นพยนต์) and Artisan (นายช่างพยนต์ in 01). Who owns it? | Sorcerer animates with spirit; Artisan builds mechanical bodies; full power only via hybrid |
| Q-03 | Herbs: Hunter gathers herbs, Sage uses herbs and potions. Split? | Hunter gathers and makes field remedies; Sage brews potions and heals |
| Q-04 | Firearms: Hunter uses ปืนไฟ, Artisan builds ปืนไฟ/ปืนใหญ่. Split? | Hunter = handheld use mastery; Artisan = crafting + cannons/siege |
| Q-05 | Enchanting: Sorcerer ลงอาคมในอาวุธ vs Artisan ผสานกลไกกับอาคม. Split? | Sorcerer = temporary enchant buffs; Artisan = permanent crafted arcane devices |
| Q-08 | Review LEAD's world draft (08): regions, history, Order of the Black Chain as antagonist faction, player era 300 years after the legend | — |
| Q-09 | Review team play (14): counter pentagon, soft counters 60–65%, party size 5, five-class bonus | — |
| Q-06 | Founding legend hero: named นายขนมต้ม in lore, or a legendary title only ("The Unbound") with Khanom Tom as inspiration? | Earlier owner choice was to keep the name; confirm it still applies to the lore layer |

## Prototype conventions (unchanged)
Allocated values are deltas; allocation cost excludes training/master bonuses; permanent cap applies to combined permanent sources; modifiers replace by source ID. Level budget 695 and cost 250 verified arithmetically. Matrix direction in 03 is authoritative.

## Verified
- 2026-12-13 prototype/tests/test_attributes.gd ran on Godot 4.4.1 headless (Linux): "Attribute tests passed", exit 0. prototype/tests/test_derived.gd (v2 formulas) passes. Contract stubs (prototype/core/contracts) parse and tests/test_contracts.gd passes. Note: the test uses bare assert(); WP-0.3 replaces it with a runner that fails CI properly. The existing Codex repository has still not been inspected.

## Proposed by LEAD — awaiting owner (draft until approved)
| ID | Proposal | Source |
|---|---|---|
| P-07 | Godot 4.4.x stable pinned, Forward+ renderer for the game (prototype used gl_compatibility) | ADR-001 |
| P-08 | GitHub private repo + GitHub Actions CI as the shared workspace for Codex and Cursor | 12 |
| P-09 | ~~Controls per 09 (4 attack families on LMB/RMB/Q/E; Space dodge; Shift guard/parry)~~ **Superseded** by owner choice: hybrid click-to-move + Q/E/R/F (docs/09, Q-07) | 09 |

## Open
Story, world and art direction (deferred). Training caps/reward authorization, respec costs, exact class loadout rules, attribute modifier caps, resource changes when maxima change (provisional: keep ratio), damage rounding (provisional: round once at end, ADR-003), elemental reaction stacking, PvP coefficients, creature ecology, full class trees for Hunter/Sorcerer/Sage/Artisan (WP-4.0), EXP curve, weapon power per level (sim assumed 10+2×level), weapon power curve (see Q-10), networking and platform release order. Do not treat bundled code as production-ready.

Q-10 (open, P3): Mirror TTK cannot isolate weapon power. Level 100 PWR dealt 163 per hit against 839 HP versus 152 against 631 HP for balanced. Compare all builds against one fixed HP and armor target before changing the curve.

Q-11 (closed, LEAD 2026-12-14, WP-3.10): Attacker buffs are never applied after barrier. Contract: `CombatContext.attacker_damage_mult: float = 1.0` is multiplied with the other multipliers before ADR-003 rounding and before barrier; a non-finite or negative value makes the context invalid. Wai khru uses it through `WaiKhru.apply_to(ctx)`.

Q-12 (open, P4, WP-4.E): docs/03's arrow "earth→water→fire→wind→earth" is implemented as "is strong against the next one": earth beats water, water beats fire, fire beats wind, wind beats earth. Same element (not neutral) gives 0.85. Neutral on either side gives 1. Elements in neither the cycle nor the same mutual pair (e.g. fire against divine) give 1. Owner to confirm the direction; it is data (combat_rules.elements.cycle) and can be reversed without code changes.

Q-13 (open, P4, WP-4.R): Reaction rules as implemented (draft):
- **Aura:** a target keeps one aura, the last non-neutral element that landed on it, for 6 s. A hit of the same element refreshes it.
- **Order:** a reaction is an unordered pair, so fire-then-wind = wind-then-fire.
- **Ownership:** the attacker of the triggering hit owns the reaction. The aura's applier gets nothing.
- **Cooldown:** 2 s per target. While it runs, a matching hit does not react and its element replaces the aura.
- **Multi-element hits:** a hit triggers at most one reaction. Its components are applied in order.
- **Bonus damage:** bonus_pct × the triggering hit's final damage (already mitigated), applied by the scene.
- **Reaction effects:** their bonus and status numbers are placeholders, because docs/03 names the reactions but not their effects. Owner to confirm or replace.

Q-14 (open, P4, WP-4.S): Status rules as implemented (draft):
- **Stacking:** only bleed (up to 5) and poison (up to 10) stack. Modifiers do not scale with stacks.
- **Immunity after expiry:** stun gives 2 s of immunity after it ends naturally.
- **PvP diminishing returns:** they run per group (slow, stun, fear, seal, root) in a 15 s window: ×1, ×0.5, ×0.25, then immune.
- **PvE:** there are no diminishing returns.
- **Fear:** sets no_act and feared. The scene moves the actor away.
- **DoT:** DoT amounts are flat numbers. Who applies them, and whether armor applies, is left to the scene. Proposed: DoT ignores armor and barrier-first is TBD.
- **Placeholders:** Thai labels (เผาไหม้, เลือดออก, พิษ, เชื่องช้า, เสียหลัก, มึนงง, หวาดกลัว, คำสาป, ผนึก, ตรึง, เกราะแตก, อ่อนแรง) and all numbers are placeholders for owner review.

Q-15 (open, WP-4.0): Class tree proposal for Hunter, Sorcerer, Sage and Artisan is in docs/proposals/4.0-class-trees.md (PROPOSAL, not binding). Owner to answer the questions in its section 7 before any data or code.
