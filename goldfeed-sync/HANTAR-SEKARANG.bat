@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0GoldFeedSync.ps1" -Force
echo.
pause
