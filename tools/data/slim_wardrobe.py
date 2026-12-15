"""One-time C-11 conversion. Run from the project root on the pre-C-11 data."""
import json
from collections import Counter
from pathlib import Path

WEIGHTS = dict(top=35, bottom=30, head=20, cape=15)


def split(total):
    shares = {k: total * w // 100 for k, w in WEIGHTS.items()}
    order = sorted(WEIGHTS, key=lambda k: total * WEIGHTS[k] % 100, reverse=True)
    for k in order[:total - sum(shares.values())]:
        shares[k] += 1
    assert sum(shares.values()) == total
    return shares


def convert():
    folder = Path("data/defs/items")
    labels = {"UI_SLOT_HEAD_1": "UI_SLOT_HEAD"}
    for level in range(10, 101, 10):
        prefix = f"warrior_{level}_"
        rows = {}
        totals = Counter()
        for path in folder.glob(prefix + "*.json"):
            row = json.loads(path.read_text(encoding="utf8"))
            assert row["id"] == path.stem == prefix + row["slot"]
            rows[row["slot"]] = row
            totals.update(row["modifiers"])
            totals["armor"] += row["armor"]
        if len(rows) != 23 or "head_1" not in rows:
            raise ValueError(f"Expected original 23 slots at level {level}")
        for slot in WEIGHTS:
            row = rows.pop("head_1" if slot == "head" else slot)
            if slot == "head":
                labels[row["label_key"]] = "ITEM_" + prefix.upper() + "HEAD"
                (folder / (row["id"] + ".json")).rename(folder / (prefix + "head.json"))
                row.update(slot=slot, id=prefix + slot, label_key=labels[row["label_key"]])
            row["armor"] = split(totals["armor"])[slot]
            row["modifiers"] = {k: split(v)[slot] for k, v in sorted(totals.items())
                                if k != "armor" and split(v)[slot]}
            (folder / (row["id"] + ".json")).write_text(
                json.dumps(row, separators=(",", ":")) + "\n", encoding="utf8")
        for row in rows.values():
            labels[row["label_key"]] = None
            (folder / (row["id"] + ".json")).unlink()
    csv = Path("data/content/localization/strings.csv")
    lines = []
    for line in csv.read_text(encoding="utf8").splitlines(True):
        key, _, rest = line.partition(",")
        if key not in labels:
            lines.append(line)
        elif labels[key]:
            lines.append(labels[key] + "," + rest)
    csv.write_text("".join(lines), encoding="utf8")


if __name__ == "__main__":
    convert()
