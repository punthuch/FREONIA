"""WP-V.19: numbers for the "How it was made" page and credits (docs/17 §11), read from git and the repo.
Run from the repo root:  python3 tools/stats/repo_stats.py [--json]
Counts only what git and files show. Nothing is estimated."""
from __future__ import annotations
import json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]

def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout

def lines(paths: list[str], exts: tuple[str, ...]) -> int:
    total = 0
    for p in paths:
        for f in (ROOT / p).rglob("*"):
            if f.is_file() and f.suffix in exts:
                total += sum(1 for _ in f.open(encoding="utf-8", errors="ignore"))
    return total

def stats() -> dict:
    # Reviewed work landing on main = merge commits on main's first-parent line (PR merges and owner merges).
    mainline = git("log", "--merges", "--first-parent", "--format=%s", "HEAD").splitlines()
    prs = [m for m in mainline if m.startswith("Merge pull request #")]
    decisions = re.findall(r"\bQ-(\d+)", (ROOT / "docs/06-decisions.md").read_text(encoding="utf-8"))
    wps = set(re.findall(r"WP-[0-9A-Z]+\.[0-9A-Za-z]+", git("log", "--format=%s", "HEAD")))
    first = git("log", "--reverse", "--format=%as", "HEAD").splitlines()
    return {
        "commits": int(git("rev-list", "--count", "HEAD").strip()),
        "merges_into_main": len(mainline),
        "github_pr_merges": len(prs),
        "work_packages_in_history": len(wps),
        "test_suites": len(list((ROOT / "tests").rglob("test_*.gd"))),
        "design_docs": len(list((ROOT / "docs").glob("[0-9][0-9]-*.md"))),
        "owner_decisions_logged": len(set(decisions)),
        "lines": {
            "core_logic_gd": lines(["core"], (".gd",)),
            "scenes_ui_gd": lines(["game", "ui", "scenes"], (".gd",)),
            "tests_gd": lines(["tests"], (".gd",)),
            "data_json_csv": lines(["data"], (".json", ".csv")),
            "docs_md": lines(["docs"], (".md",)),
        },
        "first_commit": first[0] if first else None,
        "head": git("rev-parse", "--short", "HEAD").strip(),
    }

def markdown(s: dict) -> str:
    l = s["lines"]
    return "\n".join([
        f"# FREONIA in numbers (git {s['head']}, since {s['first_commit']})",
        "",
        "| | |", "|---|---|",
        f"| Commits | {s['commits']} |",
        f"| Reviewed merges into main | {s['merges_into_main']} ({s['github_pr_merges']} as GitHub pull requests) |",
        f"| Work packages | {s['work_packages_in_history']} |",
        f"| Automated test suites | {s['test_suites']} |",
        f"| Design documents | {s['design_docs']} |",
        f"| Decisions logged for the human director | {s['owner_decisions_logged']} |",
        f"| Lines: core logic / scenes+UI / tests | {l['core_logic_gd']} / {l['scenes_ui_gd']} / {l['tests_gd']} |",
        f"| Lines: game data / design docs | {l['data_json_csv']} / {l['docs_md']} |",
    ])

if __name__ == "__main__":
    s = stats()
    print(json.dumps(s, ensure_ascii=False, indent=1) if "--json" in sys.argv else markdown(s))
