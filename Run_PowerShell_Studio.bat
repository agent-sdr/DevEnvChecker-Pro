@echo off
title DevEnvChecker Pro v4.0 - PowerShell Studio
chcp 65001 >nul
if not defined WT_SESSION (
    mode con: cols=114 lines=36 >nul 2>&1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\CLI.ps1"
if errorlevel 1 (
    echo.
    echo [ERROR] Script exited with an error. Press any key to close...
    pause >nul
)
