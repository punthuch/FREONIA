# แผนพัฒนาเป็น Phase (แทนที่ 05-roadmap)
หลัก: ออฟไลน์ vertical slice ก่อน multiplayer เสมอ แต่ละ phase จบด้วย **Gate** ที่เจ้าของ (Phanthuch) อนุมัติ งานย่อยคือ Work Package (WP) มี ID ถาวร, owner, dependency, acceptance
Owner: `CLAUDE` (หัวหน้าทีม/สเปก/รีวิว), `CODEX` (ตรรกะบริสุทธิ์ + เทสต์), `CURSOR` (Godot editor: ฉาก กล้อง คอนโทรล UI อนิเมชัน), `OWNER` (Phanthuch: ตัดสินใจ, merge, playtest)

## ภาพรวม
| Phase | ชื่อ | เป้าหมายที่เล่นได้ | Gate |
|---|---|---|---|
| P0 | Foundation | repo, โครงโฟลเดอร์, CI รันเทสต์ headless | G0: CI เขียว, ทุก agent อ่าน AGENTS.md แล้วทำ WP ทดลองได้ |
| P1 | Core combat logic | ไม่มีภาพ: ดาเมจคำนวณถูกตามสเปก | G1: เทสต์ core ทั้งหมดผ่าน + sim รายงาน |
| P2 | Combat feel (Arena) | ฉากเทา: ผู้เล่นมวยสู้หุ่นและศัตรู 2 แบบ | G2: OWNER เล่น 10 นาทีแล้ว "รู้สึกดี" (checklist feel) |
| P3 | Vertical slice | นักเดินทาง → ครูนักรบ → มวยและดาบหนึ่งสาย → พื้นที่ต่อสู้หนึ่งแห่ง (ตาม roadmap เดิม) | G3: เล่นจบได้, เซฟ/โหลด, ไม่มีบั๊ก blocker |
| P4 | Offline content | ห้าอาชีพ, ธาตุ/สถานะ, คราฟต์, บอส (เนื้อเรื่องรอกำหนดภายหลัง) | G4: ออฟไลน์ alpha |
| P5 | Online foundation | เซิร์ฟเวอร์ authoritative, 2–8 คนในพื้นที่เดียว | G5: ADR เครือข่าย + เทสต์โหลด |
| P6 | MMO features | เศรษฐกิจ พาหนะ สำนัก โลกเปิด | ตามแผนแยก |

---
## P0 — Foundation
| WP | งาน | Owner | ต้องมีก่อน | Acceptance |
|---|---|---|---|---|
| WP-0.1 | สร้าง repo Godot 4 (ระบุเวอร์ชันใน ADR-001), วางโครงโฟลเดอร์ตาม 13 | CURSOR | — | เปิดใน Godot ได้, โครงตรง 13, `.gitignore` Godot |
| WP-0.2 | ย้าย prototype Phase 1.1 เข้า `core/attributes/` + `tests/core/` ปรับ preload path | CODEX | 0.1 | `godot --headless` รันเทสต์ attributes ผ่าน (รายงาน log จริง) |
| WP-0.3 | Test runner: สคริปต์เดียวรันทุก `tests/**/test_*.gd` คืน exit code ≠0 เมื่อพัง (หรือใช้ GUT — ADR-002) | CODEX | 0.2 | ทำให้เทสต์หนึ่งพังโดยตั้งใจแล้ว runner คืน 1 |
| WP-0.4 | CI (GitHub Actions) ติดตั้ง Godot headless รัน runner + sim | CODEX | 0.3 | PR ทดลองแสดง check เขียว/แดงถูก |
| WP-0.5 | PR template, CODEOWNERS ตามโฟลเดอร์, label `wp:*` | CLAUDE | 0.1 | template มีช่อง WP, เทสต์, ไฟล์ที่แก้, คำถามเปิด |
**G0**: OWNER เห็น CI เขียวบน main และ merge PR แรกจากทั้ง CODEX และ CURSOR ได้

