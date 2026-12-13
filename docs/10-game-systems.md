# ระบบเกมทั้งหมด (System Catalog) และการจำลองระบบ
สถานะ: แผนรวม v1 ระบบที่มีสเปกแล้วชี้ไปเอกสารเดิม ระบบใหม่เป็นร่างที่ต้องผ่าน gate ของ phase นั้นก่อนสร้าง
Owner: `CODEX` = ตรรกะบริสุทธิ์ + เทสต์, `CURSOR` = ฉาก/โหนด/UI/อนิเมชันใน Godot, `CLAUDE` = สเปก ข้อมูลเนื้อหา รีวิว

## วงจรเกม
- **ระยะสั้น (วินาที):** เคลื่อนที่ → อ่านท่าศัตรู → โจมตี/หลบ/ปัด → คอมโบ → ได้ผลคุณภาพการโดน
- **ระยะกลาง (นาที):** สำรวจ → ต่อสู้ → ได้ EXP วัตถุดิบ ความชำนาญ → กลับไปหาครู → ฝึก/ทำบททดสอบ → ปลดวิชา
- **ระยะยาว (ชั่วโมง):** ทำเควส → ผ่านบททดสอบของครู (ปลดสล็อตวิชา) → เปลี่ยน/ผสมอาชีพ → ไต่ยศวิชา (ศิษย์ใหม่ → ปรมาจารย์)

