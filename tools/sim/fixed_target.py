"""WP-1.8b. Each level uses the same balanced defender for all attackers."""
import json
import math
from pathlib import Path
import subprocess

import combat_sim as sim


def export():
    root = Path(__file__).resolve().parents[2]
    source = "tools/sim/combat_sim.py"
    subprocess.run(["git", "diff", "--exit-code", "HEAD", "--", source], cwd=root, check=True)
    revision = subprocess.check_output(
        ["git", "log", "-1", "--format=%H", "--", source], cwd=root, text=True
    ).strip()
    rows = []
    for level in (1, 10, 30, 50, 100):
        defender = sim.build(level, sim.BUILDS["สมดุล"])
        target = sim.derived(defender, level)
        for name, priorities in sim.BUILDS.items():
            attrs = sim.build(level, priorities)
            damage = sim.hit(sim.attack(attrs, level), 1.0, 1.0, target["armor"])
            rows.append(dict(level=level, build=name, attrs=attrs,
                             hp=target["hp"], armor=target["armor"],
                             damage=damage, hits=math.ceil(target["hp"] / damage)))
    path = root / "tests/sim/fixtures/fixed_target.json"
    payload = dict(schema="fixed_target@1", source_commit=revision, cases=rows)
    path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf8")


if __name__ == "__main__":
    export()
