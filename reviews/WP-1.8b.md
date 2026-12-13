# WP-1.8b | Agent: Codex
Base 659659b on origin/main. Branch codex/WP-1.8b-fixed-target.
## Changed files
tools/sim/fixed_target.py, tests/sim/test_fixed_target.gd and UID, tests/sim/fixtures/fixed_target.json, reviews/WP-1.8b.md
## Commands run + exact output
Python 3 and Godot console 4.7.2. Full-suite summary shown below.
```
python tools/sim/fixed_target.py
exit 0
godot --headless --path . --import
exit 0
godot --headless --path . --script tests/run_all.gd
Mirror cases: 15, max delta: 0, failures: 0
Suites: 37, failures: 0
exit 0
godot --headless --path . --script tests/sim/test_fixed_target.gd
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

| Level | Build | HP | Armor | Python | Godot | Delta | Hits | TTK seconds |
|---|---|---|---|---|---|---|---|---|
| 1 | นักมวยพลัง (PWR) | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 1 | สมดุล | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 1 | สายถึก (END) | 190 | 8 | 21 | 21 | 0 | 10 | 4.50 |
| 10 | นักมวยพลัง (PWR) | 237 | 37 | 50 | 50 | 0 | 5 | 2.25 |
| 10 | สมดุล | 237 | 37 | 43 | 43 | 0 | 6 | 2.70 |
| 10 | สายถึก (END) | 237 | 37 | 41 | 41 | 0 | 6 | 2.70 |
| 30 | นักมวยพลัง (PWR) | 363 | 104 | 97 | 97 | 0 | 4 | 1.80 |
| 30 | สมดุล | 363 | 104 | 85 | 85 | 0 | 5 | 2.25 |
| 30 | สายถึก (END) | 363 | 104 | 77 | 77 | 0 | 5 | 2.25 |
| 50 | นักมวยพลัง (PWR) | 435 | 168 | 138 | 138 | 0 | 4 | 1.80 |
| 50 | สมดุล | 435 | 168 | 120 | 120 | 0 | 4 | 1.80 |
| 50 | สายถึก (END) | 435 | 168 | 110 | 110 | 0 | 4 | 1.80 |
| 100 | นักมวยพลัง (PWR) | 631 | 329 | 165 | 165 | 0 | 4 | 1.80 |
| 100 | สมดุล | 631 | 329 | 152 | 152 | 0 | 5 | 2.25 |
| 100 | สายถึก (END) | 631 | 329 | 150 | 150 | 0 | 5 | 2.25 |
Fixed target cases: 15, max delta: 0, failures: 0
exit 0
```
## Acceptance
- [x] Same balanced HP and armor for three attackers at each of five levels.
- [x] No crit, barrier or guard. Interval 0.45 seconds. Maximum damage difference 0.
- [x] Simulation only. Live balance unchanged.
## Contract changes
None.
## Open questions
Q-10 remains open. At level 100 the PWR build needs four hits versus five for balanced against the same target. This alone does not select a power curve.
## Next step
Lead review before integration.
