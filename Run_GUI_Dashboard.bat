@echo off
title DevEnvChecker Pro v4.0 - Web GUI Dashboard
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\Server.ps1"
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to start dashboard server. Press any key to close...
    pause >nul
)
