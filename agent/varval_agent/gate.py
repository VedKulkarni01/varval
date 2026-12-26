"""Apply the frozen acceptance criteria to a run's metrics.

Deliberately contains no AI. A pass-or-fail decision must be identical every
time it is made, which rules out a language model. The agent's role is to
explain the verdict this module produces, never to reach it.
"""
from __future__ import annotations

import hashlib
from dataclasses import dataclass
from pathlib import Path

import yaml

from .metrics import Metric


@dataclass(frozen=True)
class Check:
    name: str
    floor: float
    observed: float | None
    passed: bool

    def __str__(self) -> str:
        obs = "not measured" if self.observed is None else f"{self.observed:.4f}"
        return f"{self.name}: {obs} (floor {self.floor:.3f}) {'PASS' if self.passed else 'FAIL'}"


@dataclass(frozen=True)
class Verdict:
    passed: bool
    checks: list[Check]
    criteria_path: str
    criteria_sha256: str

    @property
    def failures(self) -> list[Check]:
        return [c for c in self.checks if not c.passed]


def load_criteria(path: str | Path) -> dict:
    with open(path) as fh:
        return yaml.safe_load(fh)


def _criteria_digest(path: str | Path) -> str:
    """Hash the criteria file so a report can prove which version was applied."""
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


_FLOOR_MAP = {
    "snp_recall":      ("SNP", "recall"),
    "snp_precision":   ("SNP", "precision"),
    "indel_recall":    ("INDEL", "recall"),
    "indel_precision": ("INDEL", "precision"),
}


def evaluate(summary: list[Metric], criteria_path: str | Path) -> Verdict:
    """Compare overall PASS-row metrics against the floors in the criteria file."""
    criteria = load_criteria(criteria_path)
    floors = criteria.get("floors", {})

    observed = {
        m.variant_type: m
        for m in summary
        if m.filter_status == "PASS" and m.is_overall
    }

    checks = []
    for name, floor in floors.items():
        if name not in _FLOOR_MAP:
            continue
        vtype, attr = _FLOOR_MAP[name]
        metric = observed.get(vtype)
        value = getattr(metric, attr) if metric else None
        checks.append(Check(
            name=name,
            floor=float(floor),
            observed=value,
            passed=value is not None and value >= float(floor),
        ))

    return Verdict(
        passed=all(c.passed for c in checks),
        checks=checks,
        criteria_path=str(criteria_path),
        criteria_sha256=_criteria_digest(criteria_path),
    )
