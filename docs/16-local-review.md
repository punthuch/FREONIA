# 16 — Local review & merge (ไม่มี remote)
สถานะ: **เลิกใช้แล้ว (LEAD 2026-12-13)** — มี GitHub remote `punthuch/FREONIA` แล้ว ทุก WP ส่งเป็น PR ตาม docs/12, CI `verify` ต้องเขียว, LEAD รีวิวบน PR ห้าม merge/commit/force-push ตรงบน `main` ส่วนด้านล่างเก็บไว้เป็นประวัติ

## Branch
- 1 WP = 1 branch: `cursor/WP-x.y-slug`, `codex/WP-x.y-slug`, `claude/WP-x.y-slug`
- แตก branch จาก `main` ล่าสุดเสมอ ห้าม commit ตรงบน `main`
- Agent สองตัวห้ามแก้โฟลเดอร์เดียวกันพร้อมกัน (ดู ownership ใน docs/12, 13)

## ส่งงาน (แทน PR)
1. commit ทั้งหมดบน branch ของ WP
2. รันเทสต์ทั้งหมดที่มี (`godot --headless --path <proj> --script tests/...` หรือ `tests/run_all.gd` หลัง WP-0.3)
3. สร้างไฟล์ `reviews/WP-x.y.md` จาก `.github/REVIEW_REQUEST_TEMPLATE.md` แล้ว commit บน branch เดียวกัน
4. โพสต์รายงานในแชตโปรเจกต์: branch, commit hash, `git diff --stat main...<branch>`, ผลเทสต์จริง

## รีวิว (LEAD)
- LEAD อ่าน diff ที่ owner/agent วางมา หรือ `git diff main...<branch>` ตาม checklist ใน docs/12
- ผล: `APPROVE` หรือ `CHANGES: <รายการ>` — LEAD ไม่ merge เอง

## Merge (OWNER)
```
git switch main
git merge --no-ff <branch> -m "Merge WP-x.y: <title>"
# รันเทสต์บน main อีกครั้ง ต้องผ่าน (exit 0)
git branch -d <branch>
```
ถ้าเทสต์บน main ไม่ผ่าน: `git reset --hard ORIG_HEAD` แล้วแจ้ง LEAD

## Gate แทน CI
จนกว่า WP-0.4 + remote จะพร้อม ผลเทสต์บน main หลัง merge ที่วางในแชต = "CI เขียว" สำหรับ G0
