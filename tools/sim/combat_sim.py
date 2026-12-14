"""Headless balance simulator for draft rules (docs/02, docs/03).
Mirrors the draft formulas only; Godot code remains the source of runtime truth.
Run: python3 tools/sim/combat_sim.py  -> prints markdown tables.
All constants marked DRAFT are assumptions for simulation, not approved balance."""
from __future__ import annotations
import math

IDS = ["PWR", "SPD", "END", "FOC", "MND", "KNO", "DEX", "INS"]
BASE, CAP = 10, 100

def budget(level: int) -> int:
    return sum(5 + min(4, (n - 1) // 20) for n in range(2, max(1, min(level, 100)) + 1))

def step_cost(target: int) -> int:
    return 1 if target <= 30 else 2 if target <= 50 else 3 if target <= 70 else 4 if target <= 90 else 5

def build(level: int, priorities: list[tuple[str, float]]) -> dict[str, int]:
    """Spend the level budget by weighted round-robin over priorities."""
    a = {i: BASE for i in IDS}
    pts = budget(level)
    progress = {k: 0.0 for k, _ in priorities}
    while True:
        k = max(progress, key=lambda x: (-progress[x], x))
        w = dict(priorities)[k]
        c = step_cost(a[k] + 1)
        if a[k] >= CAP or c > pts:
            progress[k] = math.inf
            if all(v == math.inf for v in progress.values()):
                return a
            continue
        pts -= c
        a[k] += 1
        progress[k] += 1.0 / w

GEAR_ARMOR_BY_LEVEL = lambda lv: 3 * lv  # DRAFT assumption: equipment is the main armor source

def derived(a, lv=1):
    """Derived stats v2 (END rebalance approved 2026-12-13)."""
    return {"hp": 100 + 7 * a["END"] + 2 * a["PWR"], "sta": 50 + a["END"] + a["PWR"] + a["SPD"],
            "armor": a["END"] // 2 + GEAR_ARMOR_BY_LEVEL(lv), "poise": 30 + a["END"] + a["PWR"]}

MUAY = {"PWR": .5, "SPD": .2, "DEX": .2, "INS": .1}
WEAPON_POWER_BY_LEVEL = lambda lv: 10 + 2 * lv  # DRAFT assumption: gear power grows with level
MASTERY_BY_LEVEL = lambda lv: min(100, 2 * lv)   # DRAFT assumption

def attack(a, lv):
    return (WEAPON_POWER_BY_LEVEL(lv) + sum(a[k] * w for k, w in MUAY.items())) * (1 + MASTERY_BY_LEVEL(lv) / 200)

def hit(att, mult, quality, armor, guard=1.0):
    return max(0, round(att * mult * quality * guard * 200 / (200 + armor)))

BUILDS = {
    "นักมวยพลัง (PWR)": [("PWR", 3), ("SPD", 1), ("DEX", 1), ("END", 1)],
    "สมดุล": [(k, 1) for k in IDS],
    "สายถึก (END)": [("END", 3), ("PWR", 1)],
}

def main():
    print("## Duel: hits-to-kill, normal punch (x1.0) vs mirror build, no guard\n")
    print("| level | build | PWR | END | HP | armor | attack | dmg/hit | hits | TTK @0.45s |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for lv in (1, 10, 30, 50, 100):
        for name, pr in BUILDS.items():
            a = build(lv, pr) if lv > 1 else {i: BASE for i in IDS}
            d = derived(a, lv)
            att = attack(a, lv)
            dmg = hit(att, 1.0, 1.0, d["armor"])
            n = math.ceil(d["hp"] / max(1, dmg))
            print(f"| {lv} | {name} | {a['PWR']} | {a['END']} | {d['hp']} | {d['armor']} | {att:.0f} | {dmg} | {n} | {n*0.45:.1f}s |")
    print("\n## Cross-build at level 50 (attacker row vs defender column), hits-to-kill\n")
    names = list(BUILDS)
    print("| attacker \\ defender | " + " | ".join(names) + " |")
    print("|---|" + "---|" * len(names))
    for an in names:
        aa = build(50, BUILDS[an]); att = attack(aa, 50); row = []
        for dn in names:
            dd = derived(build(50, BUILDS[dn]), 50)
            row.append(str(math.ceil(dd["hp"] / max(1, hit(att, 1.0, 1.0, dd["armor"])))))
        print(f"| {an} | " + " | ".join(row) + " |")
    print("\n## Strike quality and guard at level 50 (นักมวยพลัง vs สมดุล), damage per hit\n")
    aa = build(50, BUILDS["นักมวยพลัง (PWR)"]); dd = derived(build(50, BUILDS["สมดุล"]), 50); att = attack(aa, 50)
    print("| case | dmg |\n|---|---|")
    for label, m, q, g in [("glancing", 1, .5, 1), ("normal", 1, 1, 1), ("critical", 1, 1.5, 1), ("perfect", 1, 2, 1),
                           ("จระเข้ฟาดหาง x1.8", 1.8, 1, 1), ("normal vs guard .6", 1, 1, .6), ("normal vs shield .35", 1, 1, .35)]:
        print(f"| {label} | {hit(att, m, q, dd['armor'], g)} |")
    print(f"\nbudget(50)={budget(50)} budget(100)={budget(100)}")

# WP-V.2 boss ควายป่าคลั่งโซ่ (data/defs/enemies/boss_chain_buffalo.json). DRAFT assumptions below.
BOSS = {"PWR": 30, "END": 30, "hp_scale": 12, "chains_pct": 0.06 + 0.06 + 0.08, "transitions": 2, "transition_sec": 2.5}
HITS_PER_SEC = 0.9  # DRAFT: a slice player lands ~0.9 hits/s while dodging telegraphs

def boss_section():
    print("\n## WP-V.2 boss: time to free ควายป่าคลั่งโซ่ (นักมวยพลัง, normal hits)\n")
    print("| player level | boss HP | chain HP | dmg/hit | hits | time |")
    print("|---|---|---|---|---|---|")
    hp = (100 + 7 * BOSS["END"] + 2 * BOSS["PWR"]) * BOSS["hp_scale"]
    chains = round(hp * BOSS["chains_pct"])
    for lv in (3, 5, 8):
        a = build(lv, BUILDS["นักมวยพลัง (PWR)"])
        dmg = hit(attack(a, lv), 1.0, 1.0, BOSS["END"] // 2)
        n = math.ceil((hp + chains) / max(1, dmg))
        t = n / HITS_PER_SEC + BOSS["transitions"] * BOSS["transition_sec"]
        print(f"| {lv} | {hp} | {chains} | {dmg} | {n} | {t/60:.1f} min |")

if __name__ == "__main__":
    main()
    boss_section()
