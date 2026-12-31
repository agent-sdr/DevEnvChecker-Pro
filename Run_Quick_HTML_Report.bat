@echo off
title DevEnvChecker Pro v4.0 - Quick HTML Report
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0src\QuickReport.ps1"
