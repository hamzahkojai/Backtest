@echo off
title GoldFeedSync setup
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0GoldFeedSync.ps1" -Setup
echo.
pause
