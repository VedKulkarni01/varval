"""Verify that every number in a drafted report appears in the run's data.

No AI here. This module is the reason the agent's output can be trusted at all,
so it must stay simple enough to audit by reading it.

Two tiers, reported separately:

  - ungrounded: the figure matches nothing in the data. A fabrication.
  - ambiguous:  the figure appears in the data more than once, so this module
                cannot confirm the sentence refers to the right one. This is the
                common case, not an exception: the overall and TS_contained rows
                are near-identical, so most correct citations match twice. A low
                "uniquely matched" count therefore says nothing about quality.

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

# Labels that contain digits but assert nothing about results. These are removed
# from the line before matching, so a real figure elsewhere on the same line is
# still checked. Removing only the label is narrower, and therefore safer, than
# skipping the whole line.
_LABELS = re.compile(
    r"(chromosome[\s\u2010-\u2015\-]*\d+"
    r"|chr[\s\u2010-\u2015\-]*\d+"
    r"|sha[\s_\u2010-\u2015-]*256"
    r"|^#{1,6}\s*\d+(?:\.\d+)*\.?"       # Markdown heading numbers
    r"|v\d+(?:\.\d+)+"
    r"|GRCh\d+"
    r"|\b[0-9a-f]{8,}\b"
    r"|\b20\d\d-\d\d-\d\d)",
    re.IGNORECASE | re.MULTILINE,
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

    @property
    def present(self) -> int:
        """Figures found in the data, whether or not the match is unique."""
        return len(self.grounded) + len(self.ambiguous)

    def summary(self) -> str:
        return (
            f"{self.present} present in data "
            f"({len(self.grounded)} uniquely matched), "
            f"{len(self.ungrounded)} not found"
        )


# Digit-grouping separators, used both before and after the decimal point:
# models write 70 866 and 0.999 189. Any space-like character between two
# digits is treated as grouping, never as a boundary between two figures.
_THOUSANDS = re.compile(r"(?<=\d)[\u00a0\u202f\u2009 ](?=\d)")


def _normalise(line: str) -> str:
    """Join digits split by space-like thousands separators.

    Models often write 70 866 rather than 70,866, using a non-breaking or thin
    space. Without this the checker splits the figure in two and reports both
    halves as fabrications, which is the worst failure direction: a checker that
    raises false alarms stops being read.
    """
    prev = None
    while prev != line:
        prev = line
        line = _THOUSANDS.sub("", line)
    return line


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
        for raw, pct in _NUMBER.findall(_LABELS.sub(" ", _normalise(line))):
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
