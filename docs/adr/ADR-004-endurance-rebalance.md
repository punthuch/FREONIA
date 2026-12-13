# ADR-004 — Endurance rebalance
Status: accepted by owner 2026-12-13 ("ปรับให้สมดุลตามที่คุณคิด"); numbers remain draft.

Problem: sim showed END-stacking ~3.25x survivability for ~20% damage loss.
Decision (derived stats):
- HP  = 100 + 7*END + 2*PWR   (was 100 + 12*END)
- STA = 50 + END + PWR + SPD   (was 50 + 2*END + PWR)
- armor = floor(END/2) + equipment armor   (was 2*END + PWR); equipment is the main source
- poise = 30 + END + PWR   (was 30 + 2*END + PWR)
- MP, arcane resistance, accuracy unchanged. Source of truth: docs/02 "v2".
Base (all attrs 10, no equipment): HP 190, MP 110, STA 80, armor 5, resistance 30, accuracy 30, poise 50.
Result at Lv50: tank ≈ 2x balanced survivability.
Implementation: WP-1.6a (Codex) updates core/attributes/derived_stats.gd, data, docs/02 acceptance values and tests; reruns tools/sim and the Godot sim (WP-1.7).
Open: weapon_power curve dominates PWR (sim note in docs/10) — decide before P3.
