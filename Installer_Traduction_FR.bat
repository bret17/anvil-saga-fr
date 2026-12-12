@echo off
chcp 65001 >nul
title Anvil Saga - Installation de la Traduction Française
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0donnees\patcher.ps1" -Action Install
echo.
pause
