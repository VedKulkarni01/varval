"""Baselines for comparing against the tool-using agent.

Three conditions, same model and same question:

  agent     five tools, a loop, parsed and filtered data
  no_tools  every figure the tools would return, pasted into one prompt
  raw_csv   the hap.py CSVs pasted in unparsed, as a person would paste them

The comparison separates two questions that are otherwise confounded: does the
loop add anything over a single call, and does the parsing and filtering the
tools do add anything over handing the model raw files.

Without this, "we built an agent" is a claim about effort rather than value.
"""
from __future__ import annotations

import json
from pathlib import Path

from . import tools
from .agent import SYSTEM
from .llm import from_env
from .tools import RunData


def _one_shot(provider, system: str, prompt: str, max_tokens: int = 3000) -> str:
    """One call, no tools. The model answers from what is in the prompt."""
    reply = provider.complete(system, [{"role": "user", "content": prompt}],
                              tool_schemas=[], max_tokens=max_tokens)
    return reply.text


def run_no_tools(run: RunData, task: str, provider=None) -> dict:
    """Arm A: everything the tools would have returned, in one prompt."""
    provider = provider or from_env()
    payload = {
        "verdict": tools.get_verdict(run),
        "summary": tools.get_summary(run),
        "stratified": tools.get_stratified(run),
        "small_strata": tools.get_small_strata(run),
    }
    prompt = (
        f"{task}\n\n"
        "Here is the validation data for this run:\n\n"
        f"{json.dumps(payload, indent=2, default=str)}"
    )
    return {"draft": _one_shot(provider, SYSTEM, prompt),
            "arm": "no_tools", "provider": provider.name, "model": provider.model}


def run_raw_csv(run: RunData, task: str, provider=None) -> dict:
    """Arm B: the raw hap.py CSVs, unparsed and unfiltered."""
    provider = provider or from_env()
    summary = Path(run.summary_csv).read_text()
    # The extended CSV is ~200 rows and 70 columns; sending it whole would
    # dominate the context, so this arm gets the summary plus the first rows
    # of the extended file, which is what a person pasting into a chat would do.
    # The extended CSV is ~200 rows of 70 columns. Pasting 40 rows exceeded the
    # Groq free tier's 8,000 tokens-per-minute limit, which is itself a result:
    # the unparsed data does not fit in a budget the parsed data sits well
    # inside. Trimmed to the header plus 12 rows, which is what a person pasting
    # into a chat window would realistically manage.
    extended_head = "\n".join(Path(run.extended_csv).read_text().splitlines()[:13])
    prompt = (
        f"{task}\n\n"
        "hap.py summary CSV:\n\n" + summary +
        "\n\nhap.py extended CSV (first 40 lines):\n\n" + extended_head
    )
    return {"draft": _one_shot(provider, SYSTEM, prompt),
            "arm": "raw_csv", "provider": provider.name, "model": provider.model}
