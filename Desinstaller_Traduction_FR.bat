@echo off
chcp 65001 >nul
title Anvil Saga - Désinstallation de la Traduction Française
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0donnees\patcher.ps1" -Action Uninstall
echo.
pause
