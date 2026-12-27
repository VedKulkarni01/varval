"""One interface over several LLM providers.

Providers differ in two ways that matter to the loop: the client they need and
the shape of a tool call in the response. This module hides both, so agent.py
is written once and the provider is chosen by environment variable.

Keeping this swappable is not just convenience: running the same tools against
different models is how you find out whether a result depends on the model or
on the tool design.
"""
from __future__ import annotations

import json
import os
from dataclasses import dataclass


@dataclass
class ToolCall:
    id: str
    name: str
    arguments: dict


@dataclass
class Reply:
    text: str
    tool_calls: list[ToolCall]
    raw: object = None

    @property
    def wants_tools(self) -> bool:
        return bool(self.tool_calls)


class OpenAICompatible:
    """Groq, Cerebras, DeepSeek and others share this request/response format."""

    batches_tool_results = False   # one message per result

    def __init__(self, base_url: str, api_key: str, model: str, name: str):
        from openai import OpenAI
        self.client = OpenAI(base_url=base_url, api_key=api_key)
        self.model = model
        self.name = name

    @staticmethod
    def _tools(schemas: list[dict]) -> list[dict]:
        """Anthropic-style schemas to OpenAI's nested 'function' form."""
        return [{"type": "function", "function": {
            "name": s["name"], "description": s["description"],
            "parameters": s["input_schema"]}} for s in schemas]

    def complete(self, system, messages, tool_schemas, max_tokens=2048) -> Reply:
        resp = self.client.chat.completions.create(
            model=self.model, max_tokens=max_tokens,
            messages=[{"role": "system", "content": system}] + messages,
            tools=self._tools(tool_schemas),
        )
        msg = resp.choices[0].message
        calls = []
        for tc in (msg.tool_calls or []):
            try:
                args = json.loads(tc.function.arguments or "{}")
            except json.JSONDecodeError:
                # Models sometimes emit malformed tool arguments. Surface it as
                # an empty call so the loop reports an error rather than crashing.
                args = {}
            calls.append(ToolCall(id=tc.id, name=tc.function.name, arguments=args))
        return Reply(text=msg.content or "", tool_calls=calls, raw=msg)

    def assistant_message(self, reply: Reply) -> dict:
        msg = {"role": "assistant", "content": reply.text or None}
        if reply.tool_calls:
            msg["tool_calls"] = [
                {"id": c.id, "type": "function",
                 "function": {"name": c.name, "arguments": json.dumps(c.arguments)}}
                for c in reply.tool_calls]
        return msg

    def tool_result_message(self, call, output, is_error) -> dict:
        return {"role": "tool", "tool_call_id": call.id,
                "content": json.dumps(output, default=str)}


class AnthropicProvider:
    """Anthropic batches every tool result into one user message."""

    batches_tool_results = True
    name = "anthropic"

    def __init__(self, api_key: str, model: str):
        import anthropic
        self.client = anthropic.Anthropic(api_key=api_key)
        self.model = model

    def complete(self, system, messages, tool_schemas, max_tokens=2048) -> Reply:
        resp = self.client.messages.create(
            model=self.model, max_tokens=max_tokens, system=system,
            tools=tool_schemas, messages=messages)
        text = "".join(b.text for b in resp.content if b.type == "text")
        calls = [ToolCall(id=b.id, name=b.name, arguments=b.input)
                 for b in resp.content if b.type == "tool_use"]
        return Reply(text=text, tool_calls=calls, raw=resp.content)

    def assistant_message(self, reply: Reply) -> dict:
        return {"role": "assistant", "content": reply.raw}

    def tool_result_message(self, call, output, is_error) -> dict:
        return {"type": "tool_result", "tool_use_id": call.id,
                "content": json.dumps(output, default=str), "is_error": is_error}


# Verified against each provider's model list on 2026-12-26.
_DEFAULT_MODEL = {
    "groq": "openai/gpt-oss-120b",
    "cerebras": "llama-3.3-70b",
    "anthropic": "claude-sonnet-4-6",
}


def from_env():
    """Pick a provider from VARVAL_LLM, defaulting to Groq."""
    which = os.environ.get("VARVAL_LLM", "groq").lower()
    model = os.environ.get("VARVAL_MODEL", _DEFAULT_MODEL.get(which, ""))
    if which == "groq":
        return OpenAICompatible("https://api.groq.com/openai/v1",
                                os.environ["GROQ_API_KEY"], model, "groq")
    if which == "cerebras":
        return OpenAICompatible("https://api.cerebras.ai/v1",
                                os.environ["CEREBRAS_API_KEY"], model, "cerebras")
    if which == "anthropic":
        return AnthropicProvider(os.environ["ANTHROPIC_API_KEY"], model)
    raise ValueError(f"unknown provider: {which}")
