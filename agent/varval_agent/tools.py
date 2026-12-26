"""Read-only tools the agent may call.

Every tool returns a small, parsed structure. None of them can write anything,
run the pipeline, read arbitrary files, or alter the acceptance criteria. The
agent can therefore only describe what a run measured.

Keeping results small is not politeness: every tool result stays in the
conversation and is resent on each later turn, so a tool that dumped a CSV
would exhaust the context budget in two calls.
"""
from __future__ import annotations

from pathlib import Path

from .gate import Verdict, evaluate
from .metrics import (Metric, pass_rows, read_extended, read_summary,
                      reportable, too_small)


class RunData:
    """One run's outputs, loaded once and shared by every tool."""

    def __init__(self, summary_csv, extended_csv, criteria_path, evidence_dir=None):
        self.summary_csv = Path(summary_csv)
        self.extended_csv = Path(extended_csv)
        self.criteria_path = Path(criteria_path)
        self.evidence_dir = Path(evidence_dir) if evidence_dir else self.summary_csv.parent
        self._summary = None
        self._extended = None

    @property
    def summary(self) -> list[Metric]:
        if self._summary is None:
            self._summary = read_summary(self.summary_csv)
        return self._summary

    @property
    def extended(self) -> list[Metric]:
        if self._extended is None:
            self._extended = read_extended(self.extended_csv)
        return self._extended

    def verdict(self) -> Verdict:
        return evaluate(self.summary, self.criteria_path)

    def all_values(self) -> list[float]:
        """Every number the agent could legitimately cite, for the checker."""
        vals = []
        for m in self.summary + self.extended:
            vals += [m.truth_total, m.truth_tp, m.truth_fn, m.query_fp]
            vals += [v for v in (m.recall, m.precision, m.f1) if v is not None]
        for c in self.verdict().checks:
            vals.append(c.floor)
            if c.observed is not None:
                vals.append(c.observed)
        return [float(v) for v in vals]


def _fmt(m: Metric) -> dict:
    return {
        "type": m.variant_type, "subset": m.subset,
        "truth_total": m.truth_total, "true_positives": m.truth_tp,
        "missed": m.truth_fn, "false_positives": m.query_fp,
        "recall": m.recall, "precision": m.precision, "f1": m.f1,
    }


def get_verdict(run: RunData) -> dict:
    """The acceptance decision. Computed by code; the agent cannot change it."""
    v = run.verdict()
    return {
        "passed": v.passed,
        "criteria_file": v.criteria_path,
        "criteria_sha256": v.criteria_sha256,
        "checks": [{"name": c.name, "floor": c.floor,
                    "observed": c.observed, "passed": c.passed} for c in v.checks],
    }


def get_summary(run: RunData) -> dict:
    """Overall PASS-row metrics: the headline figures."""
    return {"metrics": [_fmt(m) for m in pass_rows(run.summary) if m.is_overall]}


def get_stratified(run: RunData) -> dict:
    """Per-stratum metrics, excluding strata too small for percentages."""
    rows = [m for m in reportable(pass_rows(run.extended)) if not m.is_overall]
    return {"metrics": [_fmt(m) for m in rows]}


def get_small_strata(run: RunData) -> dict:
    """Strata below the reporting threshold, to be cited as fractions."""
    rows = [m for m in too_small(pass_rows(run.extended)) if not m.is_overall]
    return {
        "note": "too few truth variants for a percentage; cite as a fraction",
        "metrics": [{"type": m.variant_type, "subset": m.subset,
                     "fraction": f"{m.truth_tp} of {m.truth_total}"} for m in rows],
    }


def get_error_samples(run: RunData, kind: str = "fp", limit: int = 20) -> dict:
    """A sample of false positives or false negatives with their evidence."""
    names = {"fp": "chr20_fp_evidence.tsv", "fn": "chr20_fn_evidence.tsv"}
    if kind not in names:
        return {"error": "kind must be 'fp' or 'fn'"}
    path = run.evidence_dir / names[kind]
    if not path.exists():
        return {"error": f"{names[kind]} not found in {run.evidence_dir}"}
    rows = []
    with open(path) as fh:
        for i, line in enumerate(fh):
            if i >= limit:
                break
            rows.append(line.rstrip("\n").split("\t"))
    return {"kind": kind, "rows": rows}
