"""Dựng bản web cài được lên màn hình chính (PWA) từ app/www — dùng cho GitHub Pages.

Không cần CSDL: lấy giao diện + dữ liệu đã đóng gói sẵn trong app/www (do build_www.py tạo),
thêm manifest, biểu tượng, service worker (lưu toàn bộ dữ liệu để tra cứu offline).

    python tools/offline_app/build_pwa.py _site
"""
from __future__ import annotations

import hashlib
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "app" / "www"
PWA = Path(__file__).resolve().parent / "pwa"

MANIFEST = {
    "name": "Tra Pháp Luật",
    "short_name": "Tra Pháp Luật",
    "description": "Tra cứu pháp luật Việt Nam, nguyên văn từ Công báo Chính phủ — dùng được khi không có mạng.",
    "lang": "vi",
    "start_url": "./",
    "scope": "./",
    "display": "standalone",
    "orientation": "portrait",
    "background_color": "#F5F6FB",
    "theme_color": "#FFFFFF",
    "icons": [
        {"src": "icons/icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "any"},
        {"src": "icons/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any"},
        {"src": "icons/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"},
    ],
}

HEAD_TAGS = """
  <link rel="manifest" href="manifest.webmanifest" />
  <link rel="apple-touch-icon" href="icons/apple-touch-icon.png" />
  <meta name="apple-mobile-web-app-capable" content="yes" />
  <meta name="mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-title" content="Tra Pháp Luật" />
  <meta name="apple-mobile-web-app-status-bar-style" content="default" />
  <meta name="theme-color" content="#FFFFFF" media="(prefers-color-scheme: light)" />
  <meta name="theme-color" content="#17191E" media="(prefers-color-scheme: dark)" />
  <link rel="stylesheet" href="pwa.css" />"""


def build(out: Path) -> None:
    if not (SRC / "index.html").exists():
        sys.exit(f"Chưa có {SRC} — chạy build_www.py app trước")
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(SRC, out)
    shutil.copytree(PWA / "icons", out / "icons")
    shutil.copy(PWA / "pwa.css", out / "pwa.css")
    shutil.copy(PWA / "pwa.js", out / "pwa.js")
    (out / "manifest.webmanifest").write_text(json.dumps(MANIFEST, ensure_ascii=False, indent=2), encoding="utf-8")
    (out / ".nojekyll").write_text("", encoding="utf-8")

    html = (out / "index.html").read_text(encoding="utf-8")
    anchor = '<link rel="stylesheet" href="native-app.css" />'
    assert anchor in html, "index.html thiếu native-app.css"
    html = html.replace(anchor, anchor + HEAD_TAGS, 1)
    html = html.replace('<script src="app.js"></script>', '<script src="app.js"></script>\n  <script src="pwa.js"></script>', 1)
    assert "pwa.js" in html
    (out / "index.html").write_text(html, encoding="utf-8")

    files = sorted(p.relative_to(out).as_posix() for p in out.rglob("*") if p.is_file() and p.name != ".nojekyll")
    bulk = [f for f in files if f.startswith("data/art/")]
    core = ["./"] + [f for f in files if f not in bulk]
    digest = hashlib.sha256()
    for f in files:
        digest.update(f.encode())
        digest.update((out / f).read_bytes())
    sw = (PWA / "sw.js").read_text(encoding="utf-8")
    sw = (sw.replace("'__VERSION__'", json.dumps(digest.hexdigest()[:12]))
            .replace("__CORE__", json.dumps(core))
            .replace("__BULK__", json.dumps(bulk)))
    (out / "sw.js").write_text(sw, encoding="utf-8")
    print(f"Đã dựng bản web tại {out}: {len(core)} tệp lõi, {len(bulk)} tệp nguyên văn, phiên bản {digest.hexdigest()[:12]}")


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build" / "pwa")
