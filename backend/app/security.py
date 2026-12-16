"""Tiện ích bảo mật: che khóa API trong thông báo lỗi, xác thực quản trị, giới hạn tần suất gọi."""
from __future__ import annotations

import hmac
import re
import threading
import time
from collections import deque

# Mẫu khóa bí mật thường gặp: Google API key, OpenAI key, Bearer token, tham số ?key=...
_SECRET_PATTERNS = [
    re.compile(r"AIza[0-9A-Za-z_\-]{20,}"),
    re.compile(r"sk-[0-9A-Za-z_\-]{16,}"),
    re.compile(r"(?i)(bearer\s+)[0-9A-Za-z._\-]{12,}"),
    re.compile(r"(?i)([?&](?:key|api_key|apikey|token)=)[^&\s'\"]+"),
]


def redact_secrets(text: str) -> str:
    """Che mọi chuỗi trông giống khóa API trước khi ghi log hoặc trả về client."""
    out = str(text or "")
    for pat in _SECRET_PATTERNS:
        if pat.groups:
            out = pat.sub(lambda m: m.group(1) + "***", out)
        else:
            out = pat.sub("***", out)
    return out


def describe_llm_error(exc: BaseException) -> str:
    """Mô tả lỗi gọi AI ngắn gọn, KHÔNG chứa URL hay khóa (an toàn để lưu CSDL)."""
    status = getattr(getattr(exc, "response", None), "status_code", None)
    kind = type(exc).__name__
    if status is not None:
        return f"{kind} (HTTP {status})"
    return kind


def is_admin(token: str | None, admin_token: str) -> bool:
    """So khớp token quản trị theo thời gian hằng số. Chưa cấu hình ADMIN_TOKEN = không ai là quản trị."""
    if not admin_token or not token:
        return False
    return hmac.compare_digest(token.encode(), admin_token.encode())


class SlidingWindowRateLimiter:
    """Giới hạn số yêu cầu / phút theo từng khóa (IP). Lưu trong bộ nhớ một tiến trình.

    Đủ dùng cho một máy chủ uvicorn đơn. Khi chạy nhiều worker/nhiều máy, nên chuyển sang Redis
    hoặc giới hạn ở reverse proxy (nginx `limit_req`, Cloudflare...).
    """

    def __init__(self, window_seconds: float = 60.0) -> None:
        self.window = window_seconds
        self._hits: dict[str, deque[float]] = {}
        self._lock = threading.Lock()

    def check(self, key: str, limit: int) -> tuple[bool, int]:
        """Trả (được phép?, số giây nên chờ)."""
        if limit <= 0:
            return True, 0
        now = time.monotonic()
        with self._lock:
            q = self._hits.setdefault(key, deque())
            while q and now - q[0] >= self.window:
                q.popleft()
            if len(q) >= limit:
                retry_after = int(self.window - (now - q[0])) + 1
                return False, retry_after
            q.append(now)
            # Dọn khóa rỗng định kỳ để bộ nhớ không phình
            if len(self._hits) > 10_000:
                for k in [k for k, v in self._hits.items() if not v]:
                    del self._hits[k]
            return True, 0

    def reset(self) -> None:
        with self._lock:
            self._hits.clear()
