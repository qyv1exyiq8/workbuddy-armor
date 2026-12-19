@echo off
chcp 65001 >nul
setlocal
title WorkBuddy Armor - install

echo.
echo  WorkBuddy Armor  ^|  install
echo  ------------------------------------------------
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" %*
set RC=%ERRORLEVEL%

echo.
if "%RC%"=="0" (echo  Done. Templates are live now; restart the app for the prompt layer,
echo  and open a NEW chat for the SOUL layer.) else (echo  Finished with exit code %RC%.)
echo.
pause
exit /b %RC%