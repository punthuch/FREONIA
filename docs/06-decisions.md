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

Q-12 (closed, owner 2026-12-14, WP-4.E): The owner approved the direction below as implemented. docs/03's arrow "earth→water→fire→wind→earth" is implemented as "is strong against the next one": earth beats water, water beats fire, fire beats wind, wind beats earth. Same element (not neutral) gives 0.85. Neutral on either side gives 1. Elements in neither the cycle nor the same mutual pair (e.g. fire against divine) give 1. It is data (combat_rules.elements.cycle) and can still be reversed without code changes.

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

Q-15 (partly closed, owner 2026-12-14, WP-4.0): The owner approved the class tree proposal in docs/proposals/4.0-class-trees.md. Section 7 answers:
- **1 (approved):** three mastery branches per class, ranks open tiers T1–T6, and the 4-slot loadout that mirrors warrior_loadout.
- **2 (approved):** the Q-02 to Q-05 split as written (hun phayon: Artisan builds, Sorcerer animates; Hunter field remedies, Sage potions; Artisan owns cannons; Sorcerer temporary enchants, Artisan permanent devices).
- **3 to 5 (DRAFT defaults, 2026-12-14):** the owner said to continue without answering, so LEAD applied its recommended defaults (WP-4.3). All three stay open for the owner to change; see Q-19.
  - **3, secret arts (one per class, tier 6, unlocked only by a teacher-quest flag):** Hunter ศรนาคา (bow), Sorcerer อาคมอัคคี (elements; name from docs/03), Sage โอสถคืนชีพ (healing), Artisan หุ่นพยนต์พิทักษ์ (siege, mechanisms mastery; the shared hybrid capstone with the Sorcerer).
  - **4, names:** LEAD drafted Thai names for every node for the owner to review (Q-19).
  - **5, firearms and cannons:** two separate masteries. The Hunter's `firearm` is handheld use; the Artisan's `siege_arts` covers cannons (matches Q-04). One shared track would tie two classes' balance together.

Q-16 (open, P4, WP-4.1): Class resources for Hunter, Sorcerer, Sage and Artisan (draft numbers, data/defs/class_resources/). The Warrior's จิตนักรบ stays in Codex's FightingSpirit (WP-4.C).
- **สัญชาตญาณพราน (`instinct`):** +2 per hit, +6 per critical, weak-point or perfect hit, +4 on a poise break. It drains 8 per second after 6 s without combat.
- **พลังมนตรา (`mystic`):** +1 per hit, +4 if the hit has a non-neutral element, +15 when you own a triggered reaction. It drains 5 per second after 8 s.
- **พลังปราณ (`essence`):** meditation. It refills 10 per second while standing still after 1 s, and being hit restarts that delay. +5 per parry. It does not drain.
- **พลังกลไก (`mechanical`):** refills 3 per second at all times, +1 per hit, +5 on a poise break.
- Owner to confirm the identity of each resource; skill costs in these resources come with the skill trees.

Q-17 (open, P4, WP-4.2): Skill trees for Hunter, Sorcerer, Sage and Artisan are data (data/defs/skill_trees/) using the accepted proposal's working English IDs. Draft choices for the owner:
- **No skill points.** A node unlocks when rank, class level, its mastery level and its prerequisite nodes are met, the same way the shipped Warrior skills work.
- **Tier requirements:** tier t needs rank index t-1 (T1 ศิษย์ใหม่ to T6 ปรมาจารย์), class level 1/5/15/30/50/70 and mastery 0/10/25/45/65/85.
- **Prerequisites:** each node needs the highest earlier node of the same mastery in its branch.
- **Specialization:** a branch at tier 4 or higher is deep enough for a docs/01 title; which title it grants is not decided.
- **Since WP-4.3:** Thai names (drafts, Q-19) and one tier-6 secret art per class (Q-15.3). Hybrid nodes and skill@1 numbers are still left out.

Q-18 (open, P4, WP-4.B): Boss rules as implemented (draft), with no boss content yet:
- **Phases** are HP thresholds that only move forward. A big hit that crosses two thresholds jumps straight to the deeper phase.
- **Transition:** each phase change holds the boss for transition_sec. It does not attack and is poise immune; the scene plays the change.
- **Enrage** starts after a timer that counts engaged time only and pauses during transitions. It adds damage and shortens telegraphs.
- **Leash:** the boss resets to phase 1 with its timers cleared. The scene restores HP.
- **อสูรเจ้าถิ่น** respawns at a seeded random whole second between min and max after a kill, with a map-wide announcement key. Offline only; the server owns it in P5.
- **First boss (DRAFT default, 2026-12-14, WP-4.3):** **ควายป่าคลั่งโซ่** (`boss_chained_buffalo`), a wild buffalo of ทุ่งรวงทอง (`region_rice_plain`, levels 1–15) driven mad by chain rust. It uses only docs/08 facts (wild buffalo live there; chain rust maddens creatures in the player era). Level 15, three phases (100/60/30% HP: horn gore and charge; adds a stomp; charge, stomp and a rusted-chain lash), +15%/+30% damage, enrage after 5 min, world respawn every 30–45 min. It uses the `muay` weapon row for impact damage until creature natural weapons get their own rows. The owner can swap the creature or region; every number is a placeholder.

Q-19 (open, P4, WP-4.3): Draft Thai skill names written by LEAD (data/content/localization/strings.csv, keys SKILL_<NODE_ID>), for owner review. They are plain descriptive Thai; trait hooks reuse the docs/01 trait names, and secret arts reuse the docs/01 and docs/03 names. No new lore, people or places.
- **Hunter:** ศรเล็งนิ่ง, อ่านรอยหาจุดตาย, ศรทะลวงแถว, ศรถอยกระโจน, ปืนไฟนัดหนัก, จังหวะอัดดินปืน, กระสุนทลายเกราะ, ควันพรางหนี, นัดปลิดชีพ, บ่วงพราน, สั่งสหายจู่โจม, ตามรอยพราน, กับดักพิษ, พรางไพร, สหายคุ้มภัย, สหายสำแดงฤทธิ์, ยาป่าพราน.
- **Sorcerer:** อาคมธาตุ, ธาตุติดตรึง, ลานธาตุ, ปลุกธาตุปะทุ, พายุธาตุ, ยันต์ถ่วงบาท, ยันต์ลงศัสตรา, ยันต์ผนึก, ยันต์กันภัย, วงยันต์คู่, เรียกภูตน้อย, คุณไสย, ภูตสิงวัตถุ, มนตร์สะกดขวัญ, ปลุกหุ่นพยนต์.
- **Sage:** ปราณเยียวยา, ปราณหล่อเลี้ยง, ปรุงโอสถ, ปราณเยียวยาหมู่, ชำระอาถรรพ์, เกราะจิต, นั่งสมาธิ, สลายมนตร์, รัศมีจิตสงบ, เกราะจิตหมู่, กายตบะ, ไม้เท้าลูกประคำ, ชำระกายตน, ฝ่ามือปราณ.
- **Artisan:** ซ่อมกลางสนาม, ฝีมือประณีต, เสริมคมศัสตรา, งานช่างชั้นครู, ตั้งป้อมกล, กับดักลาน, ตั้งปืนใหญ่, ลูกปืนใหญ่ทลายเกราะ, โครงหุ่นพยนต์, แปรธาตุวัสดุ, ขวดแสงวาบ, กระสุนเคลือบธาตุ, กลอาคม.
- The teacher quests that set the secret-art flags (`secret_art_naga_arrow`, `secret_art_fire_incantation`, `secret_art_revival_elixir`, `secret_art_guardian_phayon`) are not written yet.