## P1 — Core combat logic (ไม่มีภาพ)
| WP | งาน | Owner | ต้องมีก่อน | Acceptance |
|---|---|---|---|---|
| WP-1.1 | Attributes: ตรวจและเติมเทสต์ครบ acceptance ใน 02 | CODEX | 0.3 | ทุกข้อใน 02 มีเทสต์และผ่าน |
| WP-1.2 | Weapon scaling: `WeaponDef` + ตรวจน้ำหนักรวม = 1 + `attack()` | CODEX | 1.1 | ตารางน้ำหนัก 03 โหลดจาก data, เทสต์ค่าตัวอย่าง |
| WP-1.3 | Damage engine: `CombatResolver.resolve(ctx)->CombatResult` เฉพาะ neutral ก่อน, stub ธาตุ/barrier ค่า default | CODEX | 1.2 | เทสต์ deterministic ทุกขั้น pipeline, กฎปัดเศษตาม ADR-003 |
| WP-1.4 | Resources: HP/STA/MP ปัจจุบัน cost regen death clamp | CODEX | 1.1 | เทสต์ clamp, ตาย, regen ต่อ tick |
| WP-1.5 | Hitbox/Hurtbox: arena เทา 1 ฉาก, หุ่น 1 ตัว, ท่าเดียว ไม่โดนซ้ำในหนึ่ง active window | CURSOR | 1.3 (interface เท่านั้น) | scene test: ตี 1 ครั้งได้ 1 event; physics layers ตาม 13 |
| WP-1.6 | Defense: dodge/guard/parry/armor/barrier ใน resolver | CODEX | 1.3 | เทสต์ mutual exclusion guard/shield/parry |
| WP-1.7 | Sim harness ใน Godot `tests/sim/` เรียก core จริง พิมพ์ตาราง TTK เทียบ `tools/sim` | CODEX | 1.6 | ผลต่างกับ Python ≤ 1 ดาเมจต่อครั้ง |
| WP-1.8 | ADR-003 ปัดเศษ/barrier ordering, ปรับสูตร END ตามผล sim (เสนอ) | CLAUDE | — | OWNER อนุมัติหรือปัด |
**G1**: เทสต์ core ผ่านใน CI, sim report แนบใน PR, OWNER รับทราบข้อเสนอปรับ END

## P2 — Combat feel (Arena demo)
| WP | งาน | Owner | ต้องมีก่อน | Acceptance |
|---|---|---|---|---|
| WP-2.1 | InputMap ตาม 09 + remap พื้นฐาน + input buffer node | CURSOR | G1 | ทุก action ID มีใน project.godot, จอยและคีย์บอร์ดใช้ได้ |
| WP-2.2 | Player controller (CharacterBody3D) เดิน วิ่ง หลบ หันทิศ | CURSOR | 2.1 | 60 fps, dodge i-frame ตรงตาม ActionDef |
| WP-2.3 | Isometric camera: follow, rotate 45°, zoom, lock-on, fade | CURSOR | 2.2 | ตาม 09 |
| WP-2.4 | `ActionStateMachine` (logic): windup/active/recovery/cancel/buffer | CODEX | G1 | เทสต์ timeline ที่ tick 60 Hz |
| WP-2.5 | `ComboResolver` + `ComboDef` data + 4 คอมโบมวยจาก 01 | CODEX | 2.4 | เทสต์ลำดับถูก/ผิด/หมดเวลา |
| WP-2.6 | Skill & mastery logic: `SkillDef`, cost, cooldown, mastery gain | CODEX | 2.4 | เทสต์ `warrior_crocodile_tail` ตามตัวอย่าง 03 |
| WP-2.7 | Strike quality + poise/break | CODEX | 1.6 | เทสต์เลือกคุณภาพสูงสุด, break window |
| WP-2.8 | ผูก ActionStateMachine กับ AnimationTree + hitbox เปิดปิดตาม active (capsule/mannequin) | CURSOR | 2.2, 2.4 | hit-stop, ไม่มีโดนซ้ำ, debug overlay แสดงเฟส |
| WP-2.9 | Enemy AI 2 แบบ (หุ่นฝึก, ทหารหอก): perception, telegraph, attack | CURSOR (node) + CODEX (decision) | 2.8 | ศัตรูสู้วนได้ 5 นาทีไม่ค้าง |
| WP-2.10 | HUD: HP/STA, สล็อต 4 ช่อง (ช่องที่ยังไม่ปลดแสดงล็อก), combo trail, ตัวเลขดาเมจตามคุณภาพ | CURSOR | 2.8 | อ่านจาก event bus เท่านั้น |
| WP-2.11 | Feel checklist + playtest script | CLAUDE | — | เอกสาร checklist ใน `docs/qa/` |
| WP-2.12 | Click-to-move (NavigationAgent3D) + คลิกเป้า + กล้อง RO (RMB หมุน) ตาม 09 | CURSOR | 2.2, 2.3 | คลิกพื้นเดินถึง, WASD ยกเลิกเส้นทาง, คลิกศัตรูเดินเข้าระยะแล้วเริ่มตี |
| WP-2.13 | Auto-attack logic: วนตระกูล A เมื่อเป้าอยู่ในระยะ นับเข้าคอมโบได้, หยุดเมื่อเป้าตาย/ออกระยะ/ผู้เล่นสั่งอื่น | CODEX | 2.4, 2.5 | เทสต์ A,A + D = combo ที่ถูกต้อง |
**G2**: OWNER เล่น arena ตาม checklist feel และให้ผ่าน

