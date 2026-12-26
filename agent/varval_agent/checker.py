"""Verify that every number in a drafted report appears in the run's data.

No AI here. This module is the reason the agent's output can be trusted at all,
so it must stay simple enough to audit by reading it.

Two tiers, reported separately:

  - ungrounded: the figure matches nothing in the data. A fabrication.
  - ambiguous:  the figure appears in the data more than once, so this module
                cannot confirm the sentence refers to the right one.

What this does NOT check: whether the reasoning is sound, whether anything
important was omitted, or whether a figure is attributed to the right thing.
A draft can pass with every number correct and still reach a wrong conclusion.
That is what the human sign-off is for.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field

# Matches 0.9935, 99.35%, 70,866, 1.2e-3. Skips numbers inside words.
_NUMBER = re.compile(r"(?<![\w.])(\d{1,3}(?:,\d{3})+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\s*(%?)")

# Figures that are structural rather than claims about results.
_SKIP_CONTEXT = re.compile(
    r"(chr\d+|v\d+\.\d+|GRCh\d+|\bsection\s+\d+|\btable\s+\d+|\b20\d\d-\d\d-\d\d)",
    re.IGNORECASE,
)


@dataclass
class Finding:
    text: str          # the number as written
    value: float       # parsed value, percentages converted to fractions
    line_no: int
    line: str
    matches: int       # how many data values it matches


@dataclass
class CheckResult:
    grounded: list[Finding] = field(default_factory=list)
    ungrounded: list[Finding] = field(default_factory=list)
    ambiguous: list[Finding] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        """True when nothing was fabricated. Ambiguity does not block."""
        return not self.ungrounded

    def summary(self) -> str:
        return (
            f"{len(self.grounded)} grounded, "
            f"{len(self.ambiguous)} ambiguous, "
            f"{len(self.ungrounded)} ungrounded"
        )


def _decimals(text: str) -> int:
    return len(text.split(".")[1]) if "." in text else 0


def collect_values(*groups) -> list[float]:
    """Flatten every number the agent was given into one list."""
    out = []
    for g in groups:
        for v in g:
            if v is not None:
                out.append(float(v))
    return out


def check(draft: str, data_values: list[float]) -> CheckResult:
    """Match each number in the draft against the data, at the draft's own precision."""
    result = CheckResult()

    for line_no, line in enumerate(draft.splitlines(), start=1):
        if _SKIP_CONTEXT.search(line) and not re.search(r"\d\.\d{3}|\d{2}\.\d{2}\s*%", line):
            continue
        for raw, pct in _NUMBER.findall(line):
            clean = raw.replace(",", "")
            try:
                value = float(clean)
            except ValueError:
                continue
            if pct:
                value /= 100.0
            # Match at the precision the draft used, so its own rounding sets the bar.
            places = _decimals(clean) + (2 if pct else 0)
            tol = 0.5 * 10 ** (-places) if places else 0.5
            hits = sum(1 for d in data_values if abs(d - value) <= tol)

            f = Finding(text=raw + pct, value=value, line_no=line_no,
                        line=line.strip(), matches=hits)
            if hits == 0:
                result.ungrounded.append(f)
            elif hits == 1:
                result.grounded.append(f)
            else:
                result.ambiguous.append(f)

    return result
