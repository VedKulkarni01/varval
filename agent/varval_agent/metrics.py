"""Read varval run outputs into plain Python structures.

No AI here. This module is the single place that knows the shape of hap.py's
output, so every other module works with dictionaries rather than CSV columns.
"""
from __future__ import annotations

import csv
from dataclasses import dataclass, field
from pathlib import Path


@dataclass(frozen=True)
class Metric:
    """One row of hap.py output: a variant type in one genome region."""
    variant_type: str      # SNP or INDEL
    subset: str            # '*' for overall, otherwise the stratum name
    filter_status: str     # ALL or PASS
    truth_total: int
    truth_tp: int
    truth_fn: int
    query_fp: int
    recall: float | None
    precision: float | None
    f1: float | None

    @property
    def is_overall(self) -> bool:
        return self.subset == "*"


def _num(value: str) -> float | None:
    """hap.py leaves cells empty when a metric is undefined. Treat those as None."""
    value = value.strip()
    if value == "" or value.lower() == "nan":
        return None
    return float(value)


def read_summary(path: str | Path) -> list[Metric]:
    """Read a *.summary.csv file. Returns overall metrics only (subset '*')."""
    rows = []
    with open(path, newline="") as fh:
        for row in csv.DictReader(fh):
            rows.append(Metric(
                variant_type=row["Type"],
                subset="*",
                filter_status=row["Filter"],
                truth_total=int(row["TRUTH.TOTAL"]),
                truth_tp=int(row["TRUTH.TP"]),
                truth_fn=int(row["TRUTH.FN"]),
                query_fp=int(row["QUERY.FP"]),
                recall=_num(row["METRIC.Recall"]),
                precision=_num(row["METRIC.Precision"]),
                f1=_num(row["METRIC.F1_Score"]),
            ))
    return rows


def read_extended(path: str | Path, subtype: str = "*") -> list[Metric]:
    """Read a *.extended.csv file: the same metrics broken down by genome region.

    hap.py also emits per-subtype rows (indel size bins and so on). The default
    keeps only the all-subtypes rows, which is what the report uses.
    """
    rows = []
    with open(path, newline="") as fh:
        for row in csv.DictReader(fh):
            if row["Subtype"] != subtype:
                continue
            rows.append(Metric(
                variant_type=row["Type"],
                subset=row["Subset"],
                filter_status=row["Filter"],
                truth_total=int(row["TRUTH.TOTAL"]),
                truth_tp=int(row["TRUTH.TP"]),
                truth_fn=int(row["TRUTH.TOTAL"]) - int(row["TRUTH.TP"]),
                query_fp=int(float(row["QUERY.FP"])) if row.get("QUERY.FP") else 0,
                recall=_num(row["METRIC.Recall"]),
                precision=_num(row["METRIC.Precision"]),
                f1=_num(row["METRIC.F1_Score"]),
            ))
    return rows


def pass_rows(metrics: list[Metric]) -> list[Metric]:
    """Keep only PASS rows.

    This matters: the ALL rows score variants the filters rejected, so reading
    them understates precision. Every reported figure comes from PASS rows.
    """
    return [m for m in metrics if m.filter_status == "PASS"]


def reportable(metrics: list[Metric], min_truth: int = 30) -> list[Metric]:
    """Drop rows with too few truth variants to support a percentage.

    hap.py reports 0.0 rather than a blank when a stratum contains no variants,
    which reads as a catastrophic failure rather than an absence. It also emits
    percentages from denominators as small as 8, where '87.5%' means seven of
    eight and the confidence interval is enormous. Both are better excluded than
    explained away, so callers get only rows a percentage can honestly describe.
    """
    return [m for m in metrics if m.truth_total >= min_truth]


def too_small(metrics: list[Metric], min_truth: int = 30) -> list[Metric]:
    """The rows reportable() dropped, so they can be reported as fractions."""
    return [m for m in metrics if 0 < m.truth_total < min_truth]