## P3 — Vertical slice (30 นาทีแรก, นักรบเท่านั้น)
| WP | งาน | Owner | ต้องมีก่อน |
|---|---|---|---|
| WP-3.1 | Progression: EXP เส้นร่าง, level up → SYS_ATTR | CODEX | G2 |
| WP-3.2 | Class & Teacher + Trial logic (`TrialDef` เช่น parry 3 ครั้ง) | CODEX | 3.1 |
| WP-3.3 | Loadout: สล็อตวิชาปลดตามยศ/บททดสอบ | CODEX | 2.6 |
| WP-3.4 | Quest runner + Dialogue runner (JSON schema ใน 13) | CODEX | G2 |
| WP-3.5 | Dialogue UI, quest tracker, interact prompt | CURSOR | 3.4 |
| WP-3.6 | Inventory/equip ขั้นต่ำ (ผ้าพันมือ 2 ชิ้น, ยา) | CODEX + CURSOR (UI) | 3.1 |
| WP-3.7 | SaveGame v2 รวมทุกระบบ + โหลดอะตอมมิก | CODEX | 3.1–3.6 |
| WP-3.8 | ข้อมูลเควสครูนักรบและบททดสอบ (ไทย) ตาม schema — ไม่ผูกเนื้อเรื่องหลัก | CLAUDE | 3.4 schema |
| WP-3.9 | Greybox ฉาก: ลานฝึกของครู, พื้นที่ต่อสู้หนึ่งแห่ง | CURSOR | 2.x |
| WP-3.10 | Wai khru: effect logic + อนิเมชัน | CODEX + CURSOR | 2.6 |
| WP-3.11 | Settings + localization keys + accessibility ขั้นต่ำ | CURSOR | 2.1 |
| WP-3.12 | Art pass ตามแนวภาพใน 00 (chibi + toon) — art direction ละเอียดรอกำหนด | CURSOR + OWNER (Blender) | G3-ready |
**G3**: สร้างตัวละคร → เรียนกับครูนักรบ → ผ่านบททดสอบ → สู้ในพื้นที่ได้โดยไม่สะดุด เซฟ/โหลดกลางทางได้

## P4 — Offline content (สรุประดับ WP เขียนละเอียดเมื่อถึง)
อีกสี่อาชีพ (ผังวิชาเต็มต้องออกแบบก่อน — WP-4.0 CLAUDE), สหายร่วมทาง NPC + ท่าประสานศาสตร์ + tag แพ้ทาง (14) พร้อม sim ตรวจวงล้อแพ้ทาง, ยันต์วิญญาณ/ชุบศัสตรา (15), ภูมิภาคแรก ทุ่งรวงทอง + ป่าหิมพานต์ (08), ธาตุ/สถานะ/ทรัพยากรอาชีพ, คราฟต์/เก็บของ/ร้านค้า, pet, บอส, audio pass; เนื้อเรื่องหลักใส่เมื่อเจ้าของกำหนด
## P5 — Online foundation
ADR เลือก transport/backend, แยก core เป็น server sim, client prediction, เทสต์ anti-cheat พื้นฐาน ห้ามเริ่มก่อน G4
## P6 — MMO features
ปาร์ตี้ผู้เล่นจริง สังเวียนห้าศาสตร์ ศึกชิงค่าย พาหนะ เศรษฐกิจ ตลาดน้ำ สำนัก งานเทศกาล ต้องมีเอกสารออกแบบแยกและอนุมัติก่อน

## งานที่ขนานกันได้
- P1: CODEX ทำ 1.1→1.4,1.6,1.7 ขณะที่ CURSOR ทำ 0.1, 1.5 และเริ่มต้นแบบกล้อง/ตัวควบคุมจาก stub interface
- P2: CODEX (2.4–2.7) กับ CURSOR (2.1–2.3, 2.10) ขนานได้เต็มที่ เจอกันที่ 2.8 ผ่าน interface ใน 13
- CLAUDE เขียน WP ของ phase ถัดไปล่วงหน้าหนึ่ง phase เสมอ