## แคตตาล็อกระบบ
| System ID | ชื่อ | หน้าที่ | ข้อมูลหลัก | Owner | Phase | สเปก |
|---|---|---|---|---|---|---|
| `SYS_ATTR` | ศักยภาพ | 8 ค่าพื้นฐาน, แต้ม, retrain, modifier | save v1 | CODEX | P1 (มี prototype) | 02 |
| `SYS_DERIVED` | ค่าสถานะคำนวณ | HP/MP/STA/armor/… | สูตรร่าง | CODEX | P1 | 02 |
| `SYS_WEAPON` | อาวุธและ scaling | weapon power + น้ำหนัก attr | `WeaponDef` | CODEX | P1 | 03 |
| `SYS_DAMAGE` | เครื่องคำนวณความเสียหาย | pipeline ดาเมจ | `CombatContext/Result` | CODEX | P1 | 03, 13 |
| `SYS_RESOURCE` | HP/STA/MP ปัจจุบัน | cost, regen, death, clamp | — | CODEX | P1 | 03 |
| `SYS_HITBOX` | Hitbox/Hurtbox | ตรวจการชน ไม่ซ้ำ | Area3D layers | CURSOR | P1 | 13 |
| `SYS_DEFENSE` | ป้องกัน | dodge/guard/parry/armor/barrier | — | CODEX | P1 | 03 |
| `SYS_INPUT` | Input & buffer | action IDs, buffer, remap | InputMap | CURSOR | P2 | 09 |
| `SYS_CAMERA` | กล้อง isometric | follow, rotate, lock-on, fade | — | CURSOR | P2 | 09 |
| `SYS_ACTION` | Action state machine | windup/active/recovery/cancel | `ActionDef` | CODEX (logic) + CURSOR (node) | P2 | 13 |
| `SYS_COMBO` | คอมโบ | จับลำดับตระกูลท่า | `ComboDef` | CODEX | P2 | 01, 09 |
| `SYS_SKILL` | วิชา | ใช้วิชา cost/cooldown/level | `SkillDef` | CODEX | P2 | 03 |
| `SYS_MASTERY` | ความชำนาญ | 0–100 ต่อสาย ได้จากการใช้ | — | CODEX | P2 | 01 |
| `SYS_QUALITY` | คุณภาพการโดน | glancing…perfect | — | CODEX | P2 | 03 |
| `SYS_BREAK` | Poise/Break | ทำลายท่า เปิดช่อง | — | CODEX | P2 | 03 |
| `SYS_AI` | AI ศัตรู | perception, state, ท่า telegraph | `EnemyDef` | CURSOR (BT/FSM nodes) + CODEX (decision logic) | P2 | 13 |
| `SYS_HUD` | HUD | แถบค่า สล็อต คอมโบ ตัวเลขดาเมจ | — | CURSOR | P2 | — |
| `SYS_ANIM` | อนิเมชัน | AnimationTree ผูกกับ ActionDef timing | — | CURSOR | P2 | 13 |
| `SYS_PROGRESSION` | เลเวล/EXP | ตัวละคร 1–100, อาชีพ 1–50 | เส้น EXP ร่าง | CODEX | P3 | 02 |
| `SYS_CLASS` | อาชีพและครู | เปลี่ยนอาชีพ คงความก้าวหน้าเดิม | `ClassDef`, `TeacherDef` | CODEX | P3 | 01 |
| `SYS_LOADOUT` | สล็อตวิชา | จำนวนช่องวิชาจำกัด (ร่าง 4) ปลดตามยศ/บททดสอบ | `LoadoutDef` | CODEX | P3 | 01 |
| `SYS_TRIAL` | บททดสอบ | เงื่อนไขผ่าน (เช่น parry 3 ครั้ง) | `TrialDef` | CODEX | P3 | 01 |
| `SYS_WAIKRU` | ไหว้ครู | บัฟแลกเวลา | `EffectDef` | CODEX + CURSOR (อนิเมชัน) | P3 | 09 |
| `SYS_DIALOGUE` | บทสนทนา | กราฟบทพูด เงื่อนไข ตัวเลือก | `DialogueDef` (JSON) | CURSOR (UI) + CODEX (runner) + CLAUDE (บท) | P3 | 13 |
| `SYS_QUEST` | เควส | ขั้นตอน เงื่อนไข รางวัล ธง | `QuestDef` | CODEX (logic) + CLAUDE (data) | P3 | 13 |
| `SYS_INVENTORY` | กระเป๋า | ช่อง stack | `ItemDef` | CODEX | P3 | 13 |
| `SYS_EQUIP` | สวมใส่ | modifier ไปยัง SYS_ATTR | — | CODEX | P3 | 02 |
| `SYS_SAVE` | เซฟ | รวม save ของทุกระบบ versioned | `SaveGame v2` | CODEX | P3 | 13 |
| `SYS_SETTINGS` | ตั้งค่า | remap, เสียง, ภาพ, accessibility | — | CURSOR | P3 | 09 |
| `SYS_LOC` | ภาษา | tr() keys ไทยเป็นหลัก | CSV/PO | CURSOR + CLAUDE | P3 | — |
| `SYS_TRAIT` | ทรายต์ | ช่องจำกัด ได้จากเควส | `TraitDef` | CODEX | P4 | 01 |
| `SYS_ELEMENT` | ธาตุ/ปฏิกิริยา | matrix + reaction | — | CODEX | P4 | 03 |
| `SYS_EFFECT` | สถานะผิดปกติ | duration/stack/immune | `EffectDef` | CODEX | P4 | 03 |
| `SYS_CLASS_RES` | ทรัพยากรอาชีพ | จิตนักรบ ฯลฯ | — | CODEX | P4 | 03 |
| `SYS_CRAFT` | งานช่าง | สูตร วัตถุดิบ | `RecipeDef` | CODEX | P4 | ใหม่ |
| `SYS_GATHER` | เก็บของ | จุดเก็บ respawn | — | CURSOR + CODEX | P4 | ใหม่ |
| `SYS_SHOP` | ร้านค้า/แลกของในค่าย | เบี้ย (เงินในค่าย) | — | CODEX | P4 | ใหม่ |
| `SYS_PET` | สัตว์คู่ใจ | ผู้ช่วย AI | — | CURSOR + CODEX | P4 | ใหม่ |
| `SYS_PARTY` | ปาร์ตี้ | 5 คน แบ่ง EXP/ของ โบนัสสัจจะห้าศาสตร์ | — | CODEX | P5 (สหาย NPC ใน P4) | 14 |
| `SYS_COMPANION` | สหายร่วมทาง (ออฟไลน์) | NPC อาชีพอื่นร่วมสู้ | `CompanionDef` | CURSOR + CODEX | P4 | 14 |
| `SYS_XART` | ท่าประสานศาสตร์ | ตรวจลำดับการโดนของต่างอาชีพในหน้าต่างเวลา | `CrossArtDef` | CODEX | P4 | 14 |
| `SYS_COUNTER_TAGS` | tag กลไกแพ้ทาง | interrupt, anti_heal, reveal ฯลฯ + ค่าต้านทาน | data | CODEX | P4 | 14 |
| `SYS_SPIRIT_GLYPH` | ยันต์วิญญาณ | แก่นวิญญาณ → หมออาคมลงยันต์ → นายช่างฝัง | `GlyphDef` | CODEX | P4 | 15 |
| `SYS_REFINE` | ชุบศัสตรา | +1…+10 ใช้วัสดุ ไม่ทำของหาย | `RefineTable` | CODEX | P4 | 15 |
| `SYS_WORLD_BOSS` | อสูรเจ้าถิ่น | เกิดตามเวลา ประกาศทั้งแผนที่ | `EnemyDef` | CURSOR + CODEX | P4 (ออฟไลน์) / P5 | 15 |
| `SYS_TRAVEL` | ศาลาท่าน้ำ/สำเภา | เดินทางเร็ว | — | CURSOR | P4 | 08 |
| `SYS_GVG` | ศึกชิงค่าย / สังเวียนห้าศาสตร์ | ทีมสู้ทีม | — | — | P6 | 14 |
| `SYS_MOUNT` | พาหนะ | ขี่ ต่อสู้บนหลัง | — | — | P6 | รออนุมัติ |
| `SYS_ECONOMY` | เศรษฐกิจออนไลน์ | ตลาด เทรด | — | — | P6 | รออนุมัติ |
| `SYS_NET` | เครือข่าย | server authoritative | — | — | P5 | รอ ADR |

