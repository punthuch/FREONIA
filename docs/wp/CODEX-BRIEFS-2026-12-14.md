# ใบงาน Codex รอบ 2026-12-14 (พร้อมวาง)
ผู้เขียน: LEAD (Claude) · อ้างอิง: docs/18 (ทิศที่เจ้าของยืนยัน), 00, 03, 09, 13, 17
วิธีใช้: คัดลอกทีละใบ (C-07 ทำคู่ขนานได้ตั้งแต่หลัง C-00) (ตั้งแต่ `=== เริ่มใบงาน` ถึง `=== จบใบงาน`) ไปวางให้ Codex ทำตามลำดับ **C-00 ต้องทำก่อน** ที่เหลือทำต่อกันได้ตามลำดับเลข

กติการ่วมทุกใบ (Codex อ่านทุกครั้ง):
- repo: `C:\game\khanom-tom` (remote `punthuch/freonia`) Godot 4.4.x, typed GDScript
- 1 ใบงาน = 1 branch `codex/<WP-ID>-<slug>` แตกจาก branch ที่ใบงานระบุ เปิด PR ไป `main` **ห้าม merge เอง ห้าม force-push branch คนอื่น**
- ตัวเลขทุกตัวอยู่ใน `data/defs/` ห้าม hard-code; ข้อความผู้เล่นใช้ localization key (TH/EN)
- ตรรกะคำนวณอยู่ใน `core/` (RefCounted, deterministic, มีเทสต์) ฉาก/โหนดใน `game/ scenes/ ui/` เรียก core เท่านั้น
- ห้ามลอก Seven Knights / Ragnarok / Seal: ตัวละคร ท่า ชื่อ ภาพ เสียง UI ใช้ได้แค่ "ความรู้สึก"
- รันเทสต์จริงแล้วแปะคำสั่ง + ผลใน PR: `godot --headless --path . --script tests/run_all.gd` ถ้ารันไม่ได้ให้บอกตรง ๆ
- ทุกงานที่มีภาพ แนบภาพนิ่งหรือ GIF ใน PR (art gate: เจ้าของต้องเห็นก่อน)
- จบงานด้วยรายงานมาตรฐาน docs/12: branch, commit, `git diff --stat`, เทสต์, สิ่งที่ยังไม่ได้ทำ, คำถาม

---
=== เริ่มใบงาน C-00 เก็บงานในเครื่องขึ้น GitHub ===
เป้าหมาย: งานในเครื่องทั้งหมดต้องอยู่บน GitHub ก่อนเริ่มงานใหม่ เพื่อไม่ให้หายและให้ LEAD รีวิวได้
ทำ:
1. `git fetch origin` แล้วแสดงรายการ branch ในเครื่องที่ยังไม่มีบน origin หรือมี commit ที่ origin ไม่มี (`git branch -vv`, `git log origin/main..<branch>`)
2. push ทุก branch เหล่านี้ขึ้น origin ด้วยชื่อเดิม (อย่างน้อย: claude/WP-V.1-game-flow, claude/WP-A.4-admin-sandbox, codex/WP-A.4-art, codex/WP-A.2s-r1, codex/WP-A.2s-r2, claude/WP-A.2s-review, claude/WP-A.2c-wardrobe และ branch WP-A.2*/WP-4.*/WP-V.* อื่นที่มี commit ใหม่)
3. เปิด **draft PR** หนึ่งอันสำหรับสาย M1 คือ `claude/WP-V.1-game-flow` → `main` (รวม paper-doll, ชุด, ห้องแอดมิน, flow M1, บอส, ทุ่งนา) ชื่อ "M1 line (local work, for review)" ใน body ใส่รายการ WP ที่รวมอยู่
4. ไฟล์รูปที่ไม่ได้ track ในรากโปรเจกต์ (`Freonia-Warrior-*.png`, `Freonia 2D Warrior*.png`, `ดาวน์โหลด.svg`) ย้ายไป `docs/assets/concept/` บน branch ใหม่ `codex/C-00-concept-art` แล้วเปิด PR แยก
5. ห้ามลบ branch ห้าม rebase ห้าม merge
6. สลับโฟลเดอร์หลักกลับไป `main` ล่าสุด (`git switch main && git pull`) หลัง push ครบ ถ้ามีไฟล์แก้ค้างที่เป็นแค่ line ending ให้รายงาน ห้ามทิ้งไฟล์ที่มีเนื้อหาเปลี่ยน
รับงานเมื่อ: LEAD เห็นทุก branch บน GitHub และ draft PR สาย M1 เปิดแล้ว
=== จบใบงาน C-00 ===

