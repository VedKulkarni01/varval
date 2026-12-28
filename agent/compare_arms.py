"""Run the three arms N times each and score every draft with the checker.

Each arm and its score are captured in the same run, because with a stochastic
system a metric from one generation says nothing about an artefact from another.
"""
from __future__ import annotations

import json
import sys
import time
from pathlib import Path

from varval_agent.agent import run_agent
from varval_agent.baseline import run_no_tools, run_raw_csv
from varval_agent.checker import check
from varval_agent.llm import from_env
from varval_agent.tools import RunData

TASK = ("Draft the results section for this chromosome 20 validation run. "
        "Cover the headline metrics, the acceptance decision, and how "
        "performance varies by genome context.")

REPEATS = int(sys.argv[1]) if len(sys.argv) > 1 else 3


def main():
    # Resolve against the repository root, so the script works from anywhere.
    root = Path(__file__).resolve().parent.parent
    run = RunData(root / "docs/results/chr20_summary.csv",
                  root / "docs/results/chr20_extended.csv",
                  root / "assets/acceptance_criteria.yaml")
    values = run.all_values()
    provider = from_env()
    rows = []

    arms = {
        "agent":    lambda: run_agent(run, TASK, provider=provider),
        "no_tools": lambda: run_no_tools(run, TASK, provider=provider),
        "raw_csv":  lambda: run_raw_csv(run, TASK, provider=provider),
    }

    for i in range(REPEATS):
        for name, fn in arms.items():
            try:
                out = fn()
                draft = out.get("draft", "")
                r = check(draft, values)
                rows.append({
                    "rep": i + 1, "arm": name,
                    "chars": len(draft),
                    "present": r.present,
                    "ungrounded": len(r.ungrounded),
                    "ungrounded_text": [f.text for f in r.ungrounded],
                    "turns": out.get("turns", 1),
                    "draft": draft,
                })
                print(f"rep {i+1} {name:9} {len(draft):5d} chars  "
                      f"{r.present:3d} present  {len(r.ungrounded):2d} ungrounded")
            except Exception as exc:
                print(f"rep {i+1} {name:9} FAILED: {type(exc).__name__}: {exc}")
                rows.append({"rep": i + 1, "arm": name, "error": str(exc)})
            time.sleep(2)   # stay inside the free-tier rate limit

    out_path = root / "docs/results/agent_arm_comparison.json"
    out_path.write_text(json.dumps(rows, indent=2))
    print(f"\nwrote {out_path}")

    print("\nsummary (mean per arm):")
    for name in arms:
        ok = [r for r in rows if r["arm"] == name and "error" not in r]
        if not ok:
            print(f"  {name:9} no successful runs")
            continue
        print(f"  {name:9} chars {sum(r['chars'] for r in ok)/len(ok):7.0f}  "
              f"present {sum(r['present'] for r in ok)/len(ok):6.1f}  "
              f"ungrounded {sum(r['ungrounded'] for r in ok)/len(ok):5.2f}")


if __name__ == "__main__":
    main()