## สถาปัตยกรรมการจำลอง (simulation)
- **Sim core แยกจากภาพ:** ทุกระบบใน `res://core/` เป็น `RefCounted` ไม่อ้าง Node/UI รับ input เป็นข้อมูล คืนผลเป็นข้อมูล + event
- **Fixed tick 60 Hz** สำหรับ action timing/cooldown/effect (`_physics_process` ส่ง delta คงที่) เพื่อให้ replay และ server ในอนาคตใช้โค้ดเดียวกัน
- **Deterministic RNG** ฉีดผ่าน `CombatContext.rng` (seed ได้) ไม่มีการสุ่มที่ไม่ผ่านตัวนี้
- **Event log**: ทุกผลการต่อสู้เป็น `CombatEvent` ลงบัส ใช้ทั้ง HUD, เสียง, เควส (เช่น "parry 3 ครั้ง") และ log สำหรับเทสต์
- **Headless balance sim**: `tools/sim/combat_sim.py` (Python ตอนนี้) และภายหลังเป็น `tests/sim/` ใน Godot ที่เรียก core จริง รันใน CI ทุก PR ที่แตะตัวเลข

## ผลจำลองหลังปรับ END (derived v2, อนุมัติ 2026-12-13)
สมมติฐานเพิ่ม (DRAFT): weapon power = 10 + 2×level, mastery = 2×level (สูงสุด 100), เกราะจากชุด = 3×level, หมัดธรรมดา 0.45 วิ ไม่การ์ด
| เลเวล | บิลด์ พลัง / สมดุล / ถึก: HP | ครั้งที่ต้องตี (มิเรอร์) |
|---|---|---|
| 1 | 190 / 190 / 190 | 10 / 10 / 10 |
| 10 | 283 / 237 / 404 | 6 / 6 / 11 |
| 50 | 526 / 435 / 873 | 4 / 4 / 9 |
| 100 | 839 / 631 / 1000 | 6 / 5 / 7 |

ผลของการปรับ: บิลด์ถึกที่เลเวล 50 ถูกบิลด์สมดุลตีตายใน 8 ครั้ง เทียบ 4 ครั้งของบิลด์สมดุลเอง (ทนกว่า 2.0 เท่า จากเดิม 3.25 เท่า) ถึกยังมีเหตุผลให้เลือก แต่ไม่ใช่ทางเดียวที่คุ้ม
ข้อสังเกตที่ยังเปิดอยู่:
1. **ค่าพลังอาวุธกลบค่าพลังกาย**: บิลด์พลังเต็มที่ตีแรงกว่าสมดุลแค่ ~14% ที่เลเวล 50 เพราะ weapon power ที่สมมติไว้ใหญ่กว่าส่วนจาก attribute ต้องตัดสินใจเส้น weapon power ก่อน P3 (WP-1.8)
2. TTK PvE ระดับกลาง ~2 วิ ต่อคู่ที่เท่ากัน เร็วไปสำหรับ PvP แยกค่า PvP ตามที่ 03 กำหนดไว้แล้ว
3. ช่วง lv1 ตี 10 ครั้งเพื่อชนะคู่เท่ากัน เหมาะกับช่วงสอนการต่อสู้
รายละเอียดเต็ม: `docs/qa/sim-report-2026-12-13.md` หรือรัน `python3 tools/sim/combat_sim.py`

## การจำลองการเล่น 30 นาทีแรก
ตัดออกพร้อมเนื้อเรื่อง (2026-12-13) จะเขียนใหม่เมื่อกำหนดเนื้อหาหลักแล้ว ขอบเขต vertical slice ชั่วคราวดู 11 (P3)
