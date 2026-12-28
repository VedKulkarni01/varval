"""Command-line entry point.

    varval-agent --results-dir docs/results --prefix chr20 --criteria assets/acceptance_criteria.yaml

Prints the verdict, the draft, and the checker's findings. Exits non-zero when
the checker finds a figure that is not in the data, so this can gate a release
in the way a test would.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from .agent import run_agent
from .checker import check
from .tools import RunData, get_verdict

DEFAULT_TASK = ("Draft the results section for this validation run. Cover the "
                "headline metrics, the acceptance decision, and how performance "
                "varies by genome context.")


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(
        prog="varval-agent",
        description="Draft the results section of a varval validation report.")
    p.add_argument("--results-dir", default="docs/results",
                   help="directory holding the hap.py CSVs")
    p.add_argument("--prefix", default="chr20",
                   help="file prefix, e.g. chr20 for chr20_summary.csv")
    p.add_argument("--criteria", default="assets/acceptance_criteria.yaml",
                   help="acceptance criteria YAML")
    p.add_argument("--task", default=DEFAULT_TASK,
                   help="what to ask the model for")
    p.add_argument("--out", help="write the draft to this file")
    p.add_argument("--verdict-only", action="store_true",
                   help="print the acceptance verdict and exit, no model call")
    args = p.parse_args(argv)

    d = Path(args.results_dir)
    run = RunData(d / f"{args.prefix}_summary.csv",
                  d / f"{args.prefix}_extended.csv",
                  args.criteria)

    v = get_verdict(run)
    print(f"verdict: {'PASS' if v['passed'] else 'FAIL'}")
    for c in v["checks"]:
        obs = "not measured" if c["observed"] is None else f"{c['observed']:.6f}"
        print(f"  {c['name']:16} {obs:>12}  floor {c['floor']:.3f}  "
              f"{'pass' if c['passed'] else 'FAIL'}")
    print(f"  criteria sha256: {v['criteria_sha256'][:16]}")

    if args.verdict_only:
        return 0 if v["passed"] else 1

    out = run_agent(run, args.task)
    draft = out.get("draft", "")
    if not draft:
        print(f"\nno draft produced: {out.get('error', 'unknown')}", file=sys.stderr)
        return 2

    result = check(draft, run.all_values())

    print(f"\n--- draft ({out['provider']}/{out['model']}, "
          f"{out['turns']} turns) ---\n")
    print(draft)

    print(f"\n--- grounding: {result.summary()} ---")
    for f in result.ungrounded:
        print(f"  NOT IN DATA: {f.text}  ->  {f.line[:70]}")
    if result.ungrounded:
        print("\nFigures above were not found in the run's data. The draft needs "
              "review before use.", file=sys.stderr)

    if args.out:
        Path(args.out).write_text(draft)
        print(f"\nwrote {args.out}")

    # Exit non-zero on a fabrication, so this can gate a release like a test.
    return 1 if result.ungrounded else 0


if __name__ == "__main__":
    sys.exit(main())
