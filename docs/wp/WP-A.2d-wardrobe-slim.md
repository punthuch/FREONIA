# WP-A.2d ตู้เสื้อผ้าแบบย่อ (แทนรายการช่องเต็มใน WP-A.2c)

สถานะ: เจ้าของสั่ง 2026-12-15 ("ยกเลิกการใส่อุปกรณ์ที่ยุ่งยาก เอาเป็นแค่อาวุธ หมวก หรืออุปกรณ์ที่พอใส่แล้วภาพไม่แย่มาก")
แทนที่: รายการ 23 ช่องอุปกรณ์ + 2 ช่องแต่งตัวใน WP-A.2c (ข้ออื่นของ WP-A.2c เช่น look, ย้อมสี, รูปลักษณ์ ยังใช้ต่อ)

## หลักการ
ช่องที่เหลือต้อง **มองเห็นชัดบน paper-doll 2.5D ที่ขนาดจริงในเกม** ชิ้นเล็กที่มองไม่ออก (แหวน ข้อเท้า สนับเข่า ประเจียด ยันต์ ฯลฯ) ตัดออกทั้งหมด

## ช่องที่เหลือ (6 ช่องอุปกรณ์ + 1 ช่องแต่งตัว)
| ช่อง | ใส่อะไร | วาดบน paper-doll |
|---|---|---|
| `hands` | อาวุธหลัก (ดาบ ง้าว ไม้พลอง ผ้าพันมือ ฯลฯ) | มีแล้ว (weapon / hands art) |
| `offhand` | โล่ คบเพลิง อาวุธมือซ้าย | มีแล้ว |
| `head` | หมวก ผ้าโพก งอบ มงคล (รวม head_1, head_2, mongkhon เดิม) | **ต้องทำ art ใหม่** |
| `top` | เสื้อ | มีแล้ว |
| `bottom` | กางเกง / ผ้านุ่ง | มีแล้ว |
| `cape` | ผ้าคลุม ผ้าขาวม้าพาดบ่า | มีแล้ว |
| `hair` (แต่งตัว) | ทรงผม | ตามเดิม |

ตัดออก: head_2, mongkhon, face_1, face_2, neck, back, arms, prajiad, gloves, wrist, belt, shins, knees, ankle, feet, acc_1, acc_2, yant, amulet และช่องแต่งตัว effect

## ค่าพลังและเซ็ต (ร่าง ปรับได้)
- ชุดนักรบแต่ละ tier เหลือ 4 ชิ้น: head, top, bottom, cape
- งบค่าพลังรวมต่อ tier ให้เท่าเดิมโดยประมาณ (รวม modifiers ของ 23 ชิ้นเดิม แล้วแบ่งลง 4 ชิ้น: top 35%, bottom 30%, head 20%, cape 15% ปัดเป็นจำนวนเต็ม)
- armor รวมต่อ tier เท่าเดิม แบ่งสัดส่วนเดียวกัน
- โบนัสเซ็ต: 2 ชิ้น → END+1 · 3 ชิ้น → END+2 PWR+1 · 4 ชิ้น → END+3 PWR+2 MND+1

## เซฟเก่า
- `head_1` → `head` (ถ้าว่างให้ลอง `head_2` แล้ว `mongkhon` ตามลำดับ)
- ช่องที่ตัดทิ้ง: ถอดออกเงียบ ๆ ไม่ error ไม่ crash
- ไอเท็มที่ถูกลบในกระเป๋า/ของที่ได้รับ (owned): ตัดทิ้งตอนโหลด

## ไม่เปลี่ยน
ของรางวัล C-06 (muay_shorts_khru, mor_hom_shirt, pha_khao_ma_shoulder, hand_wraps_khru) อยู่ในช่องที่เหลือทั้งหมด ใช้ต่อได้เลย

## Addition 2026-12-15 (owner): feet slot and starting character
- `feet` comes back for footwear (sandals, shoes), drawn on the foot bones. It is not part of warrior set bonuses for now.
- New game: bare body + loincloth base layer (owner's image); the bag holds starter_shirt_plain (top), starter_trousers_plain (bottom) and sandals_plain (feet).
