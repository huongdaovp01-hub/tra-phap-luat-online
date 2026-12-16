"""Dựng thư mục web tĩnh chạy offline từ giao diện thật (backend/web) + dữ liệu xuất từ CSDL.

Hai chế độ:
  app      -> app/www   : đóng gói vào app Android/iOS bằng Capacitor (tràn màn hình, theo giao diện tối của máy)
  preview  -> thư mục tùy chọn: bản xem trước trên trình duyệt (có khung điện thoại)

Cách chạy (cần CSDL đã nạp dữ liệu, ví dụ khôi phục từ db_backup/):
  DATABASE_URL=postgresql://phapluat:phapluat@localhost:5432/phapluat \\
      python tools/offline_app/build_www.py app
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
WEB = ROOT / "backend" / "web"


def build(mode: str, out: Path) -> None:
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    for f in ("app.js", "styles.css", "fonts.css"):
        shutil.copy(WEB / f, out / f)
    shutil.copytree(WEB / "fonts", out / "fonts")
    shutil.copy(HERE / "offline-api.js", out / "offline-api.js")

    html = (WEB / "index.html").read_text(encoding="utf-8")
    # Đường dẫn tương đối (không còn máy chủ /static/)
    html = re.sub(r'(href|src)="/static/([^"?]+)(\?[^"]*)?"', r'\1="\2"', html)
    extra_head, extra_js = "", ""
    if mode == "app":
        shutil.copy(HERE / "native-app.css", out / "native-app.css")
        shutil.copy(HERE / "native-app.js", out / "native-app.js")
        extra_head = '\n  <link rel="stylesheet" href="native-app.css" />'
        extra_js = '<script src="native-app.js"></script>\n  '
        html = html.replace("<title>Tra Pháp Luật Online — Tra cứu Pháp luật Nguyên văn</title>", "<title>Tra Pháp Luật</title>", 1)
    else:
        html = html.replace(
            "· Mobile App Live Preview</span>",
            "· Bản xem trước (dữ liệu thật, chế độ trích nguyên văn)</span>",
            1,
        )
    html = html.replace('<link rel="stylesheet" href="styles.css" />', '<link rel="stylesheet" href="styles.css" />' + extra_head, 1)
    html = html.replace(
        '<script src="app.js"></script>',
        f'<script src="offline-api.js"></script>\n  {extra_js}<script src="app.js"></script>',
        1,
    )
    assert "offline-api.js" in html and "/static/" not in html
    (out / "index.html").write_text(html, encoding="utf-8")

    subprocess.run([sys.executable, str(HERE / "export_data.py"), str(out)], check=True)

    # Câu mở đầu cho người dùng cuối (bản backend nhắc tới cấu hình API key, không hợp với app)
    meta_path = out / "data" / "meta.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    meta["texts"]["extractive_intro"] = (
        "Các quy định liên quan nhất, chép nguyên văn từ Công báo Chính phủ "
        "(ứng dụng đang tra cứu offline trên máy):"
    )
    # Nhật ký hỏi đáp của máy chủ không thuộc về app: bản phát hành bắt đầu từ 0
    for k in ("qa_total", "qa_answered", "qa_no_basis"):
        meta["stats"]["totals"][k] = 0
    meta["stats"]["recent_qa"] = []
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"Đã dựng {mode} tại {out}")


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "app"
    if mode not in ("app", "preview"):
        sys.exit("Chế độ phải là 'app' hoặc 'preview'")
    target = Path(sys.argv[2]) if len(sys.argv) > 2 else (ROOT / "app" / "www" if mode == "app" else ROOT / "build" / "preview")
    build(mode, target)
