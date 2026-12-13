"""Export the 15 mirror duels using the committed simulator."""
import json
import subprocess
from pathlib import Path

import combat_sim as sim

ROOT = Path(__file__).resolve().parents[2]


def export():
    source = "tools/sim/combat_sim.py"
    subprocess.run(["git", "diff", "--exit-code", "HEAD", "--", source],
                   cwd=ROOT, check=True)
    revision = subprocess.check_output(
        ["git", "log", "-1", "--format=%H", "--", source], cwd=ROOT, text=True
    ).strip()
    cases = []
    for level in (1, 10, 30, 50, 100):
        for name, priorities in sim.BUILDS.items():
            attrs = sim.build(level, priorities)
            derived = sim.derived(attrs, level)
            damage = sim.hit(sim.attack(attrs, level), 1.0, 1.0, derived["armor"])
            cases.append(dict(level=level, build=name, attrs=attrs,
                              mastery=sim.MASTERY_BY_LEVEL(level),
                              weapon_power=sim.WEAPON_POWER_BY_LEVEL(level),
                              equipment=sim.GEAR_ARMOR_BY_LEVEL(level),
                              hp=derived["hp"], armor=derived["armor"], damage=damage))
    payload = dict(schema="simfixture@1", source_commit=revision, interval=0.45,
                   crit_base=0,
                   crit_note="Python mirror has no crit roll; Godot pins crit_base=0 so the "
                             "expected-damage baseline stays exact (WP-2.7).",
                   cases=cases)
    path = ROOT / "tests/sim/fixtures/mirror.json"
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


if __name__ == "__main__":
    export()
