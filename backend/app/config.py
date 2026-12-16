"""Cấu hình ứng dụng đọc từ biến môi trường / tệp .env."""
from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv

# Tải .env ở thư mục gốc dự án (nếu tồn tại)
_ROOT = Path(__file__).resolve().parents[2]
load_dotenv(_ROOT / ".env")


def _env_float_or_none(name: str) -> float | None:
    raw = os.getenv(name, "").strip()
    if not raw:
        return None
    return float(raw)


def _env_list(name: str) -> list[str]:
    raw = os.getenv(name, "").strip()
    return [x.strip() for x in raw.split(",") if x.strip()]


@dataclass(frozen=True)
class Settings:
    database_url: str
    llm_provider_pref: str
    gemini_api_key: str
    gemini_model: str
    gemini_embed_model: str
    gemini_thinking_level: str
    openai_api_key: str
    openai_model: str
    openai_embed_model: str
    openai_base_url: str
    openai_reasoning_effort: str
    llm_temperature: float | None
    rag_top_k: int
    rag_min_score: float
    admin_token: str
    cors_origins: list[str]
    rate_limit_chat_per_min: int
    rate_limit_search_per_min: int
    trust_proxy_headers: bool

    @property
    def active_llm_provider(self) -> str:
        pref = self.llm_provider_pref.lower().strip()
        if pref == "gemini" and self.gemini_api_key:
            return "gemini"
        if pref == "openai" and self.openai_api_key:
            return "openai"
        if pref == "extractive":
            return "extractive"
        if self.gemini_api_key:
            return "gemini"
        if self.openai_api_key:
            return "openai"
        return "extractive"

    @property
    def active_embed_model_tag(self) -> str | None:
        prov = self.active_llm_provider
        if prov == "gemini":
            return f"gemini:{self.gemini_embed_model}:768"
        if prov == "openai":
            return f"openai:{self.openai_embed_model}:768"
        return None


def get_settings() -> Settings:
    return Settings(
        database_url=os.getenv("DATABASE_URL", "postgresql://phapluat:phapluat@localhost:5432/phapluat"),
        llm_provider_pref=os.getenv("LLM_PROVIDER", "auto"),
        gemini_api_key=os.getenv("GEMINI_API_KEY", "").strip(),
        # gemini-2.5-flash đã bị Google đưa vào lịch ngừng hỗ trợ; dùng dòng Gemini 3.x hiện hành.
        gemini_model=os.getenv("GEMINI_MODEL", "gemini-3.8-flash").strip(),
        gemini_embed_model=os.getenv("GEMINI_EMBED_MODEL", "gemini-embedding-001").strip(),
        gemini_thinking_level=os.getenv("GEMINI_THINKING_LEVEL", "low").strip(),
        openai_api_key=os.getenv("OPENAI_API_KEY", "").strip(),
        # gpt-4o-mini bị OpenAI tắt khỏi API ngày 14/01/2027; model thay thế được khuyến nghị là gpt-6-luna.
        openai_model=os.getenv("OPENAI_MODEL", "gpt-6-luna").strip(),
        openai_embed_model=os.getenv("OPENAI_EMBED_MODEL", "text-embedding-3-small").strip(),
        openai_base_url=os.getenv("OPENAI_BASE_URL", "https://api.openai.com/v1").strip().rstrip("/"),
        openai_reasoning_effort=os.getenv("OPENAI_REASONING_EFFORT", "low").strip(),
        # Để trống = tự chọn theo model (model đời cũ dùng 0.0; Gemini 3.x / GPT-5+ dùng mặc định của nhà cung cấp).
        llm_temperature=_env_float_or_none("LLM_TEMPERATURE"),
        rag_top_k=int(os.getenv("RAG_TOP_K", "10")),
        rag_min_score=float(os.getenv("RAG_MIN_SCORE", "0.05")),
        admin_token=os.getenv("ADMIN_TOKEN", "").strip(),
        cors_origins=_env_list("CORS_ORIGINS"),
        rate_limit_chat_per_min=int(os.getenv("RATE_LIMIT_CHAT_PER_MIN", "10")),
        rate_limit_search_per_min=int(os.getenv("RATE_LIMIT_SEARCH_PER_MIN", "60")),
        trust_proxy_headers=os.getenv("TRUST_PROXY_HEADERS", "false").strip().lower() in ("1", "true", "yes"),
    )
