"""Kiểm thử tầng gọi AI (không gọi mạng thật): khóa đi qua header, tham số đúng theo từng đời model."""
from __future__ import annotations

import json

import httpx
import pytest

import app.llm as llm
from app.config import get_settings


class _Recorder:
    def __init__(self, responses: list[httpx.Response]) -> None:
        self.responses = responses
        self.calls: list[dict] = []

    def __call__(self, url, json=None, headers=None, timeout=None):  # noqa: A002
        self.calls.append({"url": url, "json": json, "headers": headers or {}})
        resp = self.responses.pop(0)
        resp.request = httpx.Request("POST", url)
        return resp


def _gemini_ok() -> httpx.Response:
    body = {"candidates": [{"content": {"parts": [{"text": "đang nghĩ", "thought": True}, {"text": '{"has_basis": false}'}]}}]}
    return httpx.Response(200, json=body)


def _openai_ok() -> httpx.Response:
    return httpx.Response(200, json={"choices": [{"message": {"content": '{"has_basis": false}'}}]})


def test_gemini3_uses_header_key_no_temperature_and_skips_thoughts(monkeypatch) -> None:
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaFAKE")
    monkeypatch.setenv("GEMINI_MODEL", "gemini-3.8-flash")
    monkeypatch.delenv("LLM_TEMPERATURE", raising=False)
    rec = _Recorder([_gemini_ok()])
    monkeypatch.setattr(llm.httpx, "post", rec)
    out = llm._call_gemini("hỏi", get_settings())
    assert json.loads(out) == {"has_basis": False}
    call = rec.calls[0]
    assert "key=" not in call["url"] and "AIzaFAKE" not in call["url"]
    assert call["headers"]["x-goog-api-key"] == "AIzaFAKE"
    cfg = call["json"]["generationConfig"]
    assert "temperature" not in cfg
    assert cfg["thinkingConfig"] == {"thinkingLevel": "low"}


def test_gemini2_keeps_temperature_zero(monkeypatch) -> None:
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaFAKE")
    monkeypatch.setenv("GEMINI_MODEL", "gemini-2.5-flash")
    rec = _Recorder([_gemini_ok()])
    monkeypatch.setattr(llm.httpx, "post", rec)
    llm._call_gemini("hỏi", get_settings())
    cfg = rec.calls[0]["json"]["generationConfig"]
    assert cfg["temperature"] == 0.0 and "thinkingConfig" not in cfg


def test_gemini_retries_without_thinking_when_unsupported(monkeypatch) -> None:
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaFAKE")
    monkeypatch.setenv("GEMINI_MODEL", "gemini-3.8-flash")
    rec = _Recorder([httpx.Response(400, text="thinking_level is not supported"), _gemini_ok()])
    monkeypatch.setattr(llm.httpx, "post", rec)
    llm._call_gemini("hỏi", get_settings())
    assert "thinkingConfig" not in rec.calls[1]["json"]["generationConfig"]


def test_openai_reasoning_model_sends_effort_not_temperature(monkeypatch) -> None:
    monkeypatch.setenv("OPENAI_API_KEY", "sk-fake")
    monkeypatch.setenv("OPENAI_MODEL", "gpt-6-luna")
    rec = _Recorder([_openai_ok()])
    monkeypatch.setattr(llm.httpx, "post", rec)
    llm._call_openai("hỏi", get_settings())
    payload = rec.calls[0]["json"]
    assert "temperature" not in payload
    assert payload["reasoning_effort"] == "low"


@pytest.mark.parametrize("model", ["gpt-4o-mini", "gpt-4.1-mini"])
def test_openai_legacy_model_uses_temperature_zero(monkeypatch, model: str) -> None:
    monkeypatch.setenv("OPENAI_API_KEY", "sk-fake")
    monkeypatch.setenv("OPENAI_MODEL", model)
    rec = _Recorder([_openai_ok()])
    monkeypatch.setattr(llm.httpx, "post", rec)
    llm._call_openai("hỏi", get_settings())
    assert rec.calls[0]["json"]["temperature"] == 0.0
    assert "reasoning_effort" not in rec.calls[0]["json"]


def test_openai_retries_minimal_payload_on_unsupported_parameter(monkeypatch) -> None:
    monkeypatch.setenv("OPENAI_API_KEY", "sk-fake")
    monkeypatch.setenv("OPENAI_MODEL", "gpt-4o-mini")
    err = httpx.Response(400, json={"error": {"code": "unsupported_parameter", "param": "temperature"}})
    rec = _Recorder([err, _openai_ok()])
    monkeypatch.setattr(llm.httpx, "post", rec)
    llm._call_openai("hỏi", get_settings())
    assert "temperature" not in rec.calls[1]["json"]


def test_empty_gemini_answer_raises(monkeypatch) -> None:
    monkeypatch.setenv("GEMINI_API_KEY", "AIzaFAKE")
    rec = _Recorder([httpx.Response(200, json={"candidates": [{"finishReason": "MAX_TOKENS", "content": {"parts": []}}]})])
    monkeypatch.setattr(llm.httpx, "post", rec)
    with pytest.raises(ValueError):
        llm._call_gemini("hỏi", get_settings())
