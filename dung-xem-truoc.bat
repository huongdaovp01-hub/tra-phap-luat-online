@echo off
chcp 65001 >nul
cd /d "%~dp0"
docker compose -f docker-compose.yml -f docker-compose.dev.yml down
echo Da dung. Du lieu CSDL van duoc giu lai cho lan chay sau.
echo (Muon xoa sach CSDL de nap lai tu dau: docker compose down -v)
pause
