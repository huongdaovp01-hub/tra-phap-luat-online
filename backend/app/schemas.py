"""Pydantic schemas khớp chính xác hợp đồng docs/API.md."""
from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field, field_validator

DISCLAIMER_TEXT = (
    "Thông tin được trích xuất từ văn bản pháp luật công khai trên Công báo Chính phủ "
    "và chỉ mang tính chất tra cứu, không thay thế tư vấn pháp lý chính thức của luật sư "
    "hoặc cơ quan nhà nước có thẩm quyền."
)


class HealthResponse(BaseModel):
    status: str
    documents: int
    articles: int
    llm_provider: str


class DomainItem(BaseModel):
    id: str
    name: str
    icon: str
    document_count: int


class ChatHistoryItem(BaseModel):
    role: Literal["user", "assistant"]
    content: str

    @field_validator("content")
    @classmethod
    def _truncate_content(cls, v: str) -> str:
        # Backend chỉ dùng 400 ký tự đầu mỗi lượt; cắt bớt thay vì từ chối để app không bị lỗi 422.
        return v[:2000]


class ChatRequest(BaseModel):
    question: str = Field(..., min_length=2, max_length=2000)
    domain: str | None = Field(default=None, max_length=64)
    history: list[ChatHistoryItem] = Field(default_factory=list)

    @field_validator("history")
    @classmethod
    def _keep_recent_history(cls, v: list[ChatHistoryItem]) -> list[ChatHistoryItem]:
        # Chỉ 6 lượt gần nhất được đưa vào AI; bỏ phần cũ hơn để payload không phình to.
        return v[-20:]


class CitationItem(BaseModel):
    index: int
    article_id: str
    document_id: str
    document_number: str
    document_title: str
    document_type: str | None = None
    issued_date: str | None = None
    location: str
    path: list[str] = Field(default_factory=list)
    quote: str
    verified: bool = True
    source_url: str
    pdf_url: str | None = None
    effect_note: str | None = None


class RelatedArticleItem(BaseModel):
    article_id: str
    document_number: str
    location: str
    title: str


class ChatResponse(BaseModel):
    answer_id: str
    status: Literal["answered", "no_basis", "error"]
    summary: str
    citations: list[CitationItem] = Field(default_factory=list)
    related_articles: list[RelatedArticleItem] = Field(default_factory=list)
    warnings: list[str] = Field(default_factory=list)
    disclaimer: str = DISCLAIMER_TEXT


class SearchResultItem(BaseModel):
    article_id: str
    document_id: str
    document_number: str
    document_title: str
    location: str
    article_title: str
    snippet: str
    score: float


class DocumentSummary(BaseModel):
    id: str
    number: str
    title: str
    type: str | None = None
    issuer: str | None = None
    issued_date: str | None = None
    domains: list[str] = Field(default_factory=list)
    article_count: int
    source_url: str
    pdf_url: str | None = None
    effect_note: str | None = None


class TocNode(BaseModel):
    type: Literal["phan", "chuong", "muc", "tieu_muc", "dieu"]
    label: str
    title: str = ""
    article_id: str | None = None
    children: list[TocNode] = Field(default_factory=list)


class DocumentDetail(DocumentSummary):
    toc: list[TocNode] = Field(default_factory=list)


class PointSchema(BaseModel):
    letter: str
    text: str


class ClauseSchema(BaseModel):
    number: str
    text: str
    points: list[PointSchema] = Field(default_factory=list)


class ArticleDetail(BaseModel):
    id: str
    document_id: str
    document_number: str
    document_title: str
    path: list[str] = Field(default_factory=list)
    number: str
    title: str = ""
    content: str
    clauses: list[ClauseSchema] = Field(default_factory=list)
    source_url: str
    pdf_url: str | None = None
    effect_note: str | None = None
    prev_article_id: str | None = None
    next_article_id: str | None = None
