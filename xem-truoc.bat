@echo off
chcp 65001 >nul
cd /d "%~dp0"
title Tra Phap Luat Online - xem truoc localhost

where docker >nul 2>nul
if errorlevel 1 (
  echo [LOI] Chua cai Docker Desktop. Tai tai: https://www.docker.com/products/docker-desktop/
  pause
  exit /b 1
)

docker info >nul 2>nul
if errorlevel 1 (
  echo [LOI] Docker Desktop chua chay. Hay mo Docker Desktop, doi den khi bao "Engine running" roi chay lai file nay.
  pause
  exit /b 1
)

if not exist ".env" (
  copy ".env.example" ".env" >nul
  echo Da tao tep .env tu .env.example. Muon dung AI thi dien GEMINI_API_KEY hoac OPENAI_API_KEY vao .env.
)

echo Dang khoi dong CSDL va API (lan dau mat vai phut de tai image va nap 34 van ban)...
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d --build
if errorlevel 1 (
  echo [LOI] Khong khoi dong duoc. Xem thong bao loi o tren.
  pause
  exit /b 1
)

echo Dang doi API san sang tai http://localhost:8000 ...
set /a tries=0
:wait
set /a tries+=1
curl -s -f -o nul http://localhost:8000/api/health && goto ready
if %tries% geq 100 (
  echo [LOI] API chua san sang sau 5 phut. Nhat ky gan nhat:
  docker compose -f docker-compose.yml -f docker-compose.dev.yml logs --tail 40 api db
  pause
  exit /b 1
)
timeout /t 3 /nobreak >nul
goto wait

:ready
echo.
echo ==========================================================
echo   DA CHAY: http://localhost:8000
echo   Sua code trong backend\app hoac backend\web roi tai lai trang.
echo   Dung: chay file dung-xem-truoc.bat
echo ==========================================================
echo Nhat ky API (dong cua so nay khong lam dung server):
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f api
