# varval-agent

Reads a varval validation run, applies the frozen acceptance criteria, and
drafts the results section of the validation report.

**Design rule: code decides, the model explains.** Anything with a single
correct answer is computed. The model only produces prose, and a human signs
off. Nothing here lets a model determine whether a run passed.

## Layers

Built in dependency order, so the model is constrained by every layer beneath it
before it is introduced.

| Module | Role | AI? |
| --- | --- | --- |
| `metrics.py` | hap.py CSVs to structured values | No |
| `gate.py` | Applies the acceptance criteria; returns a verdict and the criteria file's checksum | No |
| `tools.py` | Five read-only tools returning small parsed structures | No |
| `checker.py` | Verifies every figure in a draft appears in the run's data | No |
| `agent.py` | The loop: ask, run requested tools, repeat | Calls a model |
| `llm.py` | Provider abstraction (Groq, Cerebras, Anthropic) | — |
| `baseline.py` | No-tool comparison arms | Calls a model |

## What the model cannot do

By construction, not by instruction:

- No file system access. It sees only what the tools return.
- No ability to run the pipeline. It reads results; it does not produce them.
- No write access to the acceptance criteria. It sees the thresholds through
  `get_verdict` and cannot change them.
- No raw CSVs. Every tool returns parsed structures, so the model never parses.

Each of those is a few lines to add. The question is never whether you can, but
which guarantee it removes and whether anything still catches the failure.

## Usage

```python
from varval_agent.tools import RunData
from varval_agent.agent import run_agent
from varval_agent.checker import check

run = RunData("docs/results/chr20_summary.csv",
              "docs/results/chr20_extended.csv",
              "assets/acceptance_criteria.yaml")

out = run_agent(run, "Draft the results section for this run.")
r = check(out["draft"], run.all_values())
print(r.summary())
```

Provider is chosen by `VARVAL_LLM` (`groq`, `cerebras`, `anthropic`), model by
`VARVAL_MODEL`. Defaults to Groq with `openai/gpt-oss-120b`.

## What the checker guarantees, and what it does not

It verifies that every number in a draft **exists in the run's data**. It does
not verify that the number is attributed to the right thing, that the reasoning
is sound, or that nothing important was omitted. A draft can pass with every
figure correct and still reach a wrong conclusion. That is what the sign-off
line on the report is for.

Two tiers are reported separately: *not found* (a fabrication, which should
block) and *present but matching more than one value* (ambiguous, which should
not). Ambiguity is the common case rather than an exception: the overall and
`TS_contained` rows are near-identical, so most correct citations match twice.

Four rounds of fixes were needed to get the false-alarm rate down, every one
found by running the real agent rather than by inspection: comma separators,
space separators, chromosome names written in words, and Markdown heading
numbers. None was a fabrication. The hard problem is telling labels from claims.
Re-scored with the current checker, the saved tools and no-tools drafts now
average well under one finding per draft.

The checker also matches figures against data values, not against what a sentence claims
about them. A true bounded claim such as "recall > 0.997", where the data has
0.997934, is flagged even though it is correct. That is a limit of the method,
not a fault in the draft.

## Two things worth knowing before building something similar

**Models write typographic characters where a programmer writes ASCII.**
Non-breaking hyphens, thin spaces, en-dashes. Four of the six checker fixes were
this same class: `70 866` with a thin space split into two figures, `chromosome‑20`
with a non-breaking hyphen read as a result, `SHA‑256` likewise. Any text-matching
layer over model output should normalise these from the start rather than
discovering them one at a time.

**The checker cannot catch a wrong characterisation.** On two separate runs the
model cited every figure correctly and then described performance as "robust
across a broad range of genomic contexts", when recall in low-mappability
regions is 85.79% against 99.92% in easy regions — a 14-point gap this project's
own validation report calls its headline finding. Nothing was fabricated;
nothing was false. The conclusion was simply wrong. No grounding check detects
this, which is the concrete reason the report carries a human sign-off line.

## What it caught

On one run the model took the "21 of 22" fraction that `get_small_strata`
returns deliberately without percentages, computed a recall from it, and printed
a precision and F1 with no basis in any tool result. The checker rejected both
fabricated figures. The system prompt was then tightened to forbid deriving
figures from fractions, and that held across three subsequent runs.

## Measured value

Three arms, same model and task (`compare_arms.py`), five repeats each. Two
no-tools runs hit the Groq rate limit, so that arm has 3 successful runs, not 5.

| Arm | Ungrounded figures (mean) |
| --- | --- |
| Tools + loop | 0.20 |
| Same parsed data in one prompt, no tools | 0.00 |
| Raw hap.py CSVs in the prompt | 14.20 |

The parsing and filtering layer accounts for essentially all the benefit. The
loop made no measurable difference on this task, which is expected when every
figure needed is known in advance and fits in one prompt. See the change log for
what that does and does not establish.

## Tests

```bash
python -m pytest tests/ -q
```

30 tests, all on the checker, because it is the only thing standing between a
fabricated figure and a signed report.
