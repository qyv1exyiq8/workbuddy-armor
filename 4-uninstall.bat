@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - uninstall

echo.
echo  WorkBuddy Armor  ^|  uninstall
echo  ------------------------------------------------
echo  Removes the two scheduled tasks. The state directory,
echo  backups and the applied armour are left alone.
echo.
choice /c YN /m "Remove scheduled tasks"
if errorlevel 2 goto :end

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" -Uninstall

:end
echo.
pause
exit /b 0