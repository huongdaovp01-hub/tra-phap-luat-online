FROM python:3.12-slim

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app
# Giao diện web chạy thử (phục vụ tại "/"); thiếu thư mục này thì "/" trả 404.
COPY web ./web

# Không chạy tiến trình bằng root trong container
RUN useradd --create-home --uid 10001 appuser
USER appuser

EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
