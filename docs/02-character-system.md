# Character system — Phase 1.1
## Stable attribute IDs
| ID | Thai | English | Role |
|---|---|---|---|
| PWR | พลังร่างกาย | Physical Power | force, heavy weapons |
| SPD | ความเร็ว | Speed | movement and action speed |
| END | ความอดทน | Endurance | health, stamina, resilience |
| FOC | สมาธิ | Focus | accuracy, casting control |
| MND | กำลังจิต | Mind Power | supernatural power, resistance |
| KNO | ความรู้ | Knowledge | understanding, crafting, magic |
| DEX | ความคล่องแคล่ว | Dexterity | fine control, weapon handling |
| INS | ไหวพริบ | Instinct | reaction, counter, weaknesses |
Use ศักยภาพ (Potential) for attributes, วิชา for skills, ผังวิชา for skill tree, ความชำนาญ for mastery, วิชาลับ for secret arts, ฝึกตนใหม่ for retraining.
## Draft progression rules (prototype defaults)
Character level 1–100, class 1–50, mastery 0–100, skill 1–10. Base attributes 10. Permanent cap 100; equipment and temporary bonuses may exceed cap. Award 5 points for levels 2–20, 6 for 21–40, 7 for 41–60, 8 for 61–80, 9 for 81–100. Total 695. Increment cost based on allocated-only value (base + allocated delta): target 11–30 costs 1, 31–50 costs 2, 51–70 costs 3, 71–90 costs 4, 91–100 costs 5. Cost 10→100 = 250. Permanent = base + allocated delta + training + master; effective = max(0, permanent + sum of source-keyed modifiers). Reject permanent cap violations atomically. Retraining refunds allocated points only. Training and master rewards persist. Training reward budgets, anti-grind and certification policies TBD; do not implement unrestricted player-facing grants. Earlier 50/30/20 growth split was exploratory, not binding.
## Derived stats (draft)
v2 (END rebalance approved 2026-12-13): HP=100+7 END+2 PWR; MP=40+5 MND+2 FOC; STA=50+END+PWR+SPD; armor=floor(END/2) + equipment armor (equipment is the main armor source); arcane resistance rating=2 MND+FOC; accuracy rating=2 FOC+DEX; poise=30+END+PWR. (v1 had HP=100+12 END, STA=50+2 END+PWR, armor=2 END+PWR, poise=30+2 END+PWR; sim showed END builds surviving ~3x longer for little damage loss.) Ratings are not percentages. Current HP/MP/STA are separate from maxima. Speed, dodge, crit, healing, craft, animal control and weapon attack are later calculations.
## API and persistence
Prototype API: set_level, level, spent, remaining, allocate, grant_bonus, retrain, set_modifier, remove_modifier, permanent, effective, snapshot, save_data, load_data. Emit changed on successful mutation. Save version 1 with level and sparse dictionaries allocated/training/master (all values are DELTAS, not absolute values). Rebuild modifiers from equipment/effects on load; never persist derived totals. Validate unknown IDs, numeric types, finite integral values, caps, point budget and version before committing. Invalid load leaves state unchanged. Example level 10 allocated PWR:20 means base+20=30, not 20. No server trust in save files.
## Acceptance tests
Level 1 budget 0; level 20=95; level 21=101; level 100=695. Cost boundaries 30→31=2, 50→51=3, 70→71=4, 90→91=5. Base derived (v2, no equipment) HP 190, MP 110, STA 80, armor 5, resistance 30, accuracy 30, poise 50. Test unknown IDs, negative/invalid bonuses, exact cap, insufficient points, modifier replacement/removal, negative modifier floor, retraining, JSON roundtrip, invalid save atomicity and signal behavior. Runtime validation required before marking done.
