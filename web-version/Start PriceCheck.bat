@echo off
title PriceCheck - keep this window open
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo.
  echo   Node.js is not installed on this laptop.
  echo   Install the LTS version from nodejs.org, then double-click this file again.
  echo.
  pause
  exit /b
)
rem open the owner page 2 seconds after the server starts
start "" /min cmd /c "timeout /t 2 /nobreak >nul && start http://localhost:8080/admin"
node server.js
pause
