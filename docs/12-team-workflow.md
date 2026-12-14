# การทำงานร่วมกันของทีม AI (Claude × Codex × Cursor)
อนุมัติโดยเจ้าของ 2026-12-13: Claude เป็นหัวหน้าทีม (สเปก/รีวิว), Codex ทำระบบตรรกะพร้อมเทสต์, Cursor ทำงานใน Godot editor; repo เดียว แยก branch แยกโฟลเดอร์ ใช้ interface ร่วม

## บทบาท
> อัปเดต 2026-12-14 (docs/17 D-7): Cursor หมดโควต้า บทบาท SCENE (และงาน core) ทำโดย **Claude-local** (Claude Remote Control บนเครื่องเจ้าของ), **Codex** ออกแบบภาพใน `assets/` ส่งผ่านเจ้าของ, Claude ใน cloud เป็น LEAD

| Role | ใคร | ทำ | ไม่ทำ |
|---|---|---|---|
| OWNER | Phanthuch | ตัดสินใจออกแบบ, อนุมัติ gate, merge, playtest, งานศิลป์ที่ต้องใช้มือ | — |
| LEAD | Claude (โปรเจกต์นี้) | เขียนสเปก/WP/handoff prompt, ดูแล 06-decisions และ ADR, รีวิว PR ตาม checklist, เขียนบท/ข้อมูลเควส, รัน sim | merge เอง, เปลี่ยนแนวคิดที่อนุมัติแล้วโดยไม่ถาม |
| CORE | Codex | `core/`, `tests/`, `tools/sim/`, CI; โค้ด RefCounted บริสุทธิ์ deterministic พร้อมเทสต์ทุกกฎ | แตะ `.tscn`, UI, InputMap |
| SCENE | Cursor | `game/`, `ui/`, `scenes/`, `assets/`, InputMap ใน `project.godot`; ผูก core กับ node, อนิเมชัน กล้อง HUD | แก้สูตรใน `core/` (ให้เปิด issue ขอ CORE แทน) |

เหตุผลการแบ่ง: Codex ถนัดงานยาวแบบ async ที่ตรวจด้วยเทสต์ได้ชัด, Cursor ทำงานใน IDE เคียงข้างเจ้าของ เหมาะกับงานที่ต้องเปิด Godot ดูผลและปรับความรู้สึกทันที

## ความเป็นเจ้าของโฟลเดอร์ (บังคับด้วย CODEOWNERS)
| Path | Owner | หมายเหตุ |
|---|---|---|
| `docs/`, `data/content/` | LEAD | ข้อมูลเควส บทสนทนา (เมื่อมีเนื้อหา) |
| `data/defs/` (schema + ค่า) | LEAD อนุมัติ, CORE แก้ได้ | เปลี่ยน schema = contract change |
| `core/`, `tests/`, `tools/` | CORE | |
| `game/`, `ui/`, `scenes/` | SCENE | |
| `assets/` | CODEX (ออกแบบภาพ) | Visual asset design: CODEX (owner decision 2026-12-14); scene integration: CURSOR |
| `project.godot` | SCENE | CORE แก้ได้เฉพาะ autoload ของ core โดยระบุใน PR |
| `core/contracts/` | LEAD | interface ร่วม (ดู 13) แก้ผ่าน PR "contract:" เท่านั้น |

## Git flow
- `main` ป้องกัน: merge ผ่าน PR + CI เขียว + รีวิว LEAD + OWNER กด merge
- Branch: `codex/WP-1.3-damage-engine`, `cursor/WP-2.3-iso-camera`, `claude/WP-3.8-trial-quests`
- 1 WP = 1 PR (เล็ก ≤ ~400 บรรทัดเปลี่ยนที่ไม่ใช่ data) ชื่อ PR ขึ้นต้นด้วย WP ID
- Rebase บน main ก่อนขอรีวิว ห้าม force-push branch ของ agent อื่น
- ข้อมูล Godot (`.tscn`, `.tres`) แก้พร้อมกันหลายคนไม่ได้: ฉากหนึ่งมีเจ้าของเดียวในหนึ่งช่วงเวลา (ระบุใน WP)

## วงจร WP
1. LEAD เขียน WP ใน `docs/wp/WP-x.y.md` (เป้าหมาย, ไฟล์ที่แตะได้, interface, acceptance, สิ่งที่ห้ามทำ) + handoff prompt
2. OWNER วาง prompt ให้ Codex หรือ Cursor
3. Agent ทำงาน → PR พร้อมรายงานมาตรฐาน (ด้านล่าง)
4. LEAD รีวิวตาม checklist → ขอแก้ หรือแนะนำ merge
5. OWNER merge; LEAD อัปเดต 06-decisions และสถานะ WP

## รายงานท้ายงานมาตรฐาน (ทุก agent ต้องใส่ใน PR)
```
WP: WP-x.y  | Agent: Codex/Cursor
Changed files: ...
Commands run + exact output: ... (หรือ "Godot runtime unavailable")
Acceptance: [x] ... [ ] ...
Contract changes: none / รายการ
Open questions / decisions needed: ...
Next step: ...
```

## Review gate checklist (LEAD)
- [ ] อยู่ในขอบเขต WP และโฟลเดอร์ของตัวเอง
- [ ] ไม่แก้แนวคิดที่อนุมัติ; ตัวเลขใหม่อยู่ใน data ไม่ฝังในโค้ด
- [ ] เทสต์ครอบกฎและกรณีผิดพลาด, รันจริงและแนบผล
- [ ] core ไม่อ้าง Node/UI/Input; scene ไม่คำนวณดาเมจเอง
- [ ] ป้ายภาษาไทย + ID อังกฤษคงที่
- [ ] ไม่มีทรัพย์สินลอกเลียน, ไม่แต่งเนื้อเรื่องหรือชื่อตัวละครเอง (เนื้อหาหลักยังไม่กำหนด)
- [ ] รายงานมาตรฐานครบ

## เมื่อ Codex กับ Cursor ต้องพึ่งกัน
- ตกลงกันที่ `core/contracts/` ก่อน: LEAD เขียน interface + stub ที่คืนค่า default ให้ Cursor ใช้ได้ทันที, Codex เติมของจริงภายหลังโดยไม่เปลี่ยน signature
- ถ้า Cursor ต้องการพฤติกรรมใหม่จาก core: เปิด issue `needs-core` แทนการแก้เอง
- ถ้า Codex ต้องการดูผลในเกม: เขียน scene test แบบ headless ใน `tests/` ไม่แตะฉากของ Cursor

## การสื่อสารกับ LEAD
OWNER ส่งลิงก์ PR หรือแปะรายงานท้ายงานในเธรดโปรเจกต์นี้ LEAD จะรีวิวและเขียน WP ถัดไป ถ้าเชื่อม GitHub repo กับโปรเจกต์ LEAD อ่าน PR ได้โดยตรง