---
=== เริ่มใบงาน C-01 วิชา 1–4 ท่าไม้ตาย T และจิตนักรบ เล่นได้จริง ===
เป้าหมาย: กดปุ่ม 1–4 แล้วนักรบใช้วิชาในสล็อตได้จริง กด T ใช้ท่าไม้ตายอาชีพเมื่อจิตนักรบเต็ม
แตกจาก: `claude/WP-V.1-game-flow` (หลัง C-00)
อ่าน: docs/03 (ตัวอย่าง `warrior_crocodile_tail`, resource rules), docs/09 (skill_1..4, class_burst), docs/13, data/defs/skills/*, data/defs/loadout/warrior_loadout.json, core/skills/skill_executor.gd, core/loadout/loadout.gd
ทำ:
1. CORE: `FightingSpirit` (จิตนักรบ) เป็น class resource แบบเดียวกับ data/defs/class_resources/* ไฟล์ `data/defs/class_resources/warrior_spirit.json` (ร่าง: +3 ต่อ hit, +8 ต่อ perfect/critical, +10 เมื่อ perfect parry, ลด 5/วิ หลังไม่สู้ 6 วิ, เต็ม 100) พร้อมเทสต์
2. CORE: ท่าไม้ตายนักรบ `warrior_burst_unbound` (ชื่อไทยร่าง "ทลายพันธนาการ" ให้เจ้าของยืนยัน) ใน data/defs/skills/ ใช้จิตนักรบ 100, ตัวคูณร่าง 5.0, impact, area radius 3, poise 60
3. SCENE: ต่อ `skill_1..4` → SkillExecutor ใช้วิชาตาม loadout (สล็อตที่ล็อกกดไม่ได้) เช็ก cooldown/STA/MP ผ่าน core; ต่อ `class_burst` → ท่าไม้ตายเมื่อเกจเต็ม ทุก hit ผ่าน CombatResolver เดิมและออก CombatEvent ลง CombatBus
4. HUD: สล็อตวิชาแสดง cooldown หมุน + เกจจิตนักรบ + ไฟกระพริบเมื่อเต็ม
5. แต่ละวิชาส่งสัญญาณ `skill_started(actor_id, skill_id, phase)` ลง CombatBus (ไว้ให้ C-02 ใส่ภาพ) ถ้าต้องเพิ่ม signal ให้ทำเป็น PR `contract:` แยกและขอ LEAD อนุมัติ
ห้าม: คำนวณดาเมจในฉาก, ใส่ภาพอลังการ (เป็นงาน C-02)
เทสต์: ใช้วิชาสำเร็จ/ไม่พอ STA/ติด cooldown/สล็อตล็อก, เกจเต็มแล้วใช้ T ได้ครั้งเดียวและเกจกลับ 0, deterministic ด้วย seed
รับงานเมื่อ: ในลานฝึก กด 1–4 เห็นดาเมจของแต่ละวิชาต่างกันตาม data, ตีจนเกจเต็มแล้วกด T ได้ (แนบ GIF)
=== จบใบงาน C-01 ===

---
=== เริ่มใบงาน C-02 ระบบภาพและเสียงท่าโจมตีอลังการ (SkillFx + Audio) ===
เป้าหมาย: ท่าโจมตี วิชา และท่าไม้ตายดูอลังการในความรู้สึกแนว Seven Knights โดยทั้งหมดขับด้วย data และสร้างของเราเอง
แตกจาก: branch ของ C-01
อ่าน: docs/18 §2, §4 (I-1, I-3), data/defs/feel/juice.json (WP-V.11), game/feel/juice.gd
ทำ:
1. Schema ใหม่ `skill_fx@1` ใน `data/defs/skill_fx/<skill_id>.json` แบ่งเป็น phase ตาม ActionDef (windup/active/recovery) แต่ละ phase มีรายการ cue:
   `camera_zoom` (ระยะ, เวลา), `camera_shake`, `time_scale` (slow-mo สั้น ≤ 0.3 วิจริง), `screen_flash` (สี, alpha), `trail` (รอยฟัน/รอยหมัด สี, ความกว้าง, อายุ), `burst` (อนุภาค ประกาย ฝุ่น คลื่นกระแทกวงแหวนบนพื้น), `afterimage` (เงาซ้อนของ paper-doll), `name_banner` (key ชื่อท่า), `exclaim` (คำอุทานไทย เช่น ฮึบ! เอาวะ!), `cut_in` (เฉพาะท่าไม้ตาย)
2. `game/feel/skill_fx_player.gd` ฟัง `skill_started`/CombatEvent แล้วเล่น cue ตามเวลา ใช้ GPUParticles3D, Sprite3D flipbook, shader แบบง่าย ทั้งหมดเป็น placeholder ที่ Codex สร้างเอง
3. **ท่าไม้ตาย cut-in (I-1)**: ม่านลายกนกทองกวาดผ่านจอ → ภาพครึ่งตัวของนักรบ (ใช้ paper-doll ขยาย ไม่ต้องวาดใหม่) → ชื่อท่าภาษาไทยตัวใหญ่ → กลับเข้าเกม รวม ≤ 1.5 วิ เกมหยุดระหว่าง cut-in เฉพาะออฟไลน์
4. คำอุทานไทย (I-3): ตัวอักษรไทยหนาลอยตอน critical/perfect/poise break สุ่มจากรายการใน data ผ่าน seed
5. ใส่ fx ให้: หมัด เตะ เข่า ศอก (เบา), คอมโบ 4 ท่า (กลาง), วิชา 5 ท่าใน data/defs/skills (หนัก), ท่าไม้ตาย (สูงสุด) ให้ระดับความอลังการไล่กันชัด
6. ตั้งค่า accessibility: ลดแฟลช, ปิด slow-mo, ปิด cut-in (ข้ามได้) ใน settings
7. **เสียง (เจ้าของสั่ง 2026-12-14)**:
   - Audio Bus ใน `default_bus_layout.tres`: `Master` → `Music`, `SFX`, `Voice` พร้อมแถบเลื่อนเสียงแต่ละ bus ในหน้าตั้งค่า (เซฟลง settings)
   - เสียงโดนใช้ `AudioStreamPlayer3D` ที่ตำแหน่งจุดโดน (ไกลแล้วเบาลง), เสียง UI/cut-in ใช้ `AudioStreamPlayer` ธรรมดา
   - ชุดแรก: หมัดโดน, ดาบโดน, ลมวืด (whoosh) ตอนเริ่มท่า, กระแทกหนัก (impact) ตอน critical/perfect/poise break, ฉิ่งตอน perfect parry; ผูกกับ event เดียวกับ hit-stop (juice.json + skill_fx cue ใหม่ `sfx`) เลือกเสียงตามคุณภาพการโดน และสุ่ม pitch เล็กน้อยผ่าน seed
   - ที่มาเสียงต้องเป็น **CC0 เท่านั้น** (Kenney, Freesound ที่ติด CC0) หรือไฟล์ที่เจ้าของให้มา ถ้ายังไม่มีไฟล์ให้ใส่ placeholder (เงียบหรือเสียงสังเคราะห์สั้นที่สร้างเอง) โดยเกมต้องไม่พังเมื่อไฟล์หาย
   - ไฟล์ `assets/audio/AUDIO_MANIFEST.md` ระบุทุกเสียง: id, path, ใช้ที่ไหน, ที่มา (URL), ผู้สร้าง, license; เทสต์ตรวจว่าทุกไฟล์ใน `assets/audio/` มีแถวใน manifest และ license เป็น CC0 หรือ owner
ห้าม: ใช้ asset/ภาพ/เสียงจากเกมอื่น, เปลี่ยนผลดาเมจหรือเวลา hitbox (ภาพต้องตามเวลา ActionDef ไม่ใช่กลับกัน)
เทสต์: โหลด skill_fx ทุกไฟล์ตาม schema, bus Music/SFX/Voice มีครบและแถบเลื่อนเปลี่ยนเสียงจริง, manifest ครบ, cue เรียงเวลาถูก, ปิดตั้งค่าแล้ว cue ที่เกี่ยวข้องไม่เล่น, fps ≥ 60 ในลานฝึกระหว่างท่าไม้ตาย (วัดและแปะตัวเลข)
รับงานเมื่อ: วิดีโอสั้น (มีเสียง) ของท่าธรรมดา คอมโบ วิชา และท่าไม้ตาย อย่างละ 1 ส่งให้เจ้าของผ่าน art gate
=== จบใบงาน C-02 ===

---
=== เริ่มใบงาน C-03 ท่าทางนักรบ 2D รอบใหม่ (art gate) ===
เป้าหมาย: นักรบ 2D ที่เจ้าของยังไม่อนุมัติ ต้องดูดีขึ้นก่อนทำตัวละครอื่น และท่าโจมตีต้องมีน้ำหนักพอรับ fx ใน C-02
แตกจาก: `codex/WP-A.4-art` (หลัง C-00)
อ่าน: docs/18 §2, data/defs/visual/paperdoll_*.json, game/visual/paperdoll/*, ภาพใน `docs/assets/concept/` (จาก C-00)
ทำ:
1. **ก่อนแก้อะไร** ทำ review sheet หนึ่งภาพ: นักรบท่ายืน เดิน วิ่ง หมัด เตะ ใน 4 มุม (ใต้ ใต้-ตะวันออก ตะวันออก เหนือ) ขนาดจริงในเกมที่ซูมกลาง + เทียบกับภาพ concept ของเจ้าของ แล้วเขียน 5 จุดที่ห่างจาก concept มากที่สุด
2. เสนอ 2 แนวให้เจ้าของเลือกในภาพเดียว: (ก) paper-doll กระดูกเดิมแต่เพิ่ม key pose ของท่าโจมตีและ smear frame (ข) ท่าโจมตีเป็นเฟรมวาด (flipbook) ทับเฉพาะตอนโจมตี ส่วนเดิน/วิ่งยังใช้ paper-doll เพื่อเปลี่ยนชุดได้ — LEAD แนะนำ (ข) ถ้าเปลี่ยนชุดยังเห็นผลบนเฟรมวาดได้ ถ้าทำไม่ได้ให้ (ก)
3. **หยุดรอเจ้าของเลือก** แล้วค่อยทำ: ท่าโจมตี 4 ตระกูล + 4 คอมโบ + ท่าไม้ตาย ให้มีจังหวะ เตรียมท่า (anticipation) → ปล่อย → ค้างท่า (follow-through) ชัด
4. สัดส่วนตัวละครแบบ chibi น่ารัก-เท่ (หัวประมาณ 1/3 ของตัว) ตาม 00
ห้าม: ทำตัวละครอื่นก่อนนักรบผ่าน, ลอกท่าหรือหน้าตาตัวละครจากเกมอื่น
รับงานเมื่อ: เจ้าของตอบผ่าน review sheet และ GIF ท่าโจมตีครบชุด
=== จบใบงาน C-03 ===

---
=== เริ่มใบงาน C-04 วงจรโต: EXP เลเวล แต้มค่าสถานะ ความชำนาญ และเซฟ ===
เป้าหมาย: ตีศัตรูแล้วตัวละครโตจริง และเล่นต่อหลังปิดเกมได้
แตกจาก: `claude/WP-V.1-game-flow` (หลัง C-00 ทำคู่กับ C-01 ได้ แต่คนละ branch)
อ่าน: docs/02, data/defs/rules/exp_rules.json, progression_rules.json, core/progression/*, core/mastery/mastery_track.gd, core/save/save_game.gd, core/attributes/*
ทำ:
1. ศัตรูตาย (หรือบอสถูกปลดโซ่) → ให้ EXP ตาม EnemyDef ผ่าน CharacterProgression; ใช้ท่า → MasteryTrack ของสายนั้น
2. เลเวลอัป: เอฟเฟกต์เล็ก + เสียง + ข้อความ, แต้มเข้า CharacterAttributes ตามตาราง 02 (lv2–20 ได้ 5 ฯลฯ)
3. หน้าต่างศักยภาพ (ปุ่ม `skills` หรือ `menu`) จัดสรรแต้ม 8 ค่า แสดงค่าคำนวณ (HP MP STA armor ฯลฯ) ก่อน-หลังกดยืนยัน, retrain คืนแต้ม
4. เซฟ: SaveGame v2 เซฟอัตโนมัติที่ checkpoint ของ M1 flow + เซฟ/โหลดจากเมนู; โหลดไม่ผ่านต้องไม่เปลี่ยนสถานะ (atomic ตาม 02)
5. ปุ่ม cheat ในห้องแอดมิน: ให้ EXP, ตั้งเลเวล (dev profile เท่านั้น)
เทสต์: ตีหุ่น/ศัตรูตายได้ EXP ตามตาราง, เลเวล 20 = 95 แต้ม, cap 100, เซฟ-โหลดคืนค่าครบ, ไฟล์เซฟเสียไม่ทำให้เกมพัง
รับงานเมื่อ: เล่น M1 ถึงทุ่งนา ปิดเกม เปิดใหม่ เลเวลและแต้มยังอยู่ (แนบ GIF/ภาพ)
=== จบใบงาน C-04 ===

---
=== เริ่มใบงาน C-05 ไหว้ครูเล่นได้ ===
เป้าหมาย: กด V ค้าง 3 วิ นักรบรำไหว้ครูได้บัฟ ตาม docs/09
แตกจาก: branch ของ C-02 (ใช้ระบบ fx)
ทำ: ต่อ `wai_khru` → core/effects/wai_khru.gd; ท่ารำ (ท่าพนมมือ-ย่อ-รำ 3 จังหวะ) บน paper-doll; ออร่าทองรอบตัว + ไอคอนบัฟ "ขวัญ" "สมาธิ" บน HUD; โดนตีระหว่างรำ = ยกเลิกไม่ได้บัฟ; คูลดาวน์ตาม data; รองรับตั้งค่า toggle แทน hold
เทสต์: ครบ 3 วิได้บัฟ 60 วิ, โดนตีแล้วยกเลิก, คูลดาวน์, toggle
รับงานเมื่อ: GIF รำไหว้ครูจนได้บัฟ และโดนขัดจังหวะ
=== จบใบงาน C-05 ===

---
=== เริ่มใบงาน C-06 เปลี่ยนชุดในเกมจริง ===
เป้าหมาย: ระบบชุดที่มีในห้องแอดมินต้องใช้ได้ในการเล่นจริง
แตกจาก: `claude/WP-V.1-game-flow` (หลัง C-00)
ทำ:
1. ปุ่ม `inventory` (I) เปิดหน้าต่างชุดเดียวกับ picker ในห้องแอดมิน (แท็บ อุปกรณ์ / รูปลักษณ์ / ย้อมสี / ชุดที่บันทึก 5 ชุด) ในทุกฉากของ M1
2. แยกค่าสถานะกับรูปลักษณ์ตาม docs/17 §6: เปลี่ยนช่องรูปลักษณ์ไม่เปลี่ยนค่าสถานะ (เทสต์)
3. ได้ชุดจากของดรอป/เควสใน M1 อย่างน้อย 3 ชิ้น (ผ้าพันมือ ผ้าขาวม้าคาดเอว กางเกงมวย) และเห็นบนตัวทันที
4. ชุดที่ใส่อยู่เซฟลง SaveGame (ประสานกับ C-04)
5. ตรวจว่ารายการ 237 ไอเท็มใน data/defs/items ไม่มีชื่อ/ลายที่ลอกเกมอื่นหรือของจริงที่ห้ามใช้ (docs/17 §4 ข้อห้าม) รายงานรายการที่สงสัย
รับงานเมื่อ: GIF เปลี่ยนชุดในทุ่งนาแล้วเดิน/ตีต่อ ชุดถูกต้องทุกมุมมอง
=== จบใบงาน C-06 ===

=== เริ่มใบงาน C-07 ท่อแปลงโมเดล Meshy เป็น sprite 8 ทิศ (นำร่องนักรบ) ===
เป้าหมาย: เจ้าของสร้างโมเดล ใส่กระดูก และทำอนิเมชันบนเว็บ Meshy (แผน Standard ไม่มี API) แล้ววางไฟล์ GLB ลงโฟลเดอร์ Codex ทำเครื่องมือใน Godot ที่แปลงทุก GLB เป็น sprite sheet 8 ทิศ ใช้กับระบบตัวละคร 2D บน Sprite3D ที่มีอยู่ได้
แตกจาก: `main` ล่าสุด (หลัง C-00) branch `codex/C-07-meshy-sprite-bake`
อ่าน: docs/18 §2, docs/09 (กล้อง pitch 50°, FOV 30°), data/defs/camera/iso.json, game/visual/paperdoll/* (ดูว่าระบบ 2D ปัจจุบันรับภาพแบบไหน)
ทำ:
1. โฟลเดอร์ขาเข้า `assets/meshy_in/<character_id>/*.glb` (เจ้าของวางเอง ไม่ต้องดาวน์โหลดอะไร) และขาออก `assets/sprites/<character_id>/`
2. ข้อมูลตั้งค่า `data/defs/visual/sprite_bake.json`: มุมกล้องแบบ Ragnarok (pitch ตาม iso.json, orthographic หรือ perspective FOV แคบ ให้ทดสอบทั้งสองแล้วเลือกแบบที่ดูเข้ากับฉาก), 8 ทิศ (ทุก 45°), ขนาดเฟรม, fps ต่อท่า, จุดหมุน (pivot ที่เท้า), ความหนาและสีเส้นขอบ, แสงหลักคงที่ทุกตัว
3. เครื่องมือ headless `tools/bake/bake_sprites.gd` (รันได้ด้วย `godot --headless --path . --script tools/bake/bake_sprites.gd -- --character=warrior`): โหลด GLB, หาคลิปอนิเมชัน แล้วจับคู่ชื่อกับท่ามาตรฐาน `idle walk run attack hit death` (ตารางจับคู่ชื่อคลิปอยู่ใน data เพราะชื่อจาก Meshy อาจไม่ตรง), เรนเดอร์ทุกท่า × 8 ทิศ ด้วย SubViewport พื้นหลังโปร่งใส
4. ความสม่ำเสมอ: ปรับขนาดโมเดลให้สูงเท่ากันตามค่าใน data, pivot ที่เท้าตรงกันทุกเฟรม (ห้ามตัวเลื่อนไปมาระหว่างเฟรม), เส้นขอบเท่ากันทุกตัว (shader outline หรือ inverted hull)
5. ผลลัพธ์: sprite sheet PNG ต่อท่าต่อทิศ + ไฟล์ข้อมูล (เฟรม ขนาด pivot fps loop) ในรูปแบบที่ Sprite3D/AnimatedSprite3D ใช้ได้ทันที และตัวโหลดเล็ก ๆ ที่ใช้ทิศเดียวกับระบบหันทิศของ paper-doll เดิม
6. **contact sheet สำหรับเจ้าของ**: ภาพเดียวต่อท่า แสดง 8 ทิศ × เฟรมหลัก บนพื้นหลังฉากทุ่งนา ที่ขนาดจริงในเกมซูมกลาง + ภาพเทียบกับนักรบ paper-doll ปัจจุบันข้างกัน
7. รายงานเรื่อง **เปลี่ยนชุด**: sprite ที่อบจากโมเดลเดียวเปลี่ยนชุดไม่ได้โดยตรง ให้เสนอทางเลือกพร้อมตัวอย่าง เช่น (ก) อบชุดเป็นชั้นแยก (ตัว, เสื้อ, กางเกง, อาวุธ) ด้วยกล้องเดียวกันแล้วซ้อนกัน (ข) อบทั้งตัวต่อชุดสำเร็จ (ค) ใช้ sprite จาก Meshy กับศัตรู/NPC และใช้ paper-doll กับผู้เล่น พร้อมข้อดีข้อเสียและขนาดไฟล์โดยประมาณ
8. บันทึกที่มาใน `assets/meshy_in/MESHY_MANIFEST.md`: ไฟล์, วันที่สร้าง, ผู้สร้าง (เจ้าของ), แผน Meshy ที่ใช้, เงื่อนไขสิทธิ์ตามหน้า license ของ Meshy ณ วันนั้น
ห้าม: แก้โค้ด gameplay/combat/core, แทนที่นักรบ paper-doll ในเกม (นี่เป็นงานนำร่อง), ใช้โมเดลที่ไม่ได้มาจากเจ้าของ
เทสต์: เครื่องมือรันซ้ำได้ผลเหมือนเดิม (deterministic), ทุกเฟรมมี pivot ตรงกัน (ตรวจพิกเซลเท้า), ครบ 6 ท่า × 8 ทิศ, GLB เสียหรือไม่มีคลิปต้องรายงานชัดแต่ไม่หยุดทั้งชุด
รับงานเมื่อ: contact sheet ของนักรบครบ 6 ท่า ส่งให้เจ้าของดู พร้อมรายงานข้อ 7
=== จบใบงาน C-07 ===

=== ใบงาน C-11: ตู้เสื้อผ้าแบบย่อ (เจ้าของสั่ง 2026-12-15) ===
เป้าหมาย: เหลือเฉพาะช่องที่มองเห็นชัดบน paper-doll คือ อาวุธ (hands), offhand, หมวก (head), เสื้อ (top), กางเกง (bottom), ผ้าคลุม (cape) และทรงผม (hair) ตัดช่องที่ยุ่งยากอื่นทั้งหมด
แตกจาก: `codex/C-03-warrior-motion` (ยอดของ stack ที่มี C-06 แล้ว) branch `codex/C-11-wardrobe-slim`
อ่าน: docs/wp/WP-A.2d-wardrobe-slim.md (spec หลัก), docs/wp/WP-A.2c-wardrobe.md, data/defs/rules/wardrobe_rules.json, set_bonus_rules.json, game/equipment/player_equipment.gd, ui/menus/equipment_panel.gd, game/visual/paperdoll/paperdoll_2d.gd
ทำ:
1. `wardrobe_rules.json`: รายการช่องเหลือ hands, offhand, head, top, bottom, cape + cosmetic hair (ลบ effect)
2. ไอเท็มนักรบ: แต่ละ tier เหลือ 4 ไฟล์ `warrior_<n>_{head,top,bottom,cape}.json` ลบไฟล์ช่องอื่นและ string ITEM_* ที่ไม่ใช้แล้ว (TH/EN) ค่าพลังและ armor แบ่งตาม WP-A.2d (เขียนสคริปต์ `tools/data/slim_wardrobe.py` ทำครั้งเดียว แล้ว commit ทั้งสคริปต์และผล)
3. `set_bonus_rules.json` เกณฑ์ใหม่ 2/3/4 ชิ้นตาม WP-A.2d
4. paper-doll: เพิ่มชิ้น `head` (หมวก) วาดตาม look ของ tier ทั้ง 4 มุมมองที่มี ต้องไม่บังหน้า และต้องไม่ทับทรงผมจนแปลก (ซ่อนผมส่วนบนเมื่อสวมหมวก) ออกแบบเอง ห้ามลอกเกมอื่น กลิ่นอายไทย (ผ้าโพก งอบ มงคล หมวกทหารโบราณ)
5. หน้าจออุปกรณ์: เหลือ 6 ช่อง + ผม จัดวางรอบตัวละครให้อ่านง่าย ไม่มีช่องว่าง
6. เซฟเก่า: ย้าย head_1 → head (สำรอง head_2, mongkhon) ช่องที่ตัดถอดทิ้งเงียบ ๆ ไอเท็มที่ลบแล้วหายจากกระเป๋าตอนโหลด ไม่ error
ห้าม: แก้ combat/core สูตรค่าพลัง, แก้ของรางวัล C-06 (อยู่ในช่องที่เหลือแล้ว), เปลี่ยนชื่อไอเท็มโดยไม่ผ่านเจ้าของ
เทสต์: test_inventory นับจำนวนไอเท็มใหม่, ช่องที่ตัดสวมไม่ได้, โบนัสเซ็ต 2/3/4, โหลดเซฟเก่าที่มีทุกช่องเดิมแล้วผ่าน, paper-doll มีชิ้น head ทุก tier, ชุดเทสต์ทั้งหมดผ่าน
รับงานเมื่อ: ภาพ review sheet นักรบใส่หมวกทุก tier (หน้า/ข้าง/หลัง) + ภาพหน้าจออุปกรณ์ใหม่ ส่งให้เจ้าของดู
=== จบใบงาน C-11 ===

=== C-11 addendum: starting character and feet slot (owner 2026-12-15) ===
Owner: the starting character is a bare body wearing only a loincloth (as in the owner's image), and gets three starter items: one plain shirt, one pair of plain trousers and sandals.
1. Add the slot `feet` back (footwear: sandals, shoes). Slot list: hands, offhand, head, top, bottom, cape, feet + hair. Footwear is drawn on the foot_l/foot_r bones in all 5 facings with masks.
2. Warrior sets stay 4 pieces (head, top, bottom, cape); feet is not counted in set bonuses for now. warrior_<n>_feet items are still deleted (they have no art).
3. Starting look: bare body + loincloth base layer, as in the owner's image. The loincloth is part of the body, not an item, and shows whenever no bottom is worn.
4. Three starter items, original art in all 5 facings with masks, draft stats from data:
   - `starter_shirt_plain` (top): plain cotton shirt, armor 1
   - `starter_trousers_plain` (bottom): plain cotton trousers, armor 1
   - `sandals_plain` (feet): simple sandals, armor 0, SPD+1
   They go in the bag on a new game, not worn. The dev profile may keep its full test bag.
5. Old saves: an old `feet` entry for a deleted warrior item is dropped like any cut item.
Tests: new game = bare + loincloth with the 3 items in the bag; each of the 3 can be worn and shows on the doll; feet is not in the set bonus.
=== End C-11 addendum ===

=== ใบงาน C-12: หน้าจัดการตัวละคร (เจ้าของสั่ง 2026-12-15) ===
เป้าหมาย: หน้าต่างเดียวสำหรับจัดการตัวละคร เปิดด้วย C (I เปิดแท็บกระเป๋า, K เปิดแท็บค่าสถานะ) แทน EquipmentPanel/AttributePanel ที่แยกกันอยู่
แตกจาก: `codex/C-11-wardrobe-slim` branch `codex/C-12-character-screen`
อ่าน: docs/wp/WP-A.3-character-screen.md, WP-A.2d, ui/menus/equipment_panel.gd, ui/menus/attribute_panel.gd, ui/theme/thai_theme.gd
ทำ:
1. `ui/menus/character_screen.gd` 4 แท็บ: ตัวละคร (ชื่อ เลเวล อาชีพ ค่าสถานะ + แจกแต้ม/ยืนยัน/ล้าง ใช้ logic ของ AttributePanel), กระเป๋า (C-13 เสียบทีหลัง ตอนนี้วางพื้นที่ไว้), อุปกรณ์ (6 ช่องวางรอบตัวละคร + โบนัสเซ็ต), ตู้เสื้อผ้า (look ย้อมสี รูปลักษณ์ ชุดบันทึก 5 ชุด)
2. ตัวอย่างตัวละครกลางจอ: paper-doll ผ่าน SubViewport หมุนได้ 8 ทิศ (ลากเมาส์/ปุ่ม), ปุ่มเล่นท่า idle/walk/โจมตี เพื่อดูชุดตอนขยับ
3. **ลองใส่**: ชี้หรือเลือกไอเท็มแล้วตัวอย่างเปลี่ยนทันทีโดยยังไม่สวมจริง, แสดงค่าที่จะเปลี่ยน (+เขียว / -แดง) เทียบชิ้นที่ใส่อยู่, ปุ่ม "สวม" และ "ยกเลิก"
4. ทุกกฎผ่าน PlayerEquipment / PlayerGrowth เดิม หน้าจอไม่มีกฎของตัวเอง, ข้อความทุกตัวผ่าน localization TH/EN
5. เปิดหน้าจอแล้วเกมหยุดการต่อสู้ (หรือห้ามเปิดระหว่างต่อสู้ เลือกแบบที่ปลอดภัยกว่า แล้วเขียนเหตุผล)
ห้าม: แก้สูตรค่าพลัง, ลบ API เดิมของ EquipmentPanel/AttributePanel ที่เทสต์ใช้ (ห่อแทน)
เทสต์: เปิด/ปิดทุกแท็บ, ลองใส่ไม่เปลี่ยนของที่ใส่จริง, สวมแล้วค่าเปลี่ยนถูก, แจกแต้มผ่านหน้าจอใหม่, ชุดเทสต์ทั้งหมดผ่าน
รับงานเมื่อ: วิดีโอสั้นเปิดหน้าจอ ลองใส่ 3 ชุด หมุนตัวละคร แจกแต้ม + ภาพหน้าจอทุกแท็บ (TH)
=== จบใบงาน C-12 ===

=== ใบงาน C-13: กระเป๋า ===
แตกจาก: `codex/C-11-wardrobe-slim` branch `codex/C-13-bag` (ทำคู่กับ C-12 แล้ว rebase ตามเมื่อ C-12 รวม)
ทำ:
1. core: กระเป๋าแบบช่อง (ค่าเริ่ม 40 ช่อง อยู่ใน data), ซ้อนของที่ stack ได้, เรียง (ประเภท/ช่อง/tier/ใหม่สุด), กรองตามช่องอุปกรณ์, เครื่องหมาย "ใหม่", ทิ้งของ (ยืนยันก่อน, ของรางวัลเควสต์ทิ้งไม่ได้)
2. ไอคอนอัตโนมัติ: เครื่องมือ `tools/art/bake_item_icons.gd` เรนเดอร์ไอคอน 64×64 จากชิ้น paper-doll จริงของทุกไอเท็ม (ไม่ต้องวาดไอคอนแยก) เก็บใน `assets/icons/items/`
3. tooltip: ชื่อ ช่อง ค่าพลัง armor เซ็ตที่สังกัด และเทียบกับชิ้นที่ใส่อยู่
4. ลากจากกระเป๋าไปช่องอุปกรณ์ / ดับเบิลคลิกเพื่อสวม, คลิกขวาเพื่อลองใส่ (เชื่อมกับ C-12)
5. เซฟ: ลำดับช่องในกระเป๋าและเครื่องหมายใหม่ บันทึกใน save (เพิ่ม key ใน LIVE_SAVE_KEYS)
เทสต์: core กระเป๋า (เต็ม ซ้อน เรียง ทิ้ง), ไอคอนครบทุกไอเท็ม, เซฟ/โหลด
รับงานเมื่อ: ภาพแท็บกระเป๋าที่มีของครบรอบแรก + วิดีโอลากสวม
=== จบใบงาน C-13 ===

=== ใบงาน C-14: ตั้งชื่อตัวละคร ===
แตกจาก: `codex/C-12-character-screen` branch `codex/C-14-naming`
ทำ:
1. เริ่มเกมใหม่: หน้าตั้งชื่อ + เลือกทรงผม/สีผิวเบื้องต้น ก่อนเข้าฉากแรก (Continue ข้ามหน้านี้)
2. กฎชื่อใน `data/defs/rules/name_rules.json`: 2–16 ตัวอักษร, ไทย/อังกฤษ/ตัวเลข/ช่องว่างเดี่ยว, ตัดช่องว่างหัวท้าย, รายการคำต้องห้าม (คำหยาบ, ชื่อ/ราชทินนามและตราสถาบันจริงตาม AGENTS.md) ตรวจแบบไม่สนตัวพิมพ์และวรรณยุกต์ซ้ำ
3. ชื่อแสดงในหน้าจัดการตัวละครและเหนือหัวตัวละคร (เปิด/ปิดได้ใน Settings), เปลี่ยนชื่อได้ในแท็บตัวละคร (ออฟไลน์ฟรี)
4. เซฟ: SAVE_SCHEMA เป็น `m1_save@2` เซฟเก่าที่ไม่มีชื่อ ให้ถามชื่อครั้งเดียวตอน Continue
เทสต์: กฎชื่อ (ยาว สั้น อักขระ คำต้องห้าม), เซฟเก่า → ถามชื่อ, ชื่อแสดงถูก
รับงานเมื่อ: ภาพหน้าตั้งชื่อ TH/EN + ภาพชื่อเหนือหัวในฉาก
=== จบใบงาน C-14 ===

=== ใบงาน C-15: ชุดใหม่ 8 เซ็ต + ทรงผม 8 แบบ (ภาพ + data) ===
แตกจาก: `codex/C-11-wardrobe-slim` branch `codex/C-15-outfit-sets`
อ่าน: docs/wp/WP-A.3-character-screen.md §มาตรฐานภาพ, assets/paperdoll/warrior/pieces/warrior_10/
ทำ: เซ็ตละ 4 ชิ้น (head top bottom cape) วาดเองทุกชิ้น 5 มุม + mask ย้อม ธีมเสนอ (ปรับชื่อได้ ส่งรายชื่อให้เจ้าของดูก่อนวาดครบ):
  1. ชาวนา (งอบ เสื้อม่อฮ่อม กางเกงขาก๊วย ผ้าขาวม้า)  2. นักมวยโบราณ (มงคล ผ้าพันอก กางเกงมวย ผ้าประเจียดคล้องแขนเป็นส่วนของเสื้อ)  3. ทหารเดินเท้าโบราณ (หมวกทรงประบาย เสื้อเกราะหนัง ผ้านุ่งโจง ผ้าคลุม)  4. พรานป่า (ผ้าโพก เสื้อหนัง กางเกงผ้าด้าย ผ้าคลุมใบไม้)  5. พ่อค้าตลาดน้ำ (งอบใหญ่ เสื้อคอกลม ผ้าซิ่น/โจง ผ้าพาดบ่า)  6. นักดนตรีปี่พาทย์ (ผ้าโพกพับ เสื้อคอตั้งแบบชาวบ้าน โจงกระเบน ผ้าสไบ)  7. หมอยาสมุนไพร (หมวกผ้า เสื้อคลุมยาว ผ้านุ่ง ย่ามเป็นผ้าคลุม)  8. ชุดเทศกาลสงกรานต์ (มาลัยคล้องหัว เสื้อลายดอก ผ้านุ่ง ผ้าคล้องคอ)
  ทรงผม 8 แบบ: ผมสั้นเกรียน, จุก, มวยสูง, ผมยาวมัด, ผมเปีย, ผมรองทรงโบราณ, ผมหยักศก, หัวโล้น
  data: ไอเท็มเซ็ตละ 4 ไฟล์ (ค่าพลังต่ำกว่านักรบ tier เดียวกัน ถือเป็นชุดแฟชันใช้เป็น look ได้ด้วย), string TH/EN, ที่ได้มา (ร้าน/เควสต์/ดรอป ใส่เป็น data ร่าง)
ห้าม: ชุดหรือเครื่องหมายสถาบัน/ราชสำนัก/พระสงฆ์จริง, ลอกเกมอื่น
เทสต์: ทุกชิ้นมีครบ 5 มุม + mask, โหลดได้ทุกเซ็ตทุกท่า C-03 ไม่ error
รับงานเมื่อ: review sheet ทุกเซ็ต (หน้า/ข้าง/หลัง + ท่าโจมตี 1 ท่า) วางข้างนักรบ tier 10 และ 100
=== จบใบงาน C-15 ===

=== ใบงาน C-16: อาวุธ 12 + มือซ้าย 6 (ภาพ + data) ===
แตกจาก: `codex/C-11-wardrobe-slim` branch `codex/C-16-weapons`
ทำ:
1. ภาพให้ของที่มี data แล้วแต่ยังไม่มีภาพก่อน: dagger_short, staff, ngao, khen, torch, shield_round
2. อาวุธใหม่ (รวมเดิมให้ครบ 12, 6 ประเภท × 2 ระดับ): ดาบ (ดาบเดี่ยว, ดาบยาว), มีด (มีดสั้น, มีดเหน็บ), พลอง (พลองไม้, พลองหุ้มทอง), ง้าว (ง้าวไม้, ง้าวเหล็ก), หอก (หอกชาวบ้าน, หอกทหาร), ไม้ศอกสั้นคู่ (ไม้ศอก, ไม้ศอกหุ้มเหล็ก)
3. มือซ้าย 6: โล่กลม, โล่หวาย, โล่หนัง, คบเพลิง, ดาบมือซ้าย (สำหรับดาบสองมือแบบกระบี่กระบอง), ตะเกียงน้ำมัน
4. data: จุดจับ (grip) และมุมต่ออาวุธใน `equipment_visuals.json` ต่อประเภท อาวุธยาว (ง้าว หอก พลอง) จับสองมือ ซ่อนมือซ้ายระหว่างถือ, smear ของ C-03 ยาวตามความยาวอาวุธ
5. ค่าพลังร่างตามประเภท (ดาบสมดุล, มีดเร็ว, พลองป้องกัน, ง้าว/หอกระยะยาว) เฉพาะ modifiers เดิม ไม่เพิ่มระบบใหม่
ห้าม: แก้ระบบต่อสู้/ระยะโจมตีใน core (ใบงานแยก), ลอกเกมอื่น
เทสต์: ทุกอาวุธมีภาพครบ 5 มุม, grip อยู่ในมือทุกเฟรมของท่า C-03, ถืออาวุธยาวแล้วไม่มีมือลอย
รับงานเมื่อ: review sheet อาวุธทุกชิ้นในมือ (idle + strike frame) + วิดีโอสลับอาวุธ
=== จบใบงาน C-16 ===

=== Brief C-17: Modular head and colours (owner request 2026-12-15) ===
Goal: split the character's head into swappable parts (head shape, hair, eyes, mouth) and let the player pick skin, eye and hair colours. Used by the new-game screen (C-14) and the Wardrobe tab (C-12).
Branch: from `codex/C-11-wardrobe-slim`, new branch `codex/C-17-modular-head`
Read: assets/paperdoll/warrior/body/*/head.png (today hair, eyes and mouth are painted into one image), paperdoll_2d.gd, paperdoll_dye.gdshader, wardrobe_rules.json (`skin`, `eyes`, hair entries), data/defs/visual/paperdoll_layers.json
Do:
1. Split the head bone into layers, drawn in this order: hair_back → head_base (face shape + skin) → eyes → mouth → hair_front → hat (C-11). All of them follow the head bone. In the back facing (n), eyes and mouth are hidden.
2. Rebuild the current default head from these layers so the default look stays the same at game scale (review sheet side by side, old vs new).
3. Draft part counts (data, can grow later): head shapes 4, eyes 6, mouths 6, hair 9 (default undercut + the 8 styles in C-15). Every part in all 5 facings.
4. Colours through masks and the dye shader, not separate images:
   - skin: tints head_base and every bare body piece
   - eyes: iris mask
   - hair: hair_back + hair_front masks
   Draft palettes in data: skin 8 tones, eyes 8, hair 12.
5. Hats: a `hides_hair` value per hat (none / top / all) instead of baked-in hair art. With the undercut, the shaved sides still show.
6. Expressions: the mouth and eyes layers swap per state (hurt, attack shout, wai khru calm), defined in data. Blinking every few seconds is optional.
7. Save: appearance stores part ids and colour ids. Old saves map to the default parts.
Don't: change the body rig or bone sizes; use real people's faces; copy other games.
Tests: every part exists in all 5 facings with masks; every combination loads without errors; colours apply to the right pixels only; old saves load to the default look.
Done when: a review sheet with a grid of combinations (4 heads × several eyes/mouths/hair/colours) at game scale, plus the default look old vs new.
=== End C-17 ===

---
## ใบงานรอบถัดไป (LEAD จะเขียนหลังรีวิว C-01–C-06)
- C-08 อาชีพที่สอง (พราน) เล่นได้พร้อมครูและการเปลี่ยนอาชีพ (ClassBook)
- C-09 หมู่บ้านสามแพร่งเป็นฉากจริง (เช้าตลาดน้ำ ค่ำไฟประดับ, I-8)
- C-10 เสียง: ปี่พาทย์ตามคอมโบ (I-2)
